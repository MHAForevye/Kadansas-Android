import 'package:flutter/material.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

import '../core/depo.dart';
import '../core/tema.dart';
import '../map/harita.dart';
import '../ride/konum.dart';

/// Ev konumunu seçtirir. Konum yalnızca telefonda kalır.
class EvSec extends StatefulWidget {
  const EvSec({super.key});
  @override
  State<EvSec> createState() => _EvSecState();
}

class _EvSecState extends State<EvSec> {
  MapLibreMapController? _c;
  LatLng? _secilen;
  bool _konumVar = false, _stilHazir = false;

  Future<void> _buradayim() async {
    try {
      final p = konumdan(await simdikiKonum());
      if (!mounted) return;
      setState(() => _konumVar = true);
      _c?.animateCamera(CameraUpdate.newLatLngZoom(p, 16));
      await _isaretle(p);
    } catch (e) {
      if (mounted) bildir(context, hataYazisi(e));
    }
  }

  Future<void> _isaretle(LatLng p) async {
    setState(() => _secilen = p);
    final c = _c;
    if (c == null || !_stilHazir) return; // stil yüklenince çizilir
    try {
      await c.clearCircles();
      await daireCiz(c, p, kirmiziHex, yaricap: 10);
    } catch (_) {} // harita yenileniyorsa stilHazir yeniden çizer
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Ev bölgesi')),
        body: Column(children: [
          const Padding(
            padding: EdgeInsets.all(12),
            child: Text(
                'Evinin çevresindeki yaklaşık 300 metre paylaşımlardan gizlenir. '
                'Evini haritaya uzun basarak işaretle.'),
          ),
          Expanded(
            child: Harita(
              merkez: const LatLng(39.9334, 32.8597),
              zoom: 5,
              konumGoster: _konumVar,
              olustu: (c) {
                _c = c;
                _stilHazir = false;
              },
              stilHazir: () {
                _stilHazir = true;
                // Tema değişince harita yenilenir; işaret geri konur.
                final p = _secilen;
                if (p != null) _isaretle(p);
              },
              uzunBasma: _isaretle,
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              Expanded(
                  child: OutlinedButton(
                      onPressed: _buradayim,
                      child: const Text('Şu an evdeyim'))),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  onPressed: _secilen == null
                      ? null
                      : () async {
                          await depo.evAyarla(_secilen!);
                          if (context.mounted) Navigator.pop(context, true);
                        },
                  child: const Text('Kaydet'),
                ),
              ),
            ]),
          ),
        ]),
      );
}
