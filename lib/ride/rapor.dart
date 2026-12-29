import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:maplibre_gl/maplibre_gl.dart';

import '../core/depo.dart';
import '../core/geo.dart';
import '../core/tema.dart';
import '../map/harita.dart';
import '../privacy/gizlilik.dart';
import '../routing/model.dart';
import 'analiz.dart';
import 'analiz_paneli.dart';

const _yavas = '#E56F65', _orta = '#D9932F', _hizli = '#3E9B5F';

/// Bir sürüşün mesafe ↔ süre ↔ konum eşlemesi.
class _Yol {
  _Yol(this.iz, this.o) {
    for (var i = 0; i < iz.length; i++) {
      _cum.add(i == 0 ? 0 : _cum.last + mesafe(iz[i - 1], iz[i]));
    }
  }
  final List<LatLng> iz;
  final List<Ornek> o;
  final List<double> _cum = [];
  double get uzunluk => o.last.mesafe;
  double get sure => o.last.t;

  static double _ara(List<Ornek> o, double x, double Function(Ornek) g,
      double Function(Ornek) c) {
    var i = o.indexWhere((e) => g(e) >= x);
    if (i < 0) return c(o.last);
    if (i == 0) return c(o.first);
    final a = o[i - 1], b = o[i];
    final f = g(b) == g(a) ? 0.0 : (x - g(a)) / (g(b) - g(a));
    return c(a) + (c(b) - c(a)) * f;
  }

  double zaman(double m) => _ara(o, m, (e) => e.mesafe, (e) => e.t);
  double metre(double t) => _ara(o, t, (e) => e.t, (e) => e.mesafe);

  int _sira(double m) {
    final h = m / max(1, uzunluk) * _cum.last;
    final i = _cum.indexWhere((e) => e >= h);
    return i < 0 ? iz.length - 1 : i;
  }

  LatLng nokta(double m) => iz[_sira(m)];
  List<LatLng> parca(double a, double b) =>
      iz.sublist(max(0, _sira(a) - 1), _sira(b) + 1);

  static _Yol? oku(Map<String, dynamic>? k) {
    try {
      final iz = [for (final p in k!['iz'] as List) llOku(p)];
      final o = Ornek.liste(k['ornekler']);
      if (iz.length < 2 || o.length < 2 || o.last.mesafe < 100) return null;
      return _Yol(iz, o);
    } catch (_) {
      return null;
    }
  }

  /// Başlangıç, bitiş ve ara noktalar yakınsa aynı yol sayılır.
  bool ayni(_Yol d) =>
      (uzunluk - d.uzunluk).abs() <= uzunluk * .15 &&
      [0.0, .25, .5, .75, 1.0].every((f) =>
          mesafe(nokta(uzunluk * f), d.nokta(d.uzunluk * f)) <= 300);
}

class RaporEkrani extends StatefulWidget {
  const RaporEkrani({super.key, required this.id});
  final String id;
  @override
  State<RaporEkrani> createState() => _RaporEkraniState();
}

class _RaporEkraniState extends State<RaporEkrani> {
  _Yol? _yol;
  final List<_Yol> _eski = [];
  SurusAnalizi? _a;
  bool _yukleniyor = true, _stil = false;
  MapLibreMapController? _c;
  double _adim = 500;
  final Map<int, String> _sokak = {};
  // Bir kez hesaplanır; her sokak adı geldiğinde yeniden değil.
  List<double?> _farklar = const [];
  List<String> _durakNotu = const [];

  @override
  void initState() {
    super.initState();
    _yukle();
  }

