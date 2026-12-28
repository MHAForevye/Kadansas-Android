import 'dart:async';

import 'package:flutter/material.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

import '../core/tema.dart';

const haritaStilKoku = 'https://tiles.openfreemap.org/styles';

/// Gece koyu harita kendiliğinden açılır.
String haritaStili() {
  final saat = DateTime.now().hour;
  final ad = saat >= 19 || saat < 7 ? 'dark' : 'liberty';
  return '$haritaStilKoku/$ad';
}

class Harita extends StatefulWidget {
  const Harita({
    super.key,
    required this.merkez,
    required this.olustu,
    required this.stilHazir,
    this.uzunBasma,
    this.konumGoster = false,
    this.takip = false,
    this.zoom = 14,
  });

  final LatLng merkez;
  final void Function(MapLibreMapController) olustu;
  final VoidCallback stilHazir;
  final void Function(LatLng)? uzunBasma;
  final bool konumGoster, takip;
  final double zoom;

  @override
  State<Harita> createState() => _HaritaState();
}

class _HaritaState extends State<Harita> with WidgetsBindingObserver {
  String _stil = haritaStili();
  MapLibreMapController? _c;
  CameraPosition? _kamera; // tema değişince aynı yerden devam
  Timer? _saat;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _saat = Timer.periodic(const Duration(seconds: 30), (_) => _temaBak());
  }

  @override
  void dispose() {
    _saat?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _temaBak();
  }

  /// Saat 07:00 / 19:00'u geçtiyse haritayı yeni temayla yeniden kurar.
  void _temaBak() {
    final yeni = haritaStili();
    if (!mounted || yeni == _stil) return;
    setState(() {
      _kamera = _c?.cameraPosition ?? _kamera;
      _c = null;
      _stil = yeni;
    });
  }

  @override
  Widget build(BuildContext context) => Stack(children: [
        MapLibreMap(
          key: ValueKey(_stil),
          styleString: _stil,
          initialCameraPosition: _kamera ??
              CameraPosition(target: widget.merkez, zoom: widget.zoom),
          onMapCreated: (c) {
            _c = c;
            widget.olustu(c);
          },
          onStyleLoadedCallback: widget.stilHazir,
          onMapLongClick: widget.uzunBasma == null
              ? null
              : (_, p) => widget.uzunBasma!(p),
          myLocationEnabled: widget.konumGoster,
          myLocationTrackingMode: widget.takip
              ? MyLocationTrackingMode.trackingGps
              : MyLocationTrackingMode.none,
          myLocationRenderMode: widget.konumGoster
              ? MyLocationRenderMode.compass
              : MyLocationRenderMode.normal,
          trackCameraPosition: true,
        ),
        const Positioned(
          left: 96,
          bottom: 6,
          child: IgnorePointer(
            child: ColoredBox(
              color: Color(0xCCFFFFFF),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 4),
                child: Text('© OpenStreetMap katkıcıları',
                    style: TextStyle(fontSize: 10, color: asfalt)),
              ),
            ),
          ),
        ),
      ]);
}

Future<void> rotaCiz(MapLibreMapController c, List<LatLng> cizgi,
    {String renk = yesilHex, double kalinlik = 6}) async {
  await c.addLine(LineOptions(
      geometry: cizgi,
      lineColor: renk,
      lineWidth: kalinlik,
      lineJoin: 'round'));
}

Future<void> daireCiz(MapLibreMapController c, LatLng p, String renk,
    {double yaricap = 8, Map<String, dynamic>? veri}) async {
  await c.addCircle(
      CircleOptions(
          geometry: p,
          circleRadius: yaricap,
          circleColor: renk,
          circleStrokeWidth: 2,
          circleStrokeColor: '#FFFFFF'),
      veri);
}
