import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'garaj_model.dart';

Color _hex(String h) => Color(int.parse('FF${h.replaceFirst('#', '')}', radix: 16));

/// Garajdaki bisikleti harita ikonu olarak saydam PNG'ye çizer.
Future<Uint8List> bisikletIkonu(GarajBisikleti b) async {
  final kayit = ui.PictureRecorder();
  final canvas = Canvas(kayit)..scale(.6);
  BisikletCizimi(
    kadroRengi: _hex(b.kadroRengi),
    ikincilRenk: _hex(b.ikincilRenk),
    jantRengi: _hex(b.jantRengi),
    yanakRengi: _hex(b.yanakRengi),
    gidonBandiRengi: _hex(b.gidonBandiRengi),
    seleRengi: _hex(b.seleRengi),
    fren: b.fren,
    jantTipi: b.jantTipi,
    masaTipi: b.masaTipi,
    aktarma: b.aktarma,
    pedal: b.pedal,
    tip: b.tip,
    gidon: b.gidon,
    sele: b.sele,
    teker: b.teker,
    aksesuarlar: b.aksesuarlar,
  )._ressam.paint(canvas, const Size(340, 210));
  final resim = await kayit.endRecording().toImage(204, 126);
  final veri = await resim.toByteData(format: ui.ImageByteFormat.png);
  resim.dispose();
  return veri!.buffer.asUint8List();
}

/// Garajın ilk sürümündeki hafif, etkileşimli 2B bisiklet önizlemesi.
/// Gerçek 3B model değildir; GLB varlıkları geldiğinde bu alan değiştirilebilir.
class BisikletCizimi extends StatelessWidget {
  const BisikletCizimi({
    super.key,
    required this.kadroRengi,
    required this.ikincilRenk,
    required this.jantRengi,
    required this.yanakRengi,
    required this.gidonBandiRengi,
    required this.seleRengi,
    required this.fren,
    required this.jantTipi,
    required this.masaTipi,
    required this.aktarma,
    required this.pedal,
    required this.tip,
    required this.gidon,
    required this.sele,
    required this.teker,
    required this.aksesuarlar,
    this.compact = false,
  });

  final Color kadroRengi;
  final Color ikincilRenk;
  final Color jantRengi;
  final Color yanakRengi;
  final Color gidonBandiRengi;
  final Color seleRengi;
  final String fren;
  final String jantTipi;
  final String masaTipi;
  final String aktarma;
  final String pedal;
  final String tip;
  final String gidon;
  final String sele;
  final String teker;
  final List<String> aksesuarlar;
  final bool compact;

  CustomPainter get _ressam => _BisikletPainter(
          kadroRengi: kadroRengi,
          ikincilRenk: ikincilRenk,
          jantRengi: jantRengi,
          yanakRengi: yanakRengi,
          gidonBandiRengi: gidonBandiRengi,
          seleRengi: seleRengi,
          fren: fren,
          jantTipi: jantTipi,
          masaTipi: masaTipi,
          aktarma: aktarma,
          pedal: pedal,
          tip: tip,
          gidon: gidon,
          sele: sele,
          teker: teker,
          aksesuarlar: aksesuarlar,
      );

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _ressam,
        child: SizedBox(
          width: double.infinity,
          height: compact ? 112 : 210,
        ),
      );
}

class _BisikletPainter extends CustomPainter {
  const _BisikletPainter({
    required this.kadroRengi,
    required this.ikincilRenk,
    required this.jantRengi,
    required this.yanakRengi,
    required this.gidonBandiRengi,
    required this.seleRengi,
    required this.fren,
    required this.jantTipi,
    required this.masaTipi,
    required this.aktarma,
    required this.pedal,
    required this.tip,
    required this.gidon,
    required this.sele,
    required this.teker,
    required this.aksesuarlar,
  });

  final Color kadroRengi;
  final Color ikincilRenk;
  final Color jantRengi;
  final Color yanakRengi;
  final Color gidonBandiRengi;
  final Color seleRengi;
  final String fren;
  final String jantTipi;
  final String masaTipi;
  final String aktarma;
  final String pedal;
  final String tip;
  final String gidon;
  final String sele;
  final String teker;
  final List<String> aksesuarlar;

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 340;
    final sy = size.height / 210;
    canvas.save();
    canvas.scale(sx, sy);

    const back = Offset(65, 143);
    const front = Offset(278, 143);
    final wheelRadius = switch (teker) {
      'fat' => 36.0,
      '12' || '16' || '20' => 27.0,
      '24' || '26' => 29.0,
      _ => 31.0,
    };
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final wheel = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..color = yanakRengi;
    final rim = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..color = jantRengi;

    // Tekerlekler ve seçilen jant görünümü.
    for (final center in [back, front]) {
      canvas.drawCircle(center, wheelRadius, wheel);
      final rimWidth = jantTipi == 'deep' ? 5.5 : 2.5;
      canvas.drawCircle(center, wheelRadius - 5, rim..strokeWidth = rimWidth);
      if (jantTipi == 'spoked') {
        final spokes = Paint()
          ..color = jantRengi.withOpacity(.78)
          ..strokeWidth = 1.15;
        for (var i = 0; i < 12; i++) {
          final angle = i * 3.141592653589793 / 6;
          final inner = Offset(center.dx + 4 * math.cos(angle), center.dy + 4 * math.sin(angle));
          final outer = Offset(center.dx + (wheelRadius - 6) * math.cos(angle), center.dy + (wheelRadius - 6) * math.sin(angle));
          canvas.drawLine(inner, outer, spokes);
        }
      } else if (jantTipi == 'tri_spoke') {
        final tri = Paint()
          ..color = jantRengi
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round;
        for (var i = 0; i < 3; i++) {
          final angle = i * 2 * 3.141592653589793 / 3 - 1.5707963267948966;
          canvas.drawLine(
            center,
            Offset(center.dx + (wheelRadius - 7) * math.cos(angle), center.dy + (wheelRadius - 7) * math.sin(angle)),
            tri,
          );
        }
      } else if (jantTipi == 'disc') {
        canvas.drawCircle(center, wheelRadius - 10, Paint()..color = jantRengi.withOpacity(.28));
        canvas.drawCircle(center, wheelRadius - 10, Paint()
          ..color = jantRengi
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5);
      }
      final hub = Paint()..color = const Color(0xFF596575);
      canvas.drawCircle(center, aktarma == 'internal_hub' && center == back ? 7 : 4, hub);
    }

    final rearHub = back;
    final frontHub = front;
    final bottom = Offset(157, 143);
    final seatTop = Offset(126, 77);
    final headTop = Offset(226, 82);
    final headBottom = Offset(218, 108);

    void frameLine(Offset a, Offset b, {double width = 7, Color? color}) {
      stroke
        ..color = color ?? kadroRengi
        ..strokeWidth = width;
      canvas.drawLine(a, b, stroke);
    }

    // Kadro. Özel tipler yalnızca önizleme oranlarını hafifçe değiştirir.
    final stepThrough = tip == 'step_through';
    if (stepThrough) {
      frameLine(rearHub, Offset(116, 132), width: 7);
      frameLine(Offset(116, 132), headBottom, width: 7);
      frameLine(headBottom, frontHub, width: 7, color: ikincilRenk);
      frameLine(Offset(116, 132), seatTop, width: 7);
      frameLine(seatTop, bottom, width: 7);
    } else {
      frameLine(rearHub, bottom);
      frameLine(bottom, seatTop);
      frameLine(seatTop, rearHub);
      frameLine(seatTop, headTop);
      frameLine(headTop, headBottom);
      frameLine(headBottom, bottom);
      frameLine(headBottom, frontHub, color: ikincilRenk);
    }

    // Maşa türleri önizlemede farklılaştırılır.
    frameLine(headTop, headBottom, width: 9, color: ikincilRenk);
    frameLine(seatTop, Offset(119, 54), width: 6, color: ikincilRenk);
    if (masaTipi == 'suspension' || masaTipi == 'dual_crown') {
      final susp = Paint()
        ..color = const Color(0xFF596575)
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(const Offset(224, 104), const Offset(270, 138), susp);
      canvas.drawLine(const Offset(232, 99), const Offset(264, 99), susp);
      if (masaTipi == 'dual_crown') {
        canvas.drawLine(const Offset(228, 86), const Offset(259, 86), susp..strokeWidth = 4.5);
      }
    }
    canvas.drawCircle(bottom, 8, Paint()..color = const Color(0xFF262B33));
    canvas.drawCircle(bottom, 3.2, Paint()..color = ikincilRenk);

    // Gidon türüne göre farklı çizgi.
    final bar = Paint()
      ..color = gidonBandiRengi
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    switch (gidon) {
      case 'drop':
      case 'gravel':
        final path = Path()
          ..moveTo(226, 82)
          ..lineTo(246, 72)
          ..quadraticBezierTo(262, 66, 258, 84)
          ..lineTo(249, 99);
        canvas.drawPath(path, bar);
        break;
      case 'bullhorn':
        canvas.drawLine(const Offset(226, 82), const Offset(253, 68), bar);
        canvas.drawLine(const Offset(253, 68), const Offset(271, 74), bar);
        break;
      case 'butterfly':
        final path = Path()
          ..moveTo(226, 82)
          ..cubicTo(205, 52, 254, 44, 260, 72)
          ..cubicTo(267, 101, 222, 108, 226, 82);
        canvas.drawPath(path, bar);
        break;
      case 'cruiser':
        final path = Path()
          ..moveTo(226, 82)
          ..quadraticBezierTo(246, 45, 274, 62)
          ..quadraticBezierTo(282, 70, 272, 76);
        canvas.drawPath(path, bar);
        break;
      default:
        canvas.drawLine(const Offset(220, 75), const Offset(267, 75), bar);
        if (gidon == 'riser' || gidon == 'bmx') {
          canvas.drawLine(const Offset(220, 75), const Offset(220, 65), bar);
          canvas.drawLine(const Offset(267, 75), const Offset(267, 65), bar);
        }
    }

    // Sele seçenekleri.
    final saddle = Paint()
      ..color = seleRengi
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    if (sele == 'backrest') {
      canvas.drawLine(const Offset(117, 54), const Offset(117, 28), saddle);
      canvas.drawLine(const Offset(110, 28), const Offset(130, 28), saddle);
      canvas.drawLine(const Offset(111, 45), const Offset(130, 45), saddle);
    } else if (sele == 'banana') {
      final path = Path()
        ..moveTo(104, 46)
        ..quadraticBezierTo(126, 36, 144, 48);
      canvas.drawPath(path, saddle..strokeWidth = 11);
    } else {
      canvas.drawLine(const Offset(106, 47), const Offset(141, 47), saddle);
      if (sele == 'spring') {
        final spring = Paint()
          ..color = ikincilRenk
          ..strokeWidth = 2.5
          ..style = PaintingStyle.stroke;
        canvas.drawLine(const Offset(112, 49), const Offset(109, 62), spring);
        canvas.drawLine(const Offset(135, 49), const Offset(138, 62), spring);
      }
    }

    // Aktarma ve pedal seçimi görsel olarak işlenir.
    frameLine(rearHub, bottom, width: 2.4, color: ikincilRenk);
    if (aktarma == 'road' || aktarma == 'mtb') {
      for (var i = 0; i < (aktarma == 'mtb' ? 4 : 3); i++) {
        canvas.drawCircle(rearHub, 5.5 + i * 2.1, Paint()
          ..color = const Color(0xFF626E7C)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1);
      }
      final derailleur = Paint()..color = const Color(0xFF4B5563)..strokeWidth = 3;
      canvas.drawLine(const Offset(58, 145), const Offset(51, 154), derailleur);
    } else if (aktarma == 'electric') {
      canvas.drawCircle(rearHub, 9, Paint()..color = ikincilRenk);
    }
    canvas.drawCircle(bottom, 14, Paint()
      ..color = const Color(0xFF49515D)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2);
    canvas.drawLine(bottom, const Offset(174, 157), Paint()
      ..color = const Color(0xFF252B32)
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round);
    final pedalPaint = Paint()
      ..color = const Color(0xFF252B32)
      ..strokeWidth = pedal == 'bmx' ? 6 : 4
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      const Offset(174, 157),
      Offset(183, pedal == 'folding' ? 153 : 157),
      pedalPaint,
    );
    if (pedal == 'clipless') {
      canvas.drawCircle(const Offset(183, 157), 3.2, Paint()..color = ikincilRenk);
    }

    // Fren türüne göre önizleme işaretleri.
    final brake = Paint()
      ..color = ikincilRenk
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    if (fren == 'disc_mech' || fren == 'disc_hyd') {
      canvas.drawCircle(frontHub, 12, brake);
      canvas.drawCircle(rearHub, 10, brake);
      canvas.drawCircle(frontHub, 4, Paint()..color = ikincilRenk);
    } else if (fren == 'caliper' || fren == 'v' || fren == 'canti') {
      canvas.drawLine(const Offset(264, 112), const Offset(278, 112), brake);
      canvas.drawLine(const Offset(264, 112), const Offset(270, 124), brake);
      canvas.drawLine(const Offset(51, 112), const Offset(65, 112), brake);
      if (fren == 'v' || fren == 'canti') {
        canvas.drawLine(const Offset(264, 112), const Offset(259, 124), brake);
        canvas.drawLine(const Offset(51, 112), const Offset(46, 124), brake);
      }
    } else if (fren == 'drum' || fren == 'coaster') {
      canvas.drawCircle(rearHub, 8, brake);
    }

    // Basit aksesuar görselleştirmeleri.
    if (aksesuarlar.contains('basket')) {
      final basket = Paint()
        ..color = ikincilRenk
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4;
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              const Rect.fromLTWH(256, 42, 42, 22), const Radius.circular(5)),
          basket);
      canvas.drawLine(const Offset(263, 64), const Offset(265, 75), basket);
      canvas.drawLine(const Offset(291, 64), const Offset(270, 75), basket);
    }
    if (aksesuarlar.contains('front_light')) {
      canvas.drawCircle(const Offset(275, 60), 6,
          Paint()..color = const Color(0xFFFFD56B));
    }
    if (aksesuarlar.contains('rear_light')) {
      canvas.drawCircle(const Offset(45, 91), 5, Paint()..color = const Color(0xFFE65B56));
    }
    if (aksesuarlar.contains('bottle')) {
      canvas.save();
      canvas.translate(165, 103);
      canvas.rotate(-.42);
      canvas.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(-4, -13, 8, 25), const Radius.circular(3)),
        Paint()..color = ikincilRenk,
      );
      canvas.restore();
    }
    if (aksesuarlar.contains('bags')) {
      final bag = Paint()..color = ikincilRenk;
      canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(35, 112, 24, 23), const Radius.circular(4)), bag);
      canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(69, 112, 20, 23), const Radius.circular(4)), bag);
    }
    if (aksesuarlar.contains('child_seat')) {
      final seat = Paint()..color = ikincilRenk..style = PaintingStyle.stroke..strokeWidth = 4;
      canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(40, 63, 30, 30), const Radius.circular(7)), seat);
      canvas.drawLine(const Offset(44, 90), const Offset(50, 106), seat);
    }
    if (aksesuarlar.contains('mudguards')) {
      final guard = Paint()
        ..color = ikincilRenk
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3;
      canvas.drawArc(Rect.fromCircle(center: back, radius: wheelRadius + 8),
          3.55, 2.1, false, guard);
      canvas.drawArc(Rect.fromCircle(center: front, radius: wheelRadius + 8),
          3.55, 2.1, false, guard);
    }
    if (aksesuarlar.contains('rack')) {
      frameLine(const Offset(41, 103), const Offset(85, 103),
          width: 4, color: ikincilRenk);
      frameLine(const Offset(41, 103), const Offset(43, 125),
          width: 4, color: ikincilRenk);
      frameLine(const Offset(85, 103), const Offset(83, 125),
          width: 4, color: ikincilRenk);
    }
    if (aksesuarlar.contains('passenger') || tip == 'rear_seat') {
      final seat = Paint()
        ..color = ikincilRenk
        ..strokeWidth = 10
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(const Offset(43, 92), const Offset(88, 92), seat);
      canvas.drawLine(const Offset(48, 98), const Offset(48, 117), seat..strokeWidth = 4);
    }
    if (tip == 'tandem_road') {
      canvas.drawLine(const Offset(191, 48), const Offset(214, 48), saddle);
      canvas.drawLine(const Offset(193, 52), const Offset(198, 83), stroke
        ..color = kadroRengi
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round);
    }
    if (tip == 'e_city') {
      final battery = Paint()..color = ikincilRenk;
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              const Rect.fromLTWH(153, 82, 37, 20), const Radius.circular(6)),
          battery);
    }
    if (aksesuarlar.contains('kickstand')) {
      frameLine(bottom, const Offset(148, 176), width: 3,
          color: const Color(0xFF505B68));
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _BisikletPainter old) =>
      kadroRengi != old.kadroRengi ||
      ikincilRenk != old.ikincilRenk ||
      jantRengi != old.jantRengi ||
      yanakRengi != old.yanakRengi ||
      gidonBandiRengi != old.gidonBandiRengi ||
      seleRengi != old.seleRengi ||
      fren != old.fren ||
      jantTipi != old.jantTipi ||
      masaTipi != old.masaTipi ||
      aktarma != old.aktarma ||
      pedal != old.pedal ||
      tip != old.tip ||
      gidon != old.gidon ||
      sele != old.sele ||
      teker != old.teker ||
      aksesuarlar != old.aksesuarlar;
}
