import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../core/depo.dart';
import '../core/tema.dart';
import '../ride/grafik.dart';
import '../ride/surus_detay.dart';
import 'arkadaslar.dart';
import 'duzenle.dart';
import 'hesap.dart';
import 'profil_tema.dart';
import 'sosyal.dart';
import 'veri.dart';

void surusAc(BuildContext context, String id) =>
    profilAc(context, SurusDetay(id: id));

// ---------------------------------------------------------------- Genel Bakış
class GenelBakis extends StatelessWidget {
  const GenelBakis({super.key, required this.surusler, required this.sekmeyeGit});
  final List<SurusOzeti> surusler;
  final ValueChanged<int> sekmeyeGit;

  @override
  Widget build(BuildContext context) {
    final son = surusler.isEmpty ? null : surusler.first;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SurusGrafigi(surusler),
      _sonSurus(context, son),
      _basariKarti(),
      _arkadasKarti(context),
      _cerceveKarti(context),
    ]);
  }

  Widget _sonSurus(BuildContext context, SurusOzeti? s) => PKart(
        onTap: s == null ? null : () => surusAc(context, s.id),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const PBaslik('Son sürüş'),
          const SizedBox(height: 8),
          if (s == null)
            const PBos('Henüz sürüş yok. İlk sürüşünü SÜR sekmesinden başlat.')
          else
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              RotaCizimi(s.iz),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.ad,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 15)),
                      Text(tarihYazisi(s.tarih),
                          style: const TextStyle(color: pIkincil, fontSize: 12)),
                      const SizedBox(height: 6),
                      Text('${mesafeYazisi(s.mesafe)} · ${sureYazisi(s.sureSn)}',
                          style: const TextStyle(
                              fontSize: 17, fontWeight: FontWeight.w700)),
                      Text(
                          'Ort. ${hizYazisi(s.ortHiz)} · ${s.tirmanis.round()} m tırmanış',
                          style: const TextStyle(color: pIkincil, fontSize: 12)),
                    ]),
              ),
              const Icon(Icons.chevron_right, color: pIkincil),
            ]),
        ]),
      );

  Widget _basariKarti() {
    final hepsi = basarilar(surusler);
    final kazanilan = hepsi.where((b) => b.tamam).toList()
      ..sort((a, b) => b.kazanildi!.compareTo(a.kazanildi!));
    final siradaki = hepsi.where((b) => !b.tamam).toList()
      ..sort((a, b) => b.oran.compareTo(a.oran));
    final onizleme = [...kazanilan, ...siradaki].take(4);
    return PKart(
      onTap: () => sekmeyeGit(3),
      child: Column(children: [
        PBaslik('Başarılar · ${kazanilan.length}/${hepsi.length}',
            eylem: 'Tümünü gör', onEylem: () => sekmeyeGit(3)),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final b in onizleme)
            Expanded(
              child: Column(children: [
                Rozet(b, boyut: 54),
                const SizedBox(height: 4),
                Text(b.ad,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 11, color: b.tamam ? pMetin : pIkincil)),
              ]),
            ),
        ]),
      ]),
    );
  }

  Widget _arkadasKarti(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([Sosyal.durum, Sosyal.hata]),
        builder: (context, _) {
          final d = Sosyal.durum.value;
          return PKart(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              PBaslik(
                  d == null ? 'Arkadaşlar' : 'Arkadaşlar · ${d.arkadaslar.length}',
                  eylem: 'Tümünü gör',
                  onEylem: () => sekmeyeGit(2)),
              if (d == null)
                PBos(Sosyal.hata.value ?? 'Yükleniyor…')
              else if (d.arkadaslar.isEmpty)
                const PBos('Henüz arkadaşın yok.')
              else
                SizedBox(
                  height: 86,
                  child: ListView(scrollDirection: Axis.horizontal, children: [
                    for (final a in d.arkadaslar)
                      InkWell(
                        onTap: () => kisiGoster(context, a.kisi, arkadaslik: a),
                        child: SizedBox(
                          width: 68,
                          child: Column(children: [
                            ProfilFoto(
                                ad: a.kisi.ad,
                                foto: a.kisi.avatar,
                                cerceve: a.kisi.cerceve,
                                boyut: 56),
                            const SizedBox(height: 4),
                            Text(a.kisi.ad,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 11)),
                          ]),
                        ),
                      ),
                  ]),
                ),
              Wrap(spacing: 8, children: [
                OutlinedButton.icon(
                  onPressed: d == null
                      ? null
                      : () => profilAc(context, const KisiAramaEkrani()),
                  icon: const Icon(Icons.person_search_outlined),
                  label: const Text('Arkadaş bul'),
                ),
                OutlinedButton.icon(
                  onPressed: () => davetEt(d?.ben.kod),
                  icon: const Icon(Icons.share_outlined),
                  label: const Text('Davet et'),
                ),
              ]),
            ]),
          );
        },
      );

  Widget _cerceveKarti(BuildContext context) {
    final c = cerceveBul(ProfilVeri.cerceve);
    return PKart(
      onTap: () => profilAc(context, const CerceveEkrani()),
      child: Row(children: [
        ProfilFoto(
            ad: depo.ad, foto: ProfilVeri.avatar, cerceve: c.id, boyut: 56),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Profil çerçevesi',
                style: TextStyle(fontWeight: FontWeight.w700)),
            Text(c.ad, style: const TextStyle(color: pIkincil, fontSize: 12)),
          ]),
        ),
        TextButton(
          onPressed: () => profilAc(context, const CerceveEkrani()),
          child: const Text('Değiştir'),
        ),
      ]),
    );
  }
}

