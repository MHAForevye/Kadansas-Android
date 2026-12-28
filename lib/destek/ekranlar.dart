import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../core/depo.dart';
import '../core/kadansas_ui.dart';
import '../core/tema.dart';
import '../data/sunucu.dart';
import '../privacy/gizlilik.dart';
import 'model.dart';
import 'servis.dart';
import 'susler.dart';
import 'yonetim.dart';

void _git(BuildContext context, Widget w) =>
    Navigator.push(context, MaterialPageRoute(builder: (_) => w));

const destekMetni =
    'Kadansas\'ı geliştirmeye devam edebilmemiz için özel günlerde gönüllü destek verebilirsin. '
    'Kadansas\'ın temel özellikleri ücretsizdir. Destek tamamen isteğe bağlıdır. '
    'Destek verdiğinde seçtiğin dijital hediyeleri hesabına ekleyebilirsin.';

/// Ana ekran duyurusu. Etkinlik ve bekleyen seçim yoksa hiç görünmez.
class EtkinlikBandi extends StatefulWidget {
  const EtkinlikBandi({super.key});
  @override
  State<EtkinlikBandi> createState() => _EtkinlikBandiState();
}

class _EtkinlikBandiState extends State<EtkinlikBandi> {
  static String? _kapatilan; // sekme değişse de bu oturumda kapalı kalır

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: destek,
        builder: (context, _) {
          final d = destek.durum;
          if (d.secimBekleyen.isNotEmpty) {
            return Card(
              margin: const EdgeInsets.fromLTRB(10, 8, 10, 4),
              child: ListTile(
                leading: const Icon(Icons.card_giftcard, color: maviKoyu),
                title: const Text('Hediyeni seç'),
                subtitle: const Text('Ödemen doğrulandı.'),
                onTap: () => _git(context, SecimEkrani(secim: d.secimBekleyen.first)),
              ),
            );
          }
          final e = d.etkinlik;
          if (e == null || e.id == _kapatilan || onKasim(DateTime.now())) {
            return const SizedBox.shrink();
          }
          return Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
            child: KadansasPanel(
              padding: const EdgeInsets.all(10),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: e.gorsel != null
                      ? Image.network(e.gorsel!, width: 58, height: 58, fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const KadansasIcon('bicycle', size: 48))
                      : const KadansasIcon('bicycle', size: 48),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(e.ad, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                    if (e.aciklama.isNotEmpty)
                      Text(e.aciklama, maxLines: 2, overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12)),
                    Wrap(spacing: 4, children: [
                      if (e.ucretsiz)
                        TextButton(
                            onPressed: () => _git(context, const UcretsizEkrani()),
                            child: const Text('Ücretsiz hediyen')),
                      if (e.destek)
                        TextButton(
                            onPressed: () => _git(context, const DestekEkrani()),
                            child: const Text('Gönüllü destek')),
                    ]),
                  ]),
                ),
                IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.close, size: 20),
                    tooltip: 'Kapat',
                    onPressed: () => setState(() => _kapatilan = e.id)),
              ]),
            ),
          );
        },
      );
}

/// Profil sekmesine eklenen bölüm.
class ProfilDestekBolumu extends StatefulWidget {
  const ProfilDestekBolumu({super.key});
  @override
  State<ProfilDestekBolumu> createState() => _ProfilDestekBolumuState();
}