  Future<void> _yukle() async {
    final kayit = await depo.surusOku(widget.id);
    final yol = _Yol.oku(kayit);
    if (yol != null) {
      for (final h in depo.surusler) {
        if (_eski.length >= 10) break;
        final m = (h['mesafe'] as num? ?? 0).toDouble();
        if (h['id'] == widget.id ||
            '${h['baslangic']}'.compareTo('${kayit!['baslangic']}') >= 0 ||
            (m - yol.uzunluk).abs() > yol.uzunluk * .15) continue;
        final e = _Yol.oku(await depo.surusOku('${h['id']}'));
        if (e != null && yol.ayni(e)) _eski.add(e);
      }
      _adim = max(500, (yol.uzunluk / 2400).ceil() * 100).toDouble();
    }
    if (!mounted) return;
    if (yol != null) {
      _yol = yol;
      _a = SurusAnalizi.hesapla(yol.o);
      _farklar = List.generate(_adet, _fark);
      final eskiDuraklar = [
        for (final e in _eski)
          [
            for (final x in SurusAnalizi.hesapla(e.o).duruslar)
              e.nokta(x.mesafe)
          ]
      ];
      _durakNotu = [
        for (final d in _a!.duruslar) _durakYazisi(d, eskiDuraklar)
      ];
    }
    setState(() => _yukleniyor = false);
    _ciz();
    _sokaklar();
  }

  int get _adet => max(1, (_yol!.uzunluk / _adim).ceil());
  double _bas(int i) => i * _adim;
  double _bit(int i) => min(_yol!.uzunluk, (i + 1) * _adim);
  double _hiz(int i) =>
      (_bit(i) - _bas(i)) / max(1, _yol!.zaman(_bit(i)) - _yol!.zaman(_bas(i)));

  /// Bu dilimde her zamankinden fark (km/sa); eski sürüş yoksa null.
  double? _fark(int i) {
    if (_eski.isEmpty) return null;
    var t = 0.0;
    for (final e in _eski) {
      final k = e.uzunluk / _yol!.uzunluk;
      t += e.zaman(_bit(i) * k) - e.zaman(_bas(i) * k);
    }
    return (_hiz(i) - (_bit(i) - _bas(i)) / max(1, t / _eski.length)) * 3.6;
  }

  String _durakYazisi(Durus d, List<List<LatLng>> eski) {
    final yer = '${_km(d.mesafe)}. km';
    if (eski.isEmpty) return yer;
    final p = _yol!.nokta(d.mesafe);
    final n = eski.where((l) => l.any((x) => mesafe(x, p) < 80)).length;
    return '$yer · ${n * 2 < eski.length ? 'genelde burada durmuyorsun' : 'genelde de duruyorsun'}';
  }

  String _renk(double ms) {
    final ort = _yol!.uzunluk / max(1, _yol!.sure);
    return ms < ort * .8 ? _yavas : ms > ort * 1.15 ? _hizli : _orta;
  }

  Future<void> _ciz([int? secili]) async {
    final c = _c, y = _yol;
    if (c == null || y == null || !_stil) return;
    try {
      await c.clearLines();
      await c.clearCircles();
      for (var i = 0; i < _adet; i++) {
        await rotaCiz(c, y.parca(_bas(i), _bit(i)),
            renk: _renk(_hiz(i)), kalinlik: i == secili ? 13 : 6);
      }
      for (final d in _a!.duruslar) {
        await daireCiz(c, y.nokta(d.mesafe), '#171717', yaricap: 6);
      }
    } catch (_) {}
  }

  void _git(double m) {
    _ciz(min(_adet - 1, m ~/ _adim));
    _c?.animateCamera(CameraUpdate.newLatLngZoom(_yol!.nokta(m), 15.5));
  }

  /// Sokak adları internetten alınır; ev bölgesindeki noktalar gönderilmez.
  Future<void> _sokaklar() async {
    final y = _yol;
    if (y == null) return;
    for (var i = 0; i < _adet && mounted; i++) {
      final p = y.nokta((_bas(i) + _bit(i)) / 2);
      if (evde(p)) continue;
      try {
        final r = await http.get(
            Uri.https('photon.komoot.io', '/reverse',
                {'lat': '${p.latitude}', 'lon': '${p.longitude}'}),
            headers: {'User-Agent': uygulamaKimligi}).timeout(
            const Duration(seconds: 8));
        final f = jsonDecode(utf8.decode(r.bodyBytes))['features'] as List;
        final o = f.isEmpty ? null : f.first['properties'];
        final ad = o?['street'] ?? o?['name'];
        if (ad != null && mounted) setState(() => _sokak[i] = '$ad');
      } catch (_) {}
      await Future.delayed(const Duration(milliseconds: 300));
    }
  }

  String _km(double m) => (m / 1000).toStringAsFixed(1).replaceAll('.', ',');
  String _yer(double m) {
    final s = _sokak[min(_adet - 1, m ~/ _adim)];
    return s ?? '${_km(m)}. km';
  }

