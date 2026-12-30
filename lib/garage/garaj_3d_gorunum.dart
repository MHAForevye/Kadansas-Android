import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../core/tema.dart';
import 'garaj_3d_sahne.dart';
import 'garaj_3d_uretim.dart';
import 'garaj_model.dart';

Model3d _coz(Uint8List bayt) => Model3d.glb(bayt);

Future<Model3d>? _bellek;

/// Model bir kez okunur; başarısız olursa sonraki açılışta yeniden denenir.
Future<Model3d> _modeliYukle() => _bellek ??= () async {
      try {
        final veri = await rootBundle.load(garaj3dModelYolu);
        return await compute<Uint8List, Model3d>(
          _coz,
          veri.buffer.asUint8List(veri.offsetInBytes, veri.lengthInBytes),
        );
      } catch (_) {
        _bellek = null;
        rethrow;
      }
    }();

/// Garajdaki bisikletin 3B modelini yandan, saydam zeminli PNG olarak çizer
/// (192×128 piksel); haritada "Kendi noktam" işareti olur.
Future<Uint8List> bisikletIkonu(GarajBisikleti b) async {
  Model3d? glb;
  if (garaj3dGlbUygun(b)) {
    try {
      glb = await _modeliYukle();
    } catch (_) {
      // GLB açılamazsa kodla üretilen model kullanılır.
    }
  }
  const boyut = Size(192, 128);
  final kayit = ui.PictureRecorder();
  _Ressam(Sahne3d(glb ?? garaj3dUret(b), b), 0, 0, 1, Offset.zero)
      .paint(Canvas(kayit), boyut);
  final cizim = kayit.endRecording();
  final resim = await cizim.toImage(boyut.width.toInt(), boyut.height.toInt());
  final veri = await resim.toByteData(format: ui.ImageByteFormat.png);
  resim.dispose();
  cizim.dispose();
  return veri!.buffer.asUint8List();
}

/// Döndürülebilir, yakınlaştırılabilir 3B bisiklet önizlemesi.
/// [sabit] true ise liste küçük resmi olarak hareketsiz çizilir.
class Garaj3dGorunum extends StatefulWidget {
  const Garaj3dGorunum(
      {super.key,
      required this.bisiklet,
      this.sabit = false,
      this.yaziRengi = gri});

  final bool sabit;

  /// İpucu ve sıfırlama simgesinin rengi (koyu zeminde açık ton).
  final Color yaziRengi;

  final GarajBisikleti bisiklet;

  @override
  State<Garaj3dGorunum> createState() => _Garaj3dGorunumState();
}

class _Garaj3dGorunumState extends State<Garaj3dGorunum> {
  static const double _ilkDonme = 0.42;
  static const double _ilkEgim = 0.14;

  Model3d? _model;
  Sahne3d? _sahne;
  String _imza = '';
  bool _hata = false;
  double _donme = _ilkDonme;
  double _egim = _ilkEgim;
  double _yakinlik = 1;
  double _yakinlikBaslangic = 1;
  Offset _kaydir = Offset.zero;

  @override
  void initState() {
    super.initState();
    _sahneKur();
  }

  Future<void> _yukle() async {
    try {
      final model = await _modeliYukle();
      if (!mounted) return;
      setState(() {
        _model = model;
        _sahneKur();
      });
    } catch (e) {
      debugPrint('Kadansas 3B model açılamadı: $e');
      // GLB açılamazsa kodla üretilen 3B modele düşülür.
      if (mounted) {
        setState(() {
          _hata = true;
          _sahneKur();
        });
      }
    }
  }

  void _sahneKur() {
    final b = widget.bisiklet;
    _imza = garaj3dImzasi(b);
    if (garaj3dGlbUygun(b) && !_hata) {
      final model = _model;
      if (model == null) {
        _sahne = null;
        _yukle();
      } else {
        _sahne = Sahne3d(model, b);
      }
    } else {
      _sahne = Sahne3d(garaj3dUret(b), b);
    }
  }