class _ProfilDestekBolumuState extends State<ProfilDestekBolumu> {
  /// Profil resmi yalnızca bu telefonda durur; EXIF (konum) silinir.
  Future<void> _fotoSec() async {
    try {
      final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 800);
      if (x == null) return;
      final temiz = await compute(temizFoto, await x.readAsBytes());
      final klasor = await getApplicationDocumentsDirectory();
      final yol = '${klasor.path}/profil_${DateTime.now().millisecondsSinceEpoch}.jpg';
      await File(yol).writeAsBytes(temiz);
      final eski = profilFotosu;
      await depo.yaz('profil_foto', yol);
      if (eski != null && await File(eski).exists()) await File(eski).delete();
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) bildir(context, hataYazisi(e));
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: destek,
        builder: (context, _) {
          final d = destek.durum;
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const SizedBox(height: 10),
            ProfilKarti(ad: profilAdi, susler: destek.envanter, foto: profilFotosu, resmeDokun: _fotoSec),
            const Padding(
              padding: EdgeInsets.only(top: 4),
              child: Text('Resmi değiştirmek için dokun. Resmin yalnızca bu telefonda durur.',
                  style: TextStyle(fontSize: 11, color: gri)),
            ),
            if (sunucu.hazir) ...[
              ListTile(
                leading: const Icon(Icons.collections_bookmark_outlined),
                title: const Text('Dijital hediye koleksiyonum'),
                onTap: () => _git(context, const KoleksiyonEkrani()),
              ),
              if (d.secimBekleyen.isNotEmpty)
                ListTile(
                  leading: const Icon(Icons.card_giftcard, color: maviKoyu),
                  title: const Text('Seçilmeyi bekleyen hediyen var'),
                  onTap: () => _git(context, SecimEkrani(secim: d.secimBekleyen.first)),
                ),
              if (d.ucretsiz.isNotEmpty)
                ListTile(
                  leading: const Icon(Icons.redeem),
                  title: const Text('Ücretsiz özel gün hediyesi'),
                  onTap: () => _git(context, const UcretsizEkrani()),
                ),
              if (d.destekAcik)
                ListTile(
                  leading: const Icon(Icons.favorite_border),
                  title: const Text('Geliştiriciye Destek Ol'),
                  onTap: () => _git(context, const DestekEkrani()),
                ),
              if (d.yonetici)
                ListTile(
                  leading: const Icon(Icons.admin_panel_settings_outlined),
                  title: const Text('Destek yönetimi'),
                  onTap: () => _git(context, const YonetimEkrani()),
                ),
              ListTile(
                leading: const Icon(Icons.location_city_outlined),
                title: const Text('Şehrin (isteğe bağlı)'),
                subtitle: const Text('Şehre özel günler için. Konumun kullanılmaz.'),
                trailing: DropdownButton<String>(
                  value: iller.contains(destek.sehir) ? destek.sehir : '',
                  items: [
                    const DropdownMenuItem(value: '', child: Text('Seçme')),
                    for (final il in iller) DropdownMenuItem(value: il, child: Text(il)),
                  ],
                  onChanged: (v) => destek.sehirSec(v == null || v.isEmpty ? null : v),
                ),
              ),
            ],
          ]);
        },
      );
}

/// Bilgilendirme ve paket seçimi.
class DestekEkrani extends StatefulWidget {
  const DestekEkrani({super.key});
  @override
  State<DestekEkrani> createState() => _DestekEkraniState();
}

class _DestekEkraniState extends State<DestekEkrani> {
  @override
  void initState() {
    super.initState();
    destek.yukle();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Geliştiriciye Destek Ol')),
        body: ListenableBuilder(
          listenable: destek,
          builder: (context, _) => ListView(padding: const EdgeInsets.all(16), children: [
            const Text(destekMetni, style: TextStyle(fontSize: 15)),
            const SizedBox(height: 12),
            if (!destek.durum.destekAcik)
              Text(destek.hata ?? 'Destek şu anda kapalı.'),
            for (final p in destek.durum.paketler)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(p.ad, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                    Text(tlYazisi(p.fiyatKurus),
                        style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: maviKoyu)),
                    Text(p.aciklama),
                    const Text('10 dijital hediye · 2 tanesini sen seçersin'),
                    const SizedBox(height: 8),
                    FilledButton(
                        onPressed: () => _git(context, PaketEkrani(paketId: p.id)),
                        child: const Text('Hediyeleri gör')),
                  ]),
                ),
              ),
          ]),
        ),
      );
}

/// Ödemeden önce paketin bütün hediyeleri ve koşullar.
class PaketEkrani extends StatefulWidget {
  const PaketEkrani({super.key, required this.paketId});
  final String paketId;
  @override
  State<PaketEkrani> createState() => _PaketEkraniState();
}

class _PaketEkraniState extends State<PaketEkrani> {
  bool _mesgul = false, _bekliyor = false;