Future<void> davetEt(String? kod) => SharePlus.instance.share(ShareParams(
      text: kod == null || kod.isEmpty
          ? 'Kadansas ile bisiklet sürüşlerini kaydet. Sen de katıl!'
          : 'Kadansas’ta beni ekle. Arkadaşlık kodum: $kod',
    ));

// ---------------------------------------------------------------- grafik
class SurusGrafigi extends StatefulWidget {
  const SurusGrafigi(this.surusler, {super.key});
  final List<SurusOzeti> surusler;

  @override
  State<SurusGrafigi> createState() => _SurusGrafigiState();
}

class _SurusGrafigiState extends State<SurusGrafigi> {
  Aralik _aralik = Aralik.gun7;
  Metrik _metrik = Metrik.mesafe;

  static const _aralikAdi = {
    Aralik.gun7: 'Son 7 gün',
    Aralik.gun30: 'Son 30 gün',
    Aralik.ay12: 'Son 12 ay',
  };
  static const _metrikAdi = {
    Metrik.mesafe: 'Mesafe',
    Metrik.sure: 'Süre',
    Metrik.surus: 'Sürüş',
    Metrik.hiz: 'Ort. hız',
  };

  String _deger(double v) => switch (_metrik) {
        Metrik.mesafe => '${v.toStringAsFixed(1).replaceAll('.', ',')} km',
        Metrik.sure => '${v.round()} dk',
        Metrik.surus => '${v.round()} sürüş',
        Metrik.hiz => '${v.toStringAsFixed(1).replaceAll('.', ',')} km/sa',
      };

  Widget _secim<T>(Map<T, String> adlar, T secili, ValueChanged<T> sec) =>
      Wrap(spacing: 6, children: [
        for (final e in adlar.entries)
          ChoiceChip(
            label: Text(e.value, style: const TextStyle(fontSize: 12)),
            selected: e.key == secili,
            showCheckmark: false,
            onSelected: (_) => sec(e.key),
          ),
      ]);

  @override
  Widget build(BuildContext context) {
    final s = seri(widget.surusler, _aralik, _metrik, DateTime.now());
    String x(double v) {
      final t = s[v.round().clamp(0, s.length - 1).toInt()].tarih;
      return _aralik == Aralik.ay12
          ? '${ayAdi(t.month)} ${t.year}'
          : '${t.day} ${ayAdi(t.month)}';
    }

    return PKart(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const PBaslik('Sürüş istatistikleri'),
        const SizedBox(height: 6),
        _secim<Aralik>(_aralikAdi, _aralik, (v) => setState(() => _aralik = v)),
        _secim<Metrik>(_metrikAdi, _metrik, (v) => setState(() => _metrik = v)),
        const SizedBox(height: 8),
        CizgiGrafik(
          // Aralık değişince dokunulan nokta sıfırlansın.
          key: ValueKey('$_aralik-$_metrik'),
          baslik: _metrikAdi[_metrik]!,
          noktalar: [
            for (var i = 0; i < s.length; i++)
              GrafikNoktasi(i.toDouble(), s[i].deger, renk: pAna),
          ],
          xYazi: x,
          yYazi: _deger,
          enAzAralik: 1,
          sifirdanBasla: true,
        ),
        if (s.every((n) => n.deger == 0)) const PBos('Bu aralıkta sürüş yok.'),
      ]),
    );
  }
}

