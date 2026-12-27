import 'package:flutter/material.dart';

import '../core/depo.dart';
import '../core/tema.dart';
import '../main.dart';
import '../ride/konum.dart';
import 'anket.dart';
import 'ev_sec.dart';
import 'profil.dart';

/// İlk açılış: tanıtım → konum izni → ev bölgesi → anket.
class Tanitim extends StatefulWidget {
  const Tanitim({super.key});
  @override
  State<Tanitim> createState() => _TanitimState();
}

class _TanitimState extends State<Tanitim> {
  int adim = 0;
  bool riza = false;

  void _ileri() => setState(() => adim++);

  Future<void> _bitir() async {
    await depo.yaz('tanitim', '1');
    if (!mounted) return;
    Navigator.pushReplacement(
        context, MaterialPageRoute(builder: (_) => const Ana()));
  }

  Widget _sayfa(String baslik, String yazi, List<Widget> alt) =>
      SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Image.asset('assets/ikon.png', width: 140),
          const SizedBox(height: 24),
          Text(baslik,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 26, fontWeight: FontWeight.w700, color: asfalt)),
          const SizedBox(height: 12),
          Text(yazi, textAlign: TextAlign.center),
          const SizedBox(height: 24),
          ...alt,
        ]),
      );

  Widget _icerik() {
    switch (adim) {
      case 0:
        return _sayfa('Kadansas ile yola çık',
            'Rotanı seç, sesle yönlendir, anılarını albüme çevir.', [
          CheckboxListTile(
            value: riza,
            onChanged: (v) => setState(() => riza = v ?? false),
            title: const Text(
                'Gizlilik metnini okudum, konum verimin anlatıldığı gibi işlenmesini kabul ediyorum.'),
          ),
          TextButton(
              onPressed: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const MetinSayfasi())),
              child: const Text('Metni oku')),
          FilledButton(
              onPressed: riza ? _ileri : null, child: const Text('Devam')),
        ]);
      case 1:
        return _sayfa(
            'Konum izni',
            'Seni haritada göstermek, dönüşleri söylemek ve rotadan çıkınca yeni yol bulmak için gerekiyor.',
            [
              FilledButton(
                onPressed: () async {
                  try {
                    await konumIzni();
                  } catch (e) {
                    if (mounted) bildir(context, hataYazisi(e));
                  }
                  if (mounted) _ileri();
                },
                child: const Text('İzin ver'),
              ),
            ]);
      case 2:
        return _sayfa(
            'Evin gizli kalsın',
            'Ev bölgen paylaşımlardan ve grup konumundan gizlenir. Ev konumun telefonundan çıkmaz.',
            [
              FilledButton(
                onPressed: () async {
                  final tamam = await Navigator.push<bool>(context,
                      MaterialPageRoute(builder: (_) => const EvSec()));
                  if (tamam == true && mounted) _ileri();
                },
                child: const Text('Ev bölgemi ayarla'),
              ),
              TextButton(
                  onPressed: _ileri, child: const Text('Sonra ayarlayacağım')),
            ]);
      default:
        return SingleChildScrollView(
          child: Column(children: [
            const Text('Nasıl sürersin?',
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700)),
            const Anket(),
            const SizedBox(height: 24),
            FilledButton(
                onPressed: _bitir, child: const Text('Haritaya geç')),
          ]),
        );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Padding(
              padding: const EdgeInsets.all(24),
              child: Center(child: _icerik())),
        ),
      );
}
