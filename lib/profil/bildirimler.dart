import 'package:flutter/material.dart';

import '../core/depo.dart';
import '../core/yerel.dart';

class Bildirimler extends StatefulWidget {
  const Bildirimler({super.key});
  @override
  State<Bildirimler> createState() => _BildirimlerState();
}

class _BildirimlerState extends State<Bildirimler> {
  late final hedef = TextEditingController(text: depo.oku('hedef_km') ?? '');

  @override
  void dispose() {
    hedef.dispose();
    super.dispose();
  }

  Future<void> _yaz(String k, String? v) async {
    await depo.yaz(k, v);
    await yerel('kur');
    if (mounted) setState(() {});
  }

  Widget _anahtar(String ad, String k, bool varsayilan) {
    final acik = (depo.oku(k) ?? (varsayilan ? '1' : '0')) == '1';
    return SwitchListTile(title: Text(ad), value: acik, onChanged: (v) => _yaz(k, v ? '1' : '0'));
  }

  @override
  Widget build(BuildContext context) {
    final gunler = (depo.oku('hat_gun') ?? '2,6').split(',').where((e) => e.isNotEmpty).toSet();
    final saat = depo.oku('hat_saat') ?? '18:00';
    return Scaffold(
      appBar: AppBar(title: const Text('Bildirimler ve hedef')),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        TextField(
          controller: hedef,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Haftalık hedef (km)'),
        ),
        FilledButton(
          onPressed: () {
            final km = double.tryParse(hedef.text.replaceAll(',', '.'));
            _yaz('hedef_km', km != null && km > 0 ? '$km' : null);
            FocusScope.of(context).unfocus();
          },
          child: const Text('Hedefi kaydet'),
        ),
        _anahtar('Sürüş kaydedildi bildirimi', 'bild_surus', true),
        _anahtar('Hedef bildirimleri', 'bild_hedef', true),
        _anahtar('Sürüş hatırlatıcısı', 'hat', false),
        Wrap(spacing: 6, children: [
          for (var i = 1; i <= 7; i++)
            FilterChip(
              label: Text(['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'][i - 1]),
              selected: gunler.contains('$i'),
              onSelected: (v) {
                v ? gunler.add('$i') : gunler.remove('$i');
                _yaz('hat_gun', gunler.join(','));
              },
            ),
        ]),
        ListTile(
          title: const Text('Hatırlatma saati'),
          trailing: Text(saat),
          onTap: () async {
            final p = saat.split(':').map(int.parse).toList();
            final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: p[0], minute: p[1]));
            if (t != null) await _yaz('hat_saat', '${t.hour}:${t.minute.toString().padLeft(2, '0')}');
          },
        ),
        const Text('Sürüş sırasındaki kalıcı bildirim, ekran kapalıyken GPS kaydının sürmesi için gereklidir.'),
      ]),
    );
  }
}
