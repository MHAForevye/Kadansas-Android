import 'dart:math';

import 'package:flutter/material.dart';

import '../core/tema.dart';

/// Grafikteki tek nokta. [kopuk] ise öncekiyle çizgiyle birleştirilmez.
class GrafikNoktasi {
  const GrafikNoktasi(this.x, this.y, {this.renk = mavi, this.kopuk = false});
  final double x, y;
  final Color renk;
  final bool kopuk;
}

const _enCokNokta = 320; // ekranda bundan fazlası görünmez

List<GrafikNoktasi> _seyrelt(List<GrafikNoktasi> n) {
  if (n.length <= _enCokNokta) return n;
  final adim = n.length / _enCokNokta;
  final s = <GrafikNoktasi>[];
  for (var k = 0; k < _enCokNokta; k++) {
    final bas = (k * adim).floor();
    final bit = min(n.length, ((k + 1) * adim).floor());
    var y = 0.0;
    var kopuk = false;
    for (var i = bas; i < bit; i++) {
      y += n[i].y;
      kopuk = kopuk || n[i].kopuk;
    }
    final orta = n[(bas + bit - 1) ~/ 2];
    s.add(GrafikNoktasi(orta.x, y / (bit - bas),
        renk: orta.renk, kopuk: kopuk));
  }
  // Son ölçüm her zaman görünsün (canlı ekran).
  s.add(n.last);
  return s;
}

/// Dokununca o noktanın değerini gösteren çizgi grafik.
class CizgiGrafik extends StatefulWidget {
  const CizgiGrafik({
    super.key,
    required this.baslik,
    required this.noktalar,
    required this.xYazi,
    required this.yYazi,
    this.enAzAralik = 10,
    this.sifirdanBasla = false,
  });

  final String baslik;
  final List<GrafikNoktasi> noktalar;
  final String Function(double) xYazi, yYazi;
  final double enAzAralik; // küçük oynamalar dağ gibi görünmesin
  final bool sifirdanBasla;

  @override
  State<CizgiGrafik> createState() => _CizgiGrafikState();
}

class _CizgiGrafikState extends State<CizgiGrafik> {
  double? _dokunulan; // 0..1

  void _dokun(Offset yer, double genislik) => setState(
      () => _dokunulan = (yer.dx / genislik).clamp(0.0, 1.0).toDouble());

  @override
  Widget build(BuildContext context) {
    final n = _seyrelt(widget.noktalar);
    final baslik = Text(widget.baslik,
        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15));
    if (n.length < 2) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        baslik,
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 24),
          child: Text('Grafik için biraz daha yol gerekli.',
              style: TextStyle(color: gri)),
        ),
      ]);
    }

    var alt = n.first.y, ust = n.first.y;
    for (final p in n) {
      alt = min(alt, p.y);
      ust = max(ust, p.y);
    }
    if (widget.sifirdanBasla) alt = min(alt, 0);
    if (ust - alt < widget.enAzAralik) {
      if (widget.sifirdanBasla && alt == 0) {
        ust = widget.enAzAralik;
      } else {
        final orta = (ust + alt) / 2;
        alt = orta - widget.enAzAralik / 2;
        ust = orta + widget.enAzAralik / 2;
      }
    }

    final ilkX = n.first.x, sonX = n.last.x;
    GrafikNoktasi? secili;
    if (_dokunulan != null) {
      final x = ilkX + (sonX - ilkX) * _dokunulan!;
      secili = n.reduce((a, b) => (a.x - x).abs() <= (b.x - x).abs() ? a : b);
    }
    const kucuk = TextStyle(fontSize: 11, color: gri);

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(child: baslik),
        if (secili != null)
          Text('${widget.yYazi(secili.y)} · ${widget.xYazi(secili.x)}',
              style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: maviKoyu)),
      ]),
      const SizedBox(height: 4),
      Text(widget.yYazi(ust), style: kucuk),
      LayoutBuilder(
        builder: (context, c) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) => _dokun(d.localPosition, c.maxWidth),
          onHorizontalDragUpdate: (d) => _dokun(d.localPosition, c.maxWidth),
          child: CustomPaint(
            size: Size(c.maxWidth, 130),
            painter: _Cizici(n, alt, ust, secili),
          ),
        ),
      ),
      Text(widget.yYazi(alt), style: kucuk),
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text(widget.xYazi(ilkX), style: kucuk),
        Text(widget.xYazi(sonX), style: kucuk),
      ]),
    ]);
  }
}

class _Cizici extends CustomPainter {
  _Cizici(this.n, this.alt, this.ust, this.secili);
  final List<GrafikNoktasi> n;
  final double alt, ust;
  final GrafikNoktasi? secili;

  @override
  void paint(Canvas canvas, Size size) {
    final ilkX = n.first.x, sonX = n.last.x;
    double px(double x) =>
        sonX == ilkX ? 0 : (x - ilkX) / (sonX - ilkX) * size.width;
    double py(double y) =>
        size.height - (y - alt) / (ust - alt) * size.height;

    final izgara = Paint()
      ..color = const Color(0x22171717)
      ..strokeWidth = 1;
    for (var i = 0; i <= 4; i++) {
      final y = size.height * i / 4;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), izgara);
    }
    // Eksi değer varsa sıfır çizgisi belirgin olsun.
    if (alt < 0 && ust > 0) {
      canvas.drawLine(
          Offset(0, py(0)),
          Offset(size.width, py(0)),
          Paint()
            ..color = const Color(0x88171717)
            ..strokeWidth = 1.2);
    }

    final taban = py(alt < 0 && ust > 0 ? 0 : alt);
    for (var i = 1; i < n.length; i++) {
      final a = n[i - 1], b = n[i];
      if (b.kopuk) continue;
      final ax = px(a.x), bx = px(b.x), ay = py(a.y), by = py(b.y);
      canvas.drawPath(
          Path()
            ..moveTo(ax, taban)
            ..lineTo(ax, ay)
            ..lineTo(bx, by)
            ..lineTo(bx, taban)
            ..close(),
          Paint()..color = b.renk.withValues(alpha: 0.18));
      canvas.drawLine(
          Offset(ax, ay),
          Offset(bx, by),
          Paint()
            ..color = b.renk
            ..strokeWidth = 2.4
            ..strokeCap = StrokeCap.round);
    }

    final s = secili;
    if (s != null) {
      final yer = Offset(px(s.x), py(s.y));
      canvas.drawLine(Offset(yer.dx, 0), Offset(yer.dx, size.height),
          Paint()..color = maviKoyu);
      canvas.drawCircle(yer, 4.5, Paint()..color = maviKoyu);
    }
  }

  @override
  bool shouldRepaint(_Cizici eski) => true;
}
