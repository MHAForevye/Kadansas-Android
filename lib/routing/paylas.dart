import 'dart:io';

import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/depo.dart';
import '../core/tema.dart';
import '../privacy/gizlilik.dart';
import 'model.dart';

String _xml(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;');

String gpxYaz(String ad, List<List<LatLng>> parcalar) {
  final b = StringBuffer()
    ..writeln('<?xml version="1.0" encoding="UTF-8"?>')
    ..writeln(
        '<gpx version="1.1" creator="Kadansas" xmlns="http://www.topografix.com/GPX/1/1">')
    ..writeln('<trk><name>${_xml(ad)}</name>');
  for (final p in parcalar) {
    b.writeln('<trkseg>');
    for (final n in p) {
      b.writeln('<trkpt lat="${n.latitude.toStringAsFixed(6)}" '
          'lon="${n.longitude.toStringAsFixed(6)}"/>');
    }
    b.writeln('</trkseg>');
  }
  b.writeln('</trk></gpx>');
  return b.toString();
}

/// Rotayı GPX dosyası ve tarayıcıda açılan bağlantıyla paylaşır.
/// Ev bölgesi ve (istenirse) varış çevresi dosyaya hiç yazılmaz.
Future<void> rotaPaylas(Rota r, {required bool varisGizli}) async {
  final varisMerkezi = varisGizli ? await depo.gizliVaris(r.cizgi.last) : null;
  final parcalar = kirp(r.cizgi, varisMerkezi: varisMerkezi);
  if (parcalar.isEmpty) {
    throw const Hata('Gizlenen bölümler çıkınca paylaşılacak yol kalmadı.');
  }
  final klasor = await getTemporaryDirectory();
  final dosya = File('${klasor.path}/rota.gpx');
  await dosya.writeAsString(gpxYaz(r.ad, parcalar));

  // Bağlantıya yalnızca görünen parçalardan örnek noktalar konur.
  final tum = [for (final p in parcalar) ...p];
  final adim = (tum.length / 8).ceil();
  final ornek = <LatLng>[
    for (var i = 0; i < tum.length - 1; i += adim) tum[i],
    tum.last
  ];
  String n(LatLng p) =>
      '${p.longitude.toStringAsFixed(5)},${p.latitude.toStringAsFixed(5)}';
  final bag = 'https://brouter.de/brouter-web/#map=14/'
      '${tum.first.latitude.toStringAsFixed(4)}/'
      '${tum.first.longitude.toStringAsFixed(4)}/standard'
      '&lonlats=${ornek.map(n).join(';')}&profile=trekking';
  await SharePlus.instance.share(ShareParams(
    text: '${r.ad} (${mesafeYazisi(r.uzunluk)})\n$bag',
    files: [XFile(dosya.path)],
  ));
}
