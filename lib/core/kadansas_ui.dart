import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';

import 'tema.dart';

/// Kadansas ikon takımı: ekrandaki 24 özel, renkli ve kalın konturlu ikon.
class KadansasIcon extends StatelessWidget {
  const KadansasIcon(this.name, {super.key, this.size = 28});

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) => Image.asset(
        'assets/icons/$name.png',
        width: size,
        height: size,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
        errorBuilder: (_, __, ___) => Icon(Icons.circle_outlined, size: size),
      );
}

/// Koyu konturlu, hafif yükseltilmiş uygulama paneli.
class KadansasPanel extends StatelessWidget {
  const KadansasPanel({super.key, required this.child, this.padding = const EdgeInsets.all(14), this.color = beyaz});

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: asfalt, width: 1.6),
          boxShadow: [
            BoxShadow(
              color: asfalt.withOpacity(.10),
              offset: const Offset(0, 4),
              blurRadius: 0,
            ),
          ],
        ),
        child: child,
      );
}

class KadansasMetric extends StatelessWidget {
  const KadansasMetric({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.unit = '',
  });

  final String icon;
  final String label;
  final String value;
  final String unit;

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          KadansasIcon(icon, size: 26),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: asfalt,
              fontSize: 19,
              height: 1.05,
              fontWeight: FontWeight.w800,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          if (unit.isNotEmpty)
            Text(unit, style: const TextStyle(fontSize: 10, color: gri)),
          const SizedBox(height: 1),
          Text(label, style: const TextStyle(fontSize: 10, color: gri, fontWeight: FontWeight.w600)),
        ],
      );
}

class KadansasEyebrow extends StatelessWidget {
  const KadansasEyebrow(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Text(
        text.toUpperCase(),
        style: const TextStyle(
          color: maviKoyu,
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.2,
        ),
      );
}
