import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/depo.dart';
import '../core/tema.dart';
import '../privacy/gizlilik.dart';
import 'servis.dart';
import 'susler.dart';

/// Ev bölgesi (ve istenirse varış) çıkarılmış izle görsel paylaşım ekranını açar.
Future<void> gorselPaylasimAc(BuildContext context,
    {required String ad, required List<LatLng> iz, required double mesafeM, required double sureS}) async {
  final gizli = await varisSor(context, evVar: depo.evMerkezi != null);
  if (gizli == null || !context.mounted) return;
  try {
    final merkez = gizli && iz.isNotEmpty ? await depo.gizliVaris(iz.last) : null;
    final parcalar = kirp(iz, varisMerkezi: merkez);
    if (parcalar.isEmpty) throw const Hata('Gizlenen bölümler çıkınca paylaşılacak yol kalmadı.');
    if (!context.mounted) return;
    await Navigator.push(context, MaterialPageRoute(
        builder: (_) => GorselPaylasim(ad: ad, parcalar: parcalar, mesafeM: mesafeM, sureS: sureS)));
  } catch (e) {
    if (context.mounted) bildir(context, hataYazisi(e));
  }
}

class GorselPaylasim extends StatefulWidget {
  const GorselPaylasim(
      {super.key, required this.ad, required this.parcalar, required this.mesafeM, required this.sureS});
  final String ad;
  final List<List<LatLng>> parcalar;
  final double mesafeM, sureS;
  @override
  State<GorselPaylasim> createState() => _GorselPaylasimState();
}

class _GorselPaylasimState extends State<GorselPaylasim> {
  final _anahtar = GlobalKey();
  bool _sade = false, _damga = true, _mesgul = false;

  Future<void> _paylas() async {
    setState(() => _mesgul = true);
    try {
      final sinir = _anahtar.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final resim = await sinir.toImage(pixelRatio: 1080 / sinir.size.width);
      final veri = await resim.toByteData(format: ui.ImageByteFormat.png);
      resim.dispose();
      final klasor = await getTemporaryDirectory();
      final dosya = File('${klasor.path}/kadansas_surus.png');
      await dosya.writeAsBytes(veri!.buffer.asUint8List(), flush: true);
      await SharePlus.instance.share(ShareParams(
          text: '${widget.ad} — Kadansas', files: [XFile(dosya.path, mimeType: 'image/png')]));
    } catch (e) {
      if (mounted) bildir(context, hataYazisi(e));
    } finally {
      if (mounted) setState(() => _mesgul = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sablon = _sade ? null : destek.etkin('route_share_template');
    final damga = destek.etkin('route_stamp');
    final renk = sablon == null ? asfalt : Color(sablon.yaziRengi);
    final cizgi = switch (sablon?.katman) {
      'middle' => const Color(0xFF22E3FF),
      'large' => const Color(0xFFFFD77A),
      _ => maviKoyu,
    };
    return Scaffold(
      appBar: AppBar(title: const Text('Paylaşım önizlemesi')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        RepaintBoundary(
          key: _anahtar,
          child: AspectRatio(
            aspectRatio: 4 / 5,
            child: LayoutBuilder(builder: (context, k) {
              final g = k.maxWidth, y = k.maxHeight;
              return Container(
                decoration: BoxDecoration(
                  color: kagit,
                  image: sablon == null
                      ? null
                      : DecorationImage(image: hediyeResmi(sablon.gorsel), fit: BoxFit.cover),
                ),
                child: Stack(children: [
                  Positioned(
                    left: g * .1, right: g * .1, top: y * .17, height: y * .52,
                    child: CustomPaint(painter: _IzBoyayici(widget.parcalar, cizgi)),
                  ),
                  Positioned(
                    left: g * .1, right: g * .1, top: y * .74, height: y * .18,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Text(widget.ad,
                            style: TextStyle(color: renk, fontSize: 18, fontWeight: FontWeight.w700)),
                        Text('${mesafeYazisi(widget.mesafeM)} · ${sureYazisi(widget.sureS)}',
                            style: TextStyle(color: renk, fontSize: 28, fontWeight: FontWeight.w900)),
                        Text('Kadansas', style: TextStyle(color: renk, fontSize: 12)),
                      ]),
                    ),
                  ),
                  if (damga != null && _damga)
                    Positioned(
                        right: g * .05, top: y * .57,
                        child: HediyeGorsel(damga.gorsel, width: g * .24, height: g * .24)),
                ]),
              );
            }),
          ),
        ),
        const SizedBox(height: 8),
        if (destek.etkin('route_share_template') != null)
          SwitchListTile(
              title: const Text('Normal tasarımı kullan'),
              value: _sade,
              onChanged: (v) => setState(() => _sade = v)),
        if (damga != null)
          SwitchListTile(
              title: const Text('Hatıra damgası ekle'),
              value: _damga,
              onChanged: (v) => setState(() => _damga = v)),
        const Text('Görselde harita zemini yoktur; yalnızca sürüş izi çizilir.',
            style: TextStyle(fontSize: 12, color: gri)),
        FilledButton.icon(
            onPressed: _mesgul ? null : _paylas,
            icon: const Icon(Icons.share),
            label: const Text('Paylaş')),
      ]),
    );
  }
}

class _IzBoyayici extends CustomPainter {
  _IzBoyayici(this.parcalar, this.renk);
  final List<List<LatLng>> parcalar;
  final Color renk;

  @override
  void paint(Canvas canvas, Size size) {
    final tum = [for (final p in parcalar) ...p];
    if (tum.isEmpty) return;
    final k = cos(tum.first.latitude * pi / 180);
    Offset ham(LatLng p) => Offset(p.longitude * k, -p.latitude);
    var kutu = Rect.fromPoints(ham(tum.first), ham(tum.first));
    for (final p in tum) {
      final o = ham(p);
      kutu = Rect.fromLTRB(min(kutu.left, o.dx), min(kutu.top, o.dy), max(kutu.right, o.dx), max(kutu.bottom, o.dy));
    }
    final olcek = min(size.width / max(kutu.width, 1e-5), size.height / max(kutu.height, 1e-5));
    final kay = size.center(Offset.zero) - kutu.center * olcek;
    final kalem = Paint()
      ..color = renk
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final p in parcalar) {
      final yol = Path();
      for (var i = 0; i < p.length; i++) {
        final o = ham(p[i]) * olcek + kay;
        if (i == 0) {
          yol.moveTo(o.dx, o.dy);
        } else {
          yol.lineTo(o.dx, o.dy);
        }
      }
      canvas.drawPath(yol, kalem);
    }
  }

  @override
  bool shouldRepaint(_IzBoyayici eski) => eski.renk != renk || eski.parcalar != parcalar;
}