  Future<void> _ode(Paket p) async {
    final evet = await onayla(context, '${p.ad}: ${tlYazisi(p.fiyatKurus)}',
        'Tek seferlik ödemedir; abonelik ve otomatik yenileme yoktur. Ödeme doğrulanınca '
            'bu paketin 10 hediyesinden 2 farklı hediye seçersin.',
        evet: 'Ödemeye geç');
    if (!evet || !mounted) return;
    setState(() => _mesgul = true);
    try {
      await destek.odemeBaslat(p);
      if (mounted) setState(() => _bekliyor = true);
    } catch (e) {
      if (mounted) bildir(context, hataYazisi(e));
    } finally {
      if (mounted) setState(() => _mesgul = false);
    }
  }

  Future<void> _yenile() async {
    await destek.yukle();
    if (!mounted) return;
    final s = destek.durum.secimBekleyen;
    if (s.isEmpty) {
      bildir(context, 'Ödeme henüz doğrulanmadı.');
    } else {
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => SecimEkrani(secim: s.first)));
    }
  }

  String? _engel(Paket p) {
    if (destek.durum.secimBekleyen.isNotEmpty) return 'Önce bekleyen hediye seçimini tamamla.';
    if (!destek.durum.odemeAcik) return 'Ödeme altyapısı henüz açılmadı.';
    if (!p.fiyatOnayli) return 'Bu paketin fiyatı henüz onaylanmadı.';
    if (sunucu.hesapEpostasi == null) {
      return 'Hediyelerin kaybolmaması için önce Profil bölümünden hesabını e-posta ile koru.';
    }
    if (!p.alinabilir) return 'Bu paketin hediyelerinin neredeyse tamamı zaten sende.';
    return null;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: destek,
        builder: (context, _) {
          final bulunan = destek.durum.paketler.where((p) => p.id == widget.paketId);
          if (bulunan.isEmpty) {
            return Scaffold(appBar: AppBar(), body: const Center(child: Text('Destek şu anda kapalı.')));
          }
          final p = bulunan.first;
          final engel = _engel(p);
          return Scaffold(
            appBar: AppBar(title: Text(p.ad)),
            body: ListView(padding: const EdgeInsets.all(12), children: [
              Text('${tlYazisi(p.fiyatKurus)} · tek seferlik',
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
              const Text('Ödeme doğrulandıktan sonra aşağıdaki 10 hediyeden 2 farklısını seçersin. '
                  'Hediyeler yalnızca görünümü değiştirir.'),
              const SizedBox(height: 8),
              for (final h in p.hediyeler)
                Card(
                  child: ListTile(
                    leading: HediyeGorsel(h.gorsel, width: 56, height: 56),
                    title: Text(h.ad),
                    subtitle: Text('${h.aciklama}${h.sahip ? ' (sende var)' : ''}'),
                    onTap: () => hediyeOnizle(context, h),
                  ),
                ),
              const SizedBox(height: 8),
              if (_mesgul) const LinearProgressIndicator(),
              if (engel != null) Text(engel, style: const TextStyle(color: kirmizi)),
              FilledButton(
                  onPressed: _mesgul || engel != null ? null : () => _ode(p),
                  child: Text('${tlYazisi(p.fiyatKurus)} ile destek ol')),
              if (_bekliyor)
                TextButton(onPressed: _yenile, child: const Text('Ödemeyi yaptım, durumu yenile')),
            ]),
          );
        },
      );
}

/// Büyük önizleme. [sec] verilirse seçim düğmesi de gösterir ve true döner.
Future<bool?> hediyeOnizle(BuildContext context, Hediye h, {String? sec}) => showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(h.ad),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(width: 260, height: 220, child: HediyeGorsel(h.gorsel)),
          const SizedBox(height: 8),
          Text(h.aciklama),
          Text('Görüneceği yer: ${h.ekran}', style: const TextStyle(fontSize: 12, color: gri)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Kapat')),
          if (sec != null) FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(sec)),
        ],
      ),
    );

class SecimEkrani extends StatefulWidget {
  const SecimEkrani({super.key, required this.secim});
  final BekleyenSecim secim;
  @override
  State<SecimEkrani> createState() => _SecimEkraniState();
}

class _SecimEkraniState extends State<SecimEkrani> {
  final _secili = <String>{};
  bool _mesgul = false;

  void _degistir(String id) {
    if (_secili.contains(id)) {
      setState(() => _secili.remove(id));
    } else if (_secili.length < 2) {
      setState(() => _secili.add(id));
    } else {
      bildir(context, 'İki hediye seçtin. Değiştirmek için birini kaldır.');
    }
  }

