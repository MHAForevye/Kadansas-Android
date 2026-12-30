import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/metin.dart';
import '../core/tema.dart';
import 'bildirimler.dart';
import 'profil_tema.dart';
import 'sekmeler.dart';
import 'sosyal.dart';

Widget _kisiSatiri(Kisi k, {Widget? son, VoidCallback? onTap}) => ListTile(
      contentPadding: EdgeInsets.zero,
      leading: ProfilFoto(
          ad: k.ad, foto: k.avatar, cerceve: k.cerceve, boyut: 46),
      title: Text(k.ad, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: k.kullaniciAdi.isEmpty ? null : Text('@${k.kullaniciAdi}'),
      trailing: son,
      onTap: onTap,
    );

Future<void> _dene(BuildContext context, Future<void> Function() islem) async {
  try {
    await islem();
  } catch (e) {
    if (context.mounted) bildir(context, hataYazisi(e));
  }
}

/// Arkadaşın profil kartı. Sürüş verileri paylaşılmadığı için gösterilmez.
Future<void> kisiGoster(BuildContext context, Kisi k, {Istek? arkadaslik}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ProfilFoto(ad: k.ad, foto: k.avatar, cerceve: k.cerceve, boyut: 110),
            const SizedBox(height: 10),
            Text(k.ad,
                textAlign: TextAlign.center,
                style:
                    const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            if (k.kullaniciAdi.isNotEmpty)
              Text('@${k.kullaniciAdi}',
                  style: const TextStyle(color: pIkincil)),
            if (k.bio.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(k.bio, textAlign: TextAlign.center),
              ),
            if (arkadaslik != null)
              TextButton(
                onPressed: () async {
                  final evet = await onayla(c, 'Arkadaşlıktan çıkarılsın mı?',
                      '${k.ad} arkadaş listenden kaldırılacak.',
                      evet: 'Çıkar');
                  if (!evet || !c.mounted) return;
                  await _dene(context, () => Sosyal.sil(arkadaslik.id));
                  if (c.mounted) Navigator.pop(c);
                },
                child: const Text('Arkadaşlıktan çıkar'),
              ),
          ]),
        ),
      ),
    );

/// Gelen istekler: Kabul et / Reddet.
class GelenIstekler extends StatelessWidget {
  const GelenIstekler(this.gelen, {super.key});
  final List<Istek> gelen;

  @override
  Widget build(BuildContext context) => PKart(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          PBaslik('Bekleyen istekler · ${gelen.length}'),
          if (gelen.isEmpty) const PBos('Bekleyen istek yok.'),
          for (final i in gelen) ...[
            _kisiSatiri(i.kisi, onTap: () => kisiGoster(context, i.kisi)),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              OutlinedButton(
                onPressed: () =>
                    _dene(context, () => Sosyal.yanitla(i.id, false)),
                child: const Text('Reddet'),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: () =>
                    _dene(context, () => Sosyal.yanitla(i.id, true)),
                child: const Text('Kabul et'),
              ),
            ]),
          ],
        ]),
      );
}

class ArkadaslarSekmesi extends StatefulWidget {
  const ArkadaslarSekmesi({super.key});

  @override
  State<ArkadaslarSekmesi> createState() => _ArkadaslarSekmesiState();
}

