import 'package:flutter/material.dart';

import '../core/tema.dart';
import 'analiz.dart';
import 'grafik.dart';
import 'motor.dart';

const _bantBilgisi = {
  EgimBandi.inis: ('İniş', maviKoyu),
  EgimBandi.duz: ('Düz (%3 altı)', gri),
  EgimBandi.hafif: ('Hafif %3–6', Color(0xFF5E9E6B)),
  EgimBandi.orta: ('Orta %6–10', Color(0xFFD9932F)),
  EgimBandi.dik: ('Dik %10+', kirmizi),
};

const _durusRengi = Color(0xFFD9932F);

String sureKisa(double sn) {
  final s = sn.round();
  final ss = (s % 60).toString().padLeft(2, '0');
  if (s < 3600) return '${s ~/ 60}:$ss';
  return '${s ~/ 3600}:${((s % 3600) ~/ 60).toString().padLeft(2, '0')}:$ss';
}

String _yuzde(double e) => '%${e.toStringAsFixed(1).replaceAll('.', ',')}';
String _km(double m) =>
    '${(m / 1000).toStringAsFixed(2).replaceAll('.', ',')} km';
String _hiz(double ms) =>
    '${(ms * 3.6).toStringAsFixed(1).replaceAll('.', ',')} km/sa';

/// Sürüş analizi: özet, grafikler, yokuşlar ve duraklamalar.
class AnalizPaneli extends StatelessWidget {
  const AnalizPaneli({
    super.key,
    required this.analiz,
    required this.ornekler,
    required this.molaSn,
    this.anlikHiz,
  });

  final SurusAnalizi analiz;
  final List<Ornek> ornekler;
  final double molaSn;
  final double? anlikHiz; // m/s; doluysa canlı ekran

