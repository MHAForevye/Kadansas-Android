import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

// Kadansas paleti: sıcak kâğıt, bisiklet mavisi, açık kum ve mercan.
const asfalt = Color(0xFF171717),
    lavanta = Color(0xFFF1E6D3),
    kagit = Color(0xFFF8F4EC),
    beyaz = Color(0xFFFFFEFA),
    yesil = Color(0xFF4D83C5),
    amber = Color(0xFFF1CF9B),
    kirmizi = Color(0xFFE56F65),
    mavi = Color(0xFF4D83C5),
    maviKoyu = Color(0xFF36577E),
    gri = Color(0xFF687384);

// Harita katmanları rengi metin olarak ister.
const yesilHex = '#4D83C5',
    amberHex = '#F1CF9B',
    kirmiziHex = '#E56F65',
    maviHex = '#4D83C5',
    morHex = '#7897B7',
    griHex = '#87909A';

const uygulamaKimligi = 'Kadansas/1.0 (com.example.bisiklet_app)';

class Hata implements Exception {
  final String yazi;
  const Hata(this.yazi);
  @override
  String toString() => yazi;
}

/// İnternet uyarısı yalnızca gerçekten bağlantı hatasında gösterilir.
String hataYazisi(Object e) {
  if (e is Hata) return e.yazi;
  if (e is SocketException ||
      e is TlsException ||
      e is TimeoutException ||
      e is http.ClientException) {
    return 'Olmadı. İnternet bağlantını kontrol edip tekrar dene.';
  }
  return 'Olmadı, tekrar dene.';
}

void bildir(BuildContext context, String yazi) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(yazi)));
}

Future<bool> onayla(BuildContext context, String baslik, String yazi,
    {String evet = 'Evet', String hayir = 'Vazgeç'}) async {
  final cevap = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(baslik),
      content: Text(yazi),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(c, false), child: Text(hayir)),
        FilledButton(
            onPressed: () => Navigator.pop(c, true), child: Text(evet)),
      ],
    ),
  );
  return cevap ?? false;
}

String mesafeYazisi(double m) => m < 1000
    ? '${(m / 10).round() * 10} m'
    : '${(m / 1000).toStringAsFixed(1).replaceAll('.', ',')} km';

String sureYazisi(double saniye) {
  final dk = (saniye / 60).round();
  return dk < 60 ? '$dk dk' : '${dk ~/ 60} sa ${dk % 60} dk';
}

String yasYazisi(int saniye) {
  if (saniye < 45) return 'az önce';
  if (saniye < 3600) return '${(saniye / 60).round()} dk önce';
  return '${saniye ~/ 3600} sa önce';
}

/// Paylaşımda varış gizlensin mi? null = vazgeçti.
Future<bool?> varisSor(BuildContext context, {required bool evVar}) =>
    showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Varış noktası görünsün mü?'),
        content: Text(evVar
            ? 'Ev bölgen her durumda gizlenir.'
            : 'Ev bölgen ayarlı değil. Rota evinden başlıyorsa evin görünür.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c), child: const Text('Vazgeç')),
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Görünsün')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Gizle')),
        ],
      ),
    );