class _ArkadaslarSekmesiState extends State<ArkadaslarSekmesi> {
  String _sorgu = '';

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([Sosyal.durum, Sosyal.hata]),
        builder: (context, _) {
          final d = Sosyal.durum.value;
          final hata = Sosyal.hata.value;
          if (d == null) {
            return PKart(
              child: Column(children: [
                PBos(hata ?? 'Yükleniyor…'),
                if (hata != null)
                  OutlinedButton(
                      onPressed: Sosyal.yenile,
                      child: const Text('Tekrar dene')),
              ]),
            );
          }
          final liste = [
            for (final a in d.arkadaslar)
              if (_sorgu.trim().isEmpty ||
                  eslesir('${a.kisi.ad} ${a.kisi.kullaniciAdi}', _sorgu))
                a
          ];
          return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (hata != null) PBos(hata),
                PKart(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Arkadaşlık kodun',
                            style: TextStyle(color: pIkincil, fontSize: 12)),
                        Row(children: [
                          Expanded(
                            child: SelectableText(d.ben.kod,
                                style: const TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 2)),
                          ),
                          IconButton(
                            tooltip: 'Kodu kopyala',
                            icon: const Icon(Icons.copy_outlined),
                            onPressed: () async {
                              await Clipboard.setData(
                                  ClipboardData(text: d.ben.kod));
                              if (context.mounted) {
                                bildir(context, 'Kod kopyalandı.');
                              }
                            },
                          ),
                        ]),
                        Wrap(spacing: 8, children: [
                          FilledButton.icon(
                            onPressed: () =>
                                profilAc(context, const KisiAramaEkrani()),
                            icon: const Icon(Icons.person_add_alt),
                            label: const Text('Arkadaş ekle'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => davetEt(d.ben.kod),
                            icon: const Icon(Icons.share_outlined),
                            label: const Text('Davet et'),
                          ),
                        ]),
                      ]),
                ),
                GelenIstekler(d.gelen),
                if (d.giden.isNotEmpty)
                  PKart(
                    child: Column(children: [
                      const PBaslik('Gönderdiğin istekler'),
                      for (final i in d.giden)
                        _kisiSatiri(i.kisi,
                            son: TextButton(
                              onPressed: () =>
                                  _dene(context, () => Sosyal.sil(i.id)),
                              child: const Text('Geri çek'),
                            )),
                    ]),
                  ),
                PKart(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        PBaslik('Arkadaşlar · ${d.arkadaslar.length}',
                            eylem: 'Yenile', onEylem: Sosyal.yenile),
                        TextField(
                          decoration: const InputDecoration(
                              prefixIcon: Icon(Icons.search),
                              hintText: 'Arkadaşlarında ara'),
                          onChanged: (v) => setState(() => _sorgu = v),
                        ),
                        if (liste.isEmpty)
                          const PBos('Gösterilecek arkadaş yok.'),
                        for (final a in liste)
                          _kisiSatiri(a.kisi,
                              son: const Icon(Icons.chevron_right),
                              onTap: () => kisiGoster(context, a.kisi,
                                  arkadaslik: a)),
                      ]),
                ),
              ]);
        },
      );
}

class KisiAramaEkrani extends StatefulWidget {
  const KisiAramaEkrani({super.key});

  @override
  State<KisiAramaEkrani> createState() => _KisiAramaEkraniState();
}

class _KisiAramaEkraniState extends State<KisiAramaEkrani> {
  final _alan = TextEditingController();
  List<Kisi>? _sonuc;
  String? _hata;
  bool _mesgul = false;

  @override
  void dispose() {
    _alan.dispose();
    super.dispose();
  }

  Future<void> _ara() async {
    if (_mesgul) return;
    setState(() {
      _mesgul = true;
      _hata = null;
    });
    try {
      final l = await Sosyal.ara(_alan.text);
      if (mounted) setState(() => _sonuc = l);
    } catch (e) {
      if (mounted) setState(() => _hata = hataYazisi(e));
    } finally {
      if (mounted) setState(() => _mesgul = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Kişi ara')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          TextField(
            controller: _alan,
            autofocus: true,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _ara(),
            decoration: InputDecoration(
              hintText: 'Takma ad, kullanıcı adı veya kod',
              suffixIcon: IconButton(
                  icon: const Icon(Icons.search), onPressed: _ara),
            ),
          ),
          if (_mesgul) const LinearProgressIndicator(),
          if (_hata != null) PBos(_hata!),
          if (_sonuc != null && _sonuc!.isEmpty) const PBos('Kimse bulunamadı.'),
          for (final k in _sonuc ?? const <Kisi>[])
            _kisiSatiri(k,
                son: TextButton(
                  onPressed: () => _dene(context, () async {
                    await Sosyal.istekGonder(k);
                    if (context.mounted) bildir(context, 'İstek gönderildi.');
                  }),
                  child: const Text('İstek gönder'),
                ),
                onTap: () => kisiGoster(context, k)),
        ]),
      );
}

/// Üst başlıktaki bildirim simgesinin sayfası.
class BildirimMerkezi extends StatelessWidget {
  const BildirimMerkezi({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Bildirimler')),
        body: ListenableBuilder(
          listenable: Listenable.merge([Sosyal.durum, Sosyal.hata]),
          builder: (context, _) =>
              ListView(padding: const EdgeInsets.all(16), children: [
            if (Sosyal.durum.value != null)
              GelenIstekler(Sosyal.durum.value!.gelen)
            else
              PBos(Sosyal.hata.value ?? 'Yükleniyor…'),
            PKart(
              onTap: () => profilAc(context, const Bildirimler()),
              child: const Row(children: [
                Icon(Icons.tune, color: pAna),
                SizedBox(width: 12),
                Expanded(child: Text('Bildirim ayarları ve haftalık hedef')),
                Icon(Icons.chevron_right),
              ]),
            ),
          ]),
        ),
      );
}