// ---------------------------------------------------------------- Sürüşler
class SuruslerSekmesi extends StatelessWidget {
  const SuruslerSekmesi(this.surusler, {super.key});
  final List<SurusOzeti> surusler;

  @override
  Widget build(BuildContext context) {
    if (surusler.isEmpty) {
      return const PKart(child: PBos('Tamamlanmış sürüşün henüz yok.'));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final s in surusler)
        PKart(
          onTap: () => surusAc(context, s.id),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            RotaCizimi(s.iz, boyut: 72),
            const SizedBox(width: 12),
            Expanded(
              child:
                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.ad,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(tarihYazisi(s.tarih),
                    style: const TextStyle(color: pIkincil, fontSize: 12)),
                const SizedBox(height: 4),
                Text('${mesafeYazisi(s.mesafe)} · ${sureYazisi(s.sureSn)}',
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(
                    'Ort. ${hizYazisi(s.ortHiz)} · En yüksek ${hizYazisi(s.maxHiz)}\n'
                    'Tırmanış ${s.tirmanis.round()} m',
                    style: const TextStyle(color: pIkincil, fontSize: 12)),
              ]),
            ),
          ]),
        ),
    ]);
  }
}

// ---------------------------------------------------------------- Başarılar
class BasarilarSekmesi extends StatelessWidget {
  const BasarilarSekmesi(this.surusler, {super.key});
  final List<SurusOzeti> surusler;

  @override
  Widget build(BuildContext context) {
    final hepsi = basarilar(surusler);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final k in basariKategorileri)
        PKart(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            PBaslik(k),
            for (final b in hepsi.where((b) => b.kategori == k))
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Row(children: [
                  Rozet(b, boyut: 50),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(b.ad,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700)),
                          Text(b.aciklama,
                              style: const TextStyle(
                                  color: pIkincil, fontSize: 12)),
                          if (b.tamam)
                            Text('Kazanıldı: ${tarihYazisi(b.kazanildi!)}',
                                style:
                                    const TextStyle(color: pAna, fontSize: 12))
                          else ...[
                            const SizedBox(height: 4),
                            LinearProgressIndicator(
                                value: b.oran, backgroundColor: pCizgi),
                            Text('%${(b.oran * 100).floor()} tamamlandı',
                                style: const TextStyle(
                                    color: pIkincil, fontSize: 11)),
                          ],
                        ]),
                  ),
                ]),
              ),
          ]),
        ),
    ]);
  }
}

// ---------------------------------------------------------------- Rekorlar
class RekorlarSekmesi extends StatelessWidget {
  const RekorlarSekmesi(this.surusler, {super.key});
  final List<SurusOzeti> surusler;

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final r in rekorlar(surusler))
          PKart(
            onTap:
                r.surus == null ? null : () => surusAc(context, r.surus!.id),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(r.ad,
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, color: pIkincil)),
              Text(r.deger,
                  style: const TextStyle(
                      fontSize: 28, fontWeight: FontWeight.w800)),
              if (r.surus != null)
                Text('${r.surus!.ad} · ${tarihYazisi(r.surus!.tarih)}',
                    style: const TextStyle(color: pAna, fontSize: 12)),
              const SizedBox(height: 4),
              Text(r.aciklama,
                  style: const TextStyle(color: pIkincil, fontSize: 12)),
            ]),
          ),
        const Padding(
          padding: EdgeInsets.all(8),
          child: Text(
              'Değerler telefonun GPS ölçümlerinden hesaplanır; yaklaşık kabul et.',
              style: TextStyle(color: pIkincil, fontSize: 12)),
        ),
      ]);
}