  String _farkYazisi(double f) => f.abs() < 2
      ? 'her zamanki gibi'
      : 'her zamankinden ${f.abs().round()} km/sa ${f > 0 ? 'hızlı' : 'yavaş'}';

  Widget _baslik(String s) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 14, 4, 4),
      child: Text(s,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)));

  Widget _satir(double m, String ust, String alt, String renk) => ListTile(
        dense: true,
        leading: Icon(Icons.circle,
            size: 14,
            color: Color(int.parse('FF${renk.substring(1)}', radix: 16))),
        title: Text(ust),
        subtitle: Text(alt),
        onTap: () => _git(m),
      );

  List<Widget> _icerik() {
    final y = _yol!;
    final ozet = <String>[];
    if (_eski.isEmpty) {
      ozet.add('Bu yolda önceki sürüş yok. Aynı yolu tekrar sürünce karşılaştırma görünür.');
    } else {
      final ort = _eski.fold(0.0, (t, e) => t + e.sure) / _eski.length;
      final f = ort - y.sure;
      ozet.add(f.abs() < 30
          ? 'Her zamanki sürede vardın.'
          : 'Her zamankinden ${sureKisa(f.abs())} ${f > 0 ? 'erken' : 'geç'} vardın.');
      final sira = List.generate(_adet, (i) => i)
        ..sort((a, b) => _farklar[a]!.compareTo(_farklar[b]!));
      for (final i in {sira.last, sira.first}) {
        if (_farklar[i]!.abs() >= 2) {
          ozet.add('${_yer(_bas(i))} (${_km(_bas(i))}–${_km(_bit(i))} km): ${_farkYazisi(_farklar[i]!)}');
        }
      }
      ozet.add('${_eski.length} önceki sürüşün ortalamasıyla karşılaştırıldı.');
    }
    return [
      Card(
          child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text(ozet.join('\n\n'),
                  style: const TextStyle(fontWeight: FontWeight.w700)))),
      _baslik('Duraklar'),
      if (_a!.duruslar.isEmpty) const Text('20 saniyeden uzun duruş yok.'),
      for (final (i, d) in _a!.duruslar.indexed)
        _satir(d.mesafe, '${_yer(d.mesafe)} · ${sureKisa(d.sure)}',
            _durakNotu[i], '#171717'),
      _baslik('Yol boyunca hız'),
      for (var i = 0; i < _adet; i++)
        _satir(
            _bas(i),
            '${_yer(_bas(i))} · ${(_hiz(i) * 3.6).round()} km/sa',
            '${_km(_bas(i))}–${_km(_bit(i))} km${_farklar[i] == null ? '' : ' · ${_farkYazisi(_farklar[i]!)}'}',
            _renk(_hiz(i))),
      _baslik('Dakika dakika'),
      for (var t = 0.0; t < y.sure; t += 60)
        () {
          final son = min(y.sure, t + 60);
          final a = y.metre(t), b = y.metre(son);
          final hiz = (b - a) / max(1, son - t);
          return _satir(a, '${t ~/ 60 + 1}. dakika · ${(hiz * 3.6).round()} km/sa',
              _yer((a + b) / 2), _renk(hiz));
        }(),
    ];
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Sürüş raporu')),
        body: _yukleniyor
            ? const Center(child: CircularProgressIndicator())
            : _yol == null
                ? const Center(child: Text('Bu sürüşte rapor için yeterli ölçüm yok.'))
                : Column(children: [
                    SizedBox(
                      height: 260,
                      child: Harita(
                        merkez: _yol!.nokta(_yol!.uzunluk / 2),
                        zoom: 13,
                        olustu: (c) {
                          _c = c;
                          _stil = false;
                        },
                        stilHazir: () {
                          _stil = true;
                          _ciz();
                        },
                        jestOncelikli: true,
                      ),
                    ),
                    const Text('Kırmızı: yavaş · Turuncu: normal · Yeşil: hızlı · Siyah: durak',
                        style: TextStyle(fontSize: 11, color: gri)),
                    Expanded(
                        child: ListView(
                            padding: const EdgeInsets.all(12),
                            children: _icerik())),
                  ]),
      );
}
