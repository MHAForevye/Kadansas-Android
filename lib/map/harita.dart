import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:maplibre_gl/maplibre_gl.dart';

import '../core/tema.dart';
import '../garage/garaj_3d_gorunum.dart' show bisikletIkonu;
import '../garage/garaj_model.dart';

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
    this.jestOncelikli = false,
  });

  final LatLng merkez;
  final void Function(MapLibreMapController) olustu;
  final VoidCallback stilHazir;
  final void Function(LatLng)? uzunBasma;
  final bool konumGoster, takip;
  final double zoom;

  /// Kayan bir sayfanın içindeyken sürüklemeler haritaya gitsin.
  final bool jestOncelikli;

  @override
  State<Harita> createState() => _HaritaState();
}

class _HaritaState extends State<Harita> with WidgetsBindingObserver {
  String _stil = haritaStili();
  MapLibreMapController? _c;
  CameraPosition? _kamera; // tema değişince aynı yerden devam
  Timer? _saat, _sinir;
  bool _yuklendi = false, _gecikti = false;
  int _deneme = 0;

  /// Stil bu sürede gelmezse uyarı ve "Tekrar dene" gösterilir.
  void _sayaciBaslat() {
    _sinir?.cancel();
    _yuklendi = false;
    _gecikti = false;
    _sinir = Timer(const Duration(seconds: 15), () {
      if (mounted && !_yuklendi) setState(() => _gecikti = true);
    });
  }

  void _stilYuklendi() {
    _sinir?.cancel();
    _yuklendi = true;
    if (!mounted) return;
    if (_gecikti) setState(() => _gecikti = false);
    widget.stilHazir();
  }

  void _tekrarDene() {
    setState(() {
      _kamera = _c?.cameraPosition ?? _kamera;
      _c = null;
      _deneme++;
      _sayaciBaslat();
    });
  }

  @override
  void initState() {
    super.initState();
    _sayaciBaslat();
    WidgetsBinding.instance.addObserver(this);
    _saat = Timer.periodic(const Duration(seconds: 30), (_) => _temaBak());
  }

  @override
  void dispose() {
    _saat?.cancel();
    _sinir?.cancel();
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
      _sayaciBaslat();
    });
  }

  @override
  Widget build(BuildContext context) => Stack(children: [
        MapLibreMap(
          key: ValueKey('$_stil#$_deneme'),
          gestureRecognizers: widget.jestOncelikli
              ? {Factory<OneSequenceGestureRecognizer>(EagerGestureRecognizer.new)}
              : null,
          styleString: _stil,
          initialCameraPosition: _kamera ??
              CameraPosition(target: widget.merkez, zoom: widget.zoom),
          onMapCreated: (c) {
            _c = c;
            widget.olustu(c);
          },
          onStyleLoadedCallback: _stilYuklendi,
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
        if (_gecikti)
          Center(
            child: Card(
              margin: const EdgeInsets.all(20),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Text(
                      'Harita yüklenemedi. İnternet bağlantını kontrol et.',
                      textAlign: TextAlign.center),
                  const SizedBox(height: 8),
                  TextButton(
                      onPressed: _tekrarDene, child: const Text('Tekrar dene')),
                ]),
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

/// Resimli harita işaretleri (assets/icons/<ad>.png): ekrandaki yüksekliği (dp),
/// resmin kenarı (piksel) ve üst üste gelince çizim sırası.
const _isaretler = {
  'mola': (boy: 34.0, kenar: 128, sira: 1),
  'gecit': (boy: 40.0, kenar: 160, sira: 1),
  'gecit_teyitli': (boy: 40.0, kenar: 160, sira: 2),
  'gecit_aday': (boy: 40.0, kenar: 160, sira: 2),
  'gecit_askida': (boy: 40.0, kenar: 160, sira: 2),
  'durak': (boy: 40.0, kenar: 128, sira: 3),
  'su_musluk': (boy: 34.0, kenar: 192, sira: 1),
  'tamir_yapistirici': (boy: 34.0, kenar: 192, sira: 1),
  // Asset değil: garajdaki ana bisikletten üretilir.
  'kullanici': (boy: 32.0, kenar: 128, sira: 1),
};

/// Bisiklet resmi yüklenebilen haritalar.
final _bisikletli = Expando<bool>();

/// Kayıtlı noktanın resimli işareti; null ise daire çizilir.
String? noktaIsareti(MapLibreMapController c, String tur) => switch (tur) {
      'mola' => 'mola',
      'su' => 'su_musluk',
      'tamir' => 'tamir_yapistirici',
      'kullanici' when _bisikletli[c] == true => 'kullanici',
      _ => null, // garaj boşsa "Kendi noktam" daire kalır
    };

/// Stil yüklendikten sonra, ilk işaretten önce bir kez çağrılır.
Future<void> isaretleriHazirla(MapLibreMapController c) async {
  for (final ad in _isaretler.keys) {
    if (ad == 'kullanici') continue;
    final data = await rootBundle.load('assets/icons/$ad.png');
    await c.addImage('kadansas-$ad',
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
  }
  _bisikletli[c] = false;
  final bisiklet = GarajVeri.anaBisiklet;
  if (bisiklet != null) {
    try {
      await c.addImage('kadansas-kullanici', await bisikletIkonu(bisiklet));
      _bisikletli[c] = true;
    } catch (_) {
      // Resim üretilemezse daire çizilir.
    }
  }
  // Yakın işaretler birbirini gizlemesin.
  await c.setSymbolIconAllowOverlap(true);
  await c.setSymbolIconIgnorePlacement(true);
}

/// İşaret, iğne gibi noktanın üstüne oturur; noktadaki konum simgesi görünür.
Future<Symbol> isaretKoy(MapLibreMapController c, LatLng p, String ad,
    {Map<String, dynamic>? veri}) {
  final i = _isaretler[ad]!;
  final yogunluk =
      WidgetsBinding.instance.platformDispatcher.views.first.devicePixelRatio;
  return c.addSymbol(
      SymbolOptions(
          geometry: p,
          iconImage: 'kadansas-$ad',
          iconSize: i.boy * yogunluk / i.kenar,
          iconAnchor: 'bottom',
          zIndex: i.sira),
      veri);
}