  Future<void> _onayla() async {
    final secilen = widget.secim.hediyeler.where((h) => _secili.contains(h.id)).toList();
    if (secilen.length != 2) return;
    final evet = await onayla(context, 'Seçimin kaydedilsin mi?',
        '${secilen[0].ad}\n${secilen[1].ad}', evet: 'Onayla');
    if (!evet || !mounted) return;
    setState(() => _mesgul = true);
    try {
      await destek.hediyeSec(widget.secim.id, secilen[0].id, secilen[1].id);
      if (!mounted) return;
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => BasariEkrani(hediyeler: secilen)));
    } catch (e) {
      if (mounted) {
        bildir(context, hataYazisi(e));
        setState(() => _mesgul = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text('${widget.secim.paketAd}: 2 hediye seç')),
        body: GridView.count(
          padding: const EdgeInsets.all(12),
          crossAxisCount: 2,
          childAspectRatio: .85,
          children: [
            for (final h in widget.secim.hediyeler)
              Card(
                margin: const EdgeInsets.all(4),
                color: _secili.contains(h.id) ? const Color(0xFFDCE8F6) : beyaz,
                child: InkWell(
                  onTap: () async {
                    final s = await hediyeOnizle(context, h,
                        sec: _secili.contains(h.id) ? 'Seçimi kaldır' : 'Seç');
                    if (s == true && mounted) _degistir(h.id);
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Column(children: [
                      Align(
                          alignment: Alignment.topRight,
                          child: IconButton(
                              visualDensity: VisualDensity.compact,
                              tooltip: 'Seç',
                              icon: Icon(_secili.contains(h.id) ? Icons.check_circle : Icons.circle_outlined,
                                  color: maviKoyu),
                              onPressed: () => _degistir(h.id))),
                      Expanded(child: HediyeGorsel(h.gorsel)),
                      Text(h.ad, textAlign: TextAlign.center, maxLines: 2,
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                    ]),
                  ),
                ),
              ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: FilledButton(
                onPressed: _mesgul || _secili.length != 2 ? null : _onayla,
                child: Text('Seçimi onayla (${_secili.length}/2)')),
          ),
        ),
      );
}

class BasariEkrani extends StatelessWidget {
  const BasariEkrani({super.key, required this.hediyeler});
  final List<Hediye> hediyeler;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Teşekkürler')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Destek işlemin tamamlandı. Hediyelerin hesabına eklendi.',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          for (final h in hediyeler)
            Card(child: ListTile(leading: HediyeGorsel(h.gorsel, width: 56, height: 56), title: Text(h.ad))),
          const SizedBox(height: 12),
          FilledButton(
              onPressed: () => Navigator.pushReplacement(
                  context, MaterialPageRoute(builder: (_) => const KoleksiyonEkrani())),
              child: const Text('Koleksiyonuma git')),
        ]),
      );
}

const _durumAdlari = {
  'bekliyor': 'Bekliyor',
  'tamamlandi': 'Tamamlandı',
  'basarisiz': 'Başarısız',
  'iade': 'İade edildi',
};

class KoleksiyonEkrani extends StatefulWidget {
  const KoleksiyonEkrani({super.key});
  @override
  State<KoleksiyonEkrani> createState() => _KoleksiyonEkraniState();
}

class _KoleksiyonEkraniState extends State<KoleksiyonEkrani> {
  @override
  void initState() {
    super.initState();
    destek.yukle();
  }

  Future<void> _calistir(Future<void> Function() is_) async {
    try {
      await is_();
    } catch (e) {
      if (!mounted) return;
      // Alt sayfa açıkken SnackBar arkada kalır; pencere göster.
      await showDialog<void>(context: context, builder: (c) => AlertDialog(
            content: Text(hataYazisi(e)),
            actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Tamam'))],
          ));
    }
  }

