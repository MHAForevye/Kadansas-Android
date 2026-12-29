import 'dart:io';

import 'package:flutter/material.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/depo.dart';
import '../core/tema.dart';
import 'paylasim_karti.dart';
import '../map/harita.dart';
import '../privacy/gizlilik.dart';
import '../routing/paylas.dart';
import '../routing/model.dart';
import 'analiz.dart';
import 'analiz_paneli.dart';
import 'rapor.dart';

class SurusDetay extends StatefulWidget {
  const SurusDetay({super.key, required this.id});
  final String id;

  @override
  State<SurusDetay> createState() => _SurusDetayState();
}

class _SurusDetayState extends State<SurusDetay> {
  Map<String, dynamic>? _kayit;
  List<Ornek> _ornekler = const [];
  SurusAnalizi _analiz = SurusAnalizi.hesapla(const []);
  MapLibreMapController? _harita;
  bool _stilHazir = false, _yukleniyor = true, _paylasiyor = false, _cizildi = false;
  List<LatLng> get _iz => (_kayit?['iz'] as List? ?? [])
      .map((p) => llOku(p))
      .toList(growable: false);

  @override
  void initState() {
    super.initState();
    _yukle();
  }

  Future<void> _yukle() async {
    final veri = await depo.surusOku(widget.id);
    if (!mounted) return;
    var ornekler = const <Ornek>[];
    try {
      ornekler = Ornek.liste(veri?['ornekler']);
    } catch (_) {} // bozuk analiz verisi sürüşü gizlemesin
    setState(() {
      _ornekler = ornekler;
      _analiz = SurusAnalizi.hesapla(ornekler);
      _kayit = veri;
      _yukleniyor = false;
    });
    _kameraAyarla();
  }

  void _haritaHazir(MapLibreMapController c) {
    _harita = c;
    _stilHazir = false;
    _kameraAyarla();
  }

  void _stilYuklendi() {
    _stilHazir = true;
    _cizildi = false;
    _kamerayiCiz();
  }

  void _kameraAyarla() {
    if (_stilHazir) _kamerayiCiz();
  }

  void _kamerayiCiz() {
    final c = _harita;
    final iz = _iz;
    if (c == null || !_stilHazir || _cizildi || iz.isEmpty) return;
    _cizildi = true;
    rotaCiz(c, iz, renk: yesilHex, kalinlik: 6).then((_) {
      if (iz.length < 2) return;
      var g = iz.first.latitude, k = g;
      var b = iz.first.longitude, d = b;
      for (final p in iz) {
        if (p.latitude < g) g = p.latitude;
        if (p.latitude > k) k = p.latitude;
        if (p.longitude < b) b = p.longitude;
        if (p.longitude > d) d = p.longitude;
      }
      // Aynı noktada biten çok kısa sürüşlerde sıfır alanlı bounds üretme.
      if ((k - g).abs() < 0.0005) { g -= 0.0005; k += 0.0005; }
      if ((d - b).abs() < 0.0005) { b -= 0.0005; d += 0.0005; }
      c.animateCamera(CameraUpdate.newLatLngBounds(
        LatLngBounds(southwest: LatLng(g, b), northeast: LatLng(k, d)),
        left: 36, top: 60, right: 36, bottom: 36,
      ));
    }).catchError((_) {});
  }

  Future<void> _gpxPaylas() async {
    if (_paylasiyor) return;
    final iz = _iz;
    if (iz.length < 2) {
      bildir(context, 'GPX oluşturmak için en az iki GPS noktası gerekli.');
      return;
    }
    setState(() => _paylasiyor = true);
    try {
      // GPX başka uygulamalarla paylaşılabileceği için ev bölgesi izden çıkarılır.
      final parcalar = kirp(iz);
      if (parcalar.isEmpty) {
        throw const Hata('Ev bölgesi gizlenince paylaşılacak iz kalmadı.');
      }
      final ad = (_kayit?['rota_adi'] ?? 'Kadansas sürüşü').toString();
      final klasor = await getTemporaryDirectory();
      final dosyaAdi = ad
          .replaceAll(RegExp(r'[^A-Za-z0-9_-]+'), '_')
          .replaceAll(RegExp(r'^_+|_+$'), '');
      final dosya = File('${klasor.path}/${dosyaAdi.isEmpty ? 'surus' : dosyaAdi}.gpx');
      await dosya.writeAsString(gpxYaz(ad, parcalar), flush: true);
      await SharePlus.instance.share(ShareParams(
        subject: '$ad · GPX',
        text: '$ad — Kadansas sürüş izi. Ev bölgesi gizlenmiştir.',
        files: [XFile(dosya.path, mimeType: 'application/gpx+xml')],
      ));
    } catch (e) {
      if (mounted) bildir(context, hataYazisi(e));
    } finally {
      if (mounted) setState(() => _paylasiyor = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = _kayit;
    final iz = _iz;
    if (_yukleniyor) {
      return Scaffold(appBar: AppBar(title: const Text('Sürüş ayrıntısı')),
          body: const Center(child: CircularProgressIndicator()));
    }
    if (k == null) {
      return Scaffold(appBar: AppBar(title: const Text('Sürüş ayrıntısı')),
          body: const Center(child: Text('Sürüş kaydı bulunamadı.')));
    }
    final bas = DateTime.tryParse('${k['baslangic']}')?.toLocal();
    final mesafeM = (k['mesafe'] as num? ?? 0).toDouble();
    final sureS = (k['sure_s'] as num? ?? 0).toDouble();
    return Scaffold(
      appBar: AppBar(title: const Text('Sürüş ayrıntısı')),
      body: ListView(padding: const EdgeInsets.all(14), children: [
        Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${k['rota_adi'] ?? 'Serbest sürüş'}', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text('${bas?.toString().substring(0, 16) ?? 'Tarih bilinmiyor'}'),
            const SizedBox(height: 6),
            Text('${mesafeYazisi(mesafeM)} · ${sureYazisi(sureS)}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => RaporEkrani(id: widget.id))),
              icon: const Icon(Icons.speed),
              label: const Text('Sürüş raporu ve karşılaştırma'),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: _paylasiyor ? null : _gpxPaylas,
              icon: const Icon(Icons.file_download_outlined),
              label: Text(_paylasiyor ? 'GPX hazırlanıyor…' : 'GPX olarak dışa aktar'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: iz.length < 2 ? null : () => gorselPaylasimAc(context,
                  ad: '${k['rota_adi'] ?? 'Serbest sürüş'}', iz: iz, mesafeM: mesafeM, sureS: sureS),
              icon: const Icon(Icons.image_outlined),
              label: const Text('Görsel olarak paylaş'),
            ),
            const SizedBox(height: 4),
            const Text('Paylaşılan GPX dosyasından ayarlı ev bölgen çıkarılır.', style: TextStyle(fontSize: 12, color: gri)),
          ],
        ))),
        const SizedBox(height: 8),
        SizedBox(
          height: 420,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: iz.length < 2
                ? const Center(child: Text('Bu sürüşte haritada gösterilecek iz yok.'))
                : Harita(
                    merkez: iz[iz.length ~/ 2],
                    zoom: 13,
                    olustu: _haritaHazir,
                    stilHazir: _stilYuklendi,
                    jestOncelikli: true,
                  ),
          ),
        ),
        const SizedBox(height: 8),
        AnalizPaneli(
          analiz: _analiz,
          ornekler: _ornekler,
          molaSn: (k['mola_s'] as num? ?? 0).toDouble(),
        ),
      ]),
    );
  }
}