  Widget _kutu(String baslik, String deger) => Container(
        width: 102,
        padding: const EdgeInsets.all(9),
        decoration: BoxDecoration(
          color: beyaz,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: asfalt, width: 1.2),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(baslik, style: const TextStyle(fontSize: 11, color: gri)),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(deger,
                style: const TextStyle(
                    fontSize: 17, fontWeight: FontWeight.w800)),
          ),
        ]),
      );

  Widget _kart(Widget ic) => Card(
      child: Padding(padding: const EdgeInsets.all(12), child: ic));

  Widget _baslik(String s) => Text(s,
      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15));

  Widget _cizelge() {
    final d = analiz.dilimler;
    if (d.isEmpty) return const SizedBox.shrink();
    final bas = d.first.bas, toplam = d.last.bit - bas;
    return _kart(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _baslik('Hareket ve duruş'),
      const SizedBox(height: 8),
      ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: SizedBox(
          height: 22,
          width: double.infinity,
          child: CustomPaint(painter: _CizelgeCizici(d, bas, toplam)),
        ),
      ),
      const SizedBox(height: 6),
      Text(
          'Mavi: hareket ${sureKisa(analiz.hareketSn)} · '
          'Turuncu: duruş ${sureKisa(analiz.durusSn)}',
          style: const TextStyle(fontSize: 12, color: gri)),
    ]));
  }

  Widget _dagilim() {
    final toplam = analiz.bantlar.values.fold(0.0, (a, b) => a + b);
    if (toplam <= 0) return const SizedBox.shrink();
    return _kart(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _baslik('Hangi eğimde ne kadar yol'),
      for (final b in EgimBandi.values)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(children: [
            SizedBox(
                width: 96,
                child: Text(_bantBilgisi[b]!.$1,
                    style: const TextStyle(fontSize: 12))),
            Expanded(
              child: LinearProgressIndicator(
                value: analiz.bantlar[b]! / toplam,
                minHeight: 12,
                color: _bantBilgisi[b]!.$2,
                backgroundColor: const Color(0x14171717),
              ),
            ),
            SizedBox(
                width: 68,
                child: Text(_km(analiz.bantlar[b]!),
                    textAlign: TextAlign.right,
                    style: const TextStyle(fontSize: 12))),
          ]),
        ),
    ]));
  }

  Widget _yokuslar() => _kart(
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _baslik('Tırmanışlar (${analiz.tirmanislar.length})'),
        if (analiz.tirmanislar.isEmpty)
          const Text('En az 100 m süren %3 üstü bir yokuş yok.',
              style: TextStyle(color: gri)),
        for (final (i, t) in analiz.tirmanislar.indexed)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
                '${i + 1}. ${_km(t.basM)} noktasında · ${mesafeYazisi(t.uzunluk)} · '
                '${t.kazanc.round()} m yükseliş\n'
                'ortalama ${_yuzde(t.ortEgim)} · en dik ${_yuzde(t.enDik)}'),
          ),
      ]));

  Widget _duraklamalar() => _kart(
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _baslik('Duraklamalar (${analiz.duruslar.length})'),
        if (analiz.duruslar.isEmpty)
          const Text('20 saniyeden uzun duraklama yok.',
              style: TextStyle(color: gri)),
        for (final d in analiz.duruslar)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text('${_km(d.mesafe)} noktasında · ${sureKisa(d.sure)}'),
          ),
      ]));

  @override
  Widget build(BuildContext context) {
    final a = analiz;
    if (ornekler.length < 2) {
      return _kart(const Text(
          'Analiz için veri yok. Yeni sürüşlerde yol aldıkça burada görünür.'));
    }
    final hizlar = [
      for (final o in ornekler)
        GrafikNoktasi(o.t, o.hiz * 3.6, kopuk: o.kopuk)
    ];
    final yukseklik = [
      for (final p in a.profil)
        GrafikNoktasi(p.mesafe, p.yukseklik,
            renk: _bantBilgisi[egimBandi(p.egim)]!.$2, kopuk: p.kopuk)
    ];
    final egim = [
      for (final p in a.profil)
        GrafikNoktasi(p.mesafe, p.egim,
            renk: _bantBilgisi[egimBandi(p.egim)]!.$2, kopuk: p.kopuk)
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(spacing: 6, runSpacing: 6, children: [
        if (anlikHiz != null) _kutu('Anlık hız', _hiz(anlikHiz!)),
        if (anlikHiz != null) _kutu('Anlık eğim', _yuzde(a.guncelEgim)),
        _kutu('Ortalama', _hiz(a.ortHiz)),
        _kutu('En yüksek', _hiz(a.maxHiz)),
        _kutu('Hareket', sureKisa(a.hareketSn)),
        _kutu('Duruş', sureKisa(a.durusSn)),
        _kutu('Mola', sureKisa(molaSn)),
        _kutu('Tırmanış', '${a.toplamTirmanis.round()} m'),
        _kutu('İniş', '${a.toplamInis.round()} m'),
        _kutu('En dik yokuş', _yuzde(a.enDikYokus)),
      ]),
      _kart(CizgiGrafik(
        baslik: 'Hız',
        noktalar: hizlar,
        xYazi: sureKisa,
        yYazi: (v) => '${v.round()} km/sa',
        sifirdanBasla: true,
      )),
      _cizelge(),
      _kart(CizgiGrafik(
        baslik: 'Yükseklik',
        noktalar: yukseklik,
        xYazi: _km,
        yYazi: (v) => '${v.round()} m',
        enAzAralik: 30,
      )),
      _kart(CizgiGrafik(
        baslik: 'Eğim',
        noktalar: egim,
        xYazi: _km,
        yYazi: _yuzde,
        enAzAralik: 10,
      )),
      _dagilim(),
      _yokuslar(),
      _duraklamalar(),
      const Padding(
        padding: EdgeInsets.all(6),
        child: Text(
            'Yükseklik ve eğim telefonun GPS\'inden hesaplanır; yaklaşık değerdir.',
            style: TextStyle(fontSize: 12, color: gri)),
      ),
    ]);
  }
}

class _CizelgeCizici extends CustomPainter {
  _CizelgeCizici(this.d, this.bas, this.toplam);
  final List<Dilim> d;
  final double bas, toplam;

  @override
  void paint(Canvas canvas, Size size) {
    if (toplam <= 0) return;
    for (final x in d) {
      final sol = (x.bas - bas) / toplam * size.width;
      final sag = (x.bit - bas) / toplam * size.width;
      canvas.drawRect(Rect.fromLTRB(sol, 0, sag, size.height),
          Paint()..color = x.hareket ? mavi : _durusRengi);
    }
  }

  @override
  bool shouldRepaint(_CizelgeCizici eski) => true;
}

/// Sürüş sürerken açılan canlı analiz.
class CanliAnaliz extends StatelessWidget {
  const CanliAnaliz({super.key, required this.motor});
  final SurusMotoru motor;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Canlı analiz')),
        body: SafeArea(
          child: ListenableBuilder(
            listenable: motor,
            builder: (context, _) =>
                ListView(padding: const EdgeInsets.all(10), children: [
              AnalizPaneli(
                analiz: motor.analiz,
                ornekler: motor.ornekler,
                molaSn: motor.molaSuresi.inSeconds.toDouble(),
                anlikHiz:
                    motor.duraklatildi ? 0 : (motor.konum?.speed ?? 0),
              ),
            ]),
          ),
        ),
      );
}