  @override
  void didUpdateWidget(Garaj3dGorunum eski) {
    super.didUpdateWidget(eski);
    if (garaj3dImzasi(widget.bisiklet) != _imza) _sahneKur();
  }

  void _sifirla() => setState(() {
        _donme = _ilkDonme;
        _egim = _ilkEgim;
        _yakinlik = 1;
        _kaydir = Offset.zero;
      });

  @override
  Widget build(BuildContext context) {
    final sahne = _sahne;
    if (sahne == null) return const Center(child: CircularProgressIndicator());
    if (widget.sabit) {
      return RepaintBoundary(
        child: CustomPaint(
          painter: _Ressam(sahne, _ilkDonme, _ilkEgim, 1, Offset.zero),
          size: Size.infinite,
        ),
      );
    }
    return Stack(
      children: [
        Positioned.fill(
          child: Semantics(
            label: '3B bisiklet önizlemesi. Döndürmek için sürükle.',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onScaleStart: (_) => _yakinlikBaslangic = _yakinlik,
              onScaleUpdate: (d) => setState(() {
                if (d.pointerCount > 1) {
                  _yakinlik = (_yakinlikBaslangic * d.scale).clamp(0.8, 3.0).toDouble();
                  final sinir = 260 * _yakinlik;
                  final yeni = _kaydir + d.focalPointDelta;
                  _kaydir = Offset(
                    math.max(-sinir, math.min(sinir, yeni.dx)),
                    math.max(-sinir, math.min(sinir, yeni.dy)),
                  );
                } else {
                  _donme += d.focalPointDelta.dx * 0.012;
                  _egim = (_egim + d.focalPointDelta.dy * 0.006).clamp(-0.25, 0.7).toDouble();
                }
              }),
              onDoubleTap: _sifirla,
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _Ressam(sahne, _donme, _egim, _yakinlik, _kaydir),
                  size: Size.infinite,
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: 10,
          right: 52,
          bottom: 8,
          child: IgnorePointer(
            child: Text(
              'Sürükle: döndür · İki parmak: yakınlaştır',
              style: TextStyle(color: widget.yaziRengi, fontSize: 10, fontWeight: FontWeight.w600),
            ),
          ),
        ),
        Positioned(
          right: 2,
          bottom: 0,
          child: IconButton(
            tooltip: 'Görünümü sıfırla',
            onPressed: _sifirla,
            icon: Icon(Icons.restart_alt, size: 20, color: widget.yaziRengi),
          ),
        ),
      ],
    );
  }
}

class _Ressam extends CustomPainter {
  const _Ressam(this.sahne, this.donme, this.egim, this.yakinlik, this.kaydir);

  final Sahne3d sahne;
  final double donme, egim, yakinlik;
  final Offset kaydir;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.clipRect(Offset.zero & size);
    final olcek = math.min(size.width / 2.02, size.height / 1.36) * yakinlik;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(size.width / 2, size.height / 2 + olcek * 0.6) + kaydir,
        width: olcek * 1.85,
        height: olcek * 0.09,
      ),
      Paint()..color = const Color(0x18000000),
    );
    final kare = sahne.ciz(
      donme: donme,
      egim: egim,
      genislik: size.width,
      yukseklik: size.height,
      yakinlik: yakinlik,
      kaydirX: kaydir.dx,
      kaydirY: kaydir.dy,
    );
    if (kare.konumlar.isEmpty) return;
    final koseler = ui.Vertices.raw(
      ui.VertexMode.triangles,
      kare.konumlar,
      colors: kare.renkler,
    );
    // dst: yalnızca köşe renkleri kullanılır.
    canvas.drawVertices(koseler, BlendMode.dst, Paint());
    koseler.dispose();
  }

  // Sahnenin tamponları her karede yeniden yazıldığı için basit karşılaştırma yeter.
  @override
  bool shouldRepaint(_Ressam eski) =>
      eski.sahne != sahne ||
      eski.donme != donme ||
      eski.egim != egim ||
      eski.yakinlik != yakinlik ||
      eski.kaydir != kaydir;
}