  void _detay(String id) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (c) => ListenableBuilder(
          listenable: destek,
          builder: (c, _) {
            final bulunan = destek.envanter.where((h) => h.id == id);
            if (bulunan.isEmpty) return const SizedBox(height: 80);
            final h = bulunan.first;
            final vitrinVar = destek.envanter.any((x) => x.kategori == 'collection_display');
            return SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  SizedBox(height: 200, child: HediyeGorsel(h.gorsel)),
                  Text(h.ad, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                  Text(h.aciklama, textAlign: TextAlign.center),
                  Text('Görüneceği yer: ${h.ekran}', style: const TextStyle(fontSize: 12, color: gri)),
                  SwitchListTile(
                      title: const Text('Etkin'),
                      value: h.etkin,
                      onChanged: (v) => _calistir(() => destek.etkinlestir(h, v))),
                  if (vitrinVar && h.kategori != 'collection_display')
                    SwitchListTile(
                        title: const Text('Vitrinde göster'),
                        value: h.vitrinde,
                        onChanged: (v) => _calistir(() => destek.vitrineKoy(h, v))),
                ]),
              ),
            );
          },
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Hediye koleksiyonum')),
        body: ListenableBuilder(
          listenable: destek,
          builder: (context, _) => ListView(padding: const EdgeInsets.all(12), children: [
            ProfilKarti(ad: profilAdi, susler: destek.envanter, foto: profilFotosu),
            if (destek.hata != null) Text(destek.hata!),
            for (final bolum in [...koleksiyonBolumleri.keys, ucretsizBolumu]) ...[
              Padding(
                padding: const EdgeInsets.only(top: 14, bottom: 4),
                child: Text(bolum, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              ),
              if (bolumHediyeleri(destek.envanter, bolum).isEmpty)
                const Text('Henüz yok.', style: TextStyle(color: gri)),
              for (final h in bolumHediyeleri(destek.envanter, bolum))
                Card(
                  child: ListTile(
                    leading: HediyeGorsel(h.gorsel, width: 52, height: 52),
                    title: Text(h.ad),
                    subtitle: Text(h.etkin ? 'Etkin' : 'Kapalı'),
                    onTap: () => _detay(h.id),
                  ),
                ),
            ],
            if (destek.durum.islemler.isNotEmpty) ...[
              const Padding(
                padding: EdgeInsets.only(top: 14),
                child: Text('İşlem geçmişi', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              ),
              for (final i in destek.durum.islemler)
                ListTile(
                  title: Text('${i.paketAd} · ${tlYazisi(i.tutarKurus)}'),
                  subtitle: Text('${_durumAdlari[i.durum] ?? i.durum} · '
                      '${i.tarih == null ? '' : isodanIstanbul(i.tarih!.toIso8601String())}'),
                ),
            ],
          ]),
        ),
      );
}

/// Herkese açık; ödeme veya destek çağrısı içermez.
class UcretsizEkrani extends StatefulWidget {
  const UcretsizEkrani({super.key});
  @override
  State<UcretsizEkrani> createState() => _UcretsizEkraniState();
}

class _UcretsizEkraniState extends State<UcretsizEkrani> {
  bool _mesgul = false;

  Future<void> _al(UcretsizHediye u) async {
    setState(() => _mesgul = true);
    try {
      await destek.ucretsizAl(u);
    } catch (e) {
      if (mounted) bildir(context, hataYazisi(e));
    } finally {
      if (mounted) setState(() => _mesgul = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Özel gün hediyesi')),
        body: ListenableBuilder(
          listenable: destek,
          builder: (context, _) => ListView(padding: const EdgeInsets.all(16), children: [
            if (_mesgul) const LinearProgressIndicator(),
            if (destek.durum.ucretsiz.isEmpty) const Text('Şu anda alınabilecek hediye yok.'),
            for (final u in destek.durum.ucretsiz)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(children: [
                    Text(u.etkinlikAd, style: const TextStyle(color: gri)),
                    SizedBox(height: 180, child: HediyeGorsel(u.hediye.gorsel)),
                    Text(u.hediye.ad, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                    Text(u.hediye.aciklama),
                    const SizedBox(height: 8),
                    if (u.alindi)
                      OutlinedButton(
                          onPressed: () => _git(context, const KoleksiyonEkrani()),
                          child: const Text('Koleksiyona git'))
                    else
                      FilledButton(
                          onPressed: _mesgul ? null : () => _al(u),
                          child: const Text('Ücretsiz olarak al')),
                  ]),
                ),
              ),
          ]),
        ),
      );
}
