import 'package:flutter/material.dart';

import '../core/depo.dart';

const _sorular = [
  (
    'gecis',
    'Karşıya geçerken',
    [('gecit', 'İnip yaya geçidinden'), ('donus', 'Yoldan dönerim')]
  ),
  (
    'kopru',
    'Köprü ve üst geçit',
    [
      ('sorun_degil', 'Sorun değil'),
      ('olmasin', 'Mümkünse olmasın'),
      ('asla', 'Asla')
    ]
  ),
  (
    'yol',
    'Nasıl yol',
    [('kisa', 'En kısa'), ('sakin', 'Sakin'), ('duz', 'Az yokuş')]
  ),
];

String _deger(String anahtar) => switch (anahtar) {
      'gecis' => depo.gecis,
      'kopru' => depo.kopru,
      _ => depo.yolTercihi,
    };

class Anket extends StatelessWidget {
  const Anket({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: depo,
        builder: (context, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final s in _sorular) ...[
              Padding(
                padding: const EdgeInsets.only(top: 12, bottom: 4),
                child: Text(s.$2,
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w600)),
              ),
              Wrap(spacing: 8, runSpacing: 4, children: [
                for (final c in s.$3)
                  ChoiceChip(
                    label: Text(c.$2),
                    selected: _deger(s.$1) == c.$1,
                    onSelected: (_) => depo.yaz(s.$1, c.$1),
                  ),
              ]),
            ],
          ],
        ),
      );
}
