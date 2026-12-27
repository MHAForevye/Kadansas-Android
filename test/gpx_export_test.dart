import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:kadansas/routing/paylas.dart';

void main() {
  test('GPX writer emits valid track points and escapes route names', () {
    final gpx = gpxYaz('Park & Sahil', [
      [LatLng(37.0, 37.1), LatLng(37.2, 37.3)],
    ]);
    expect(gpx, contains('<name>Park &amp; Sahil</name>'));
    expect(gpx, contains('<trkpt lat="37.000000" lon="37.100000"/>'));
    expect(gpx, contains('<trkpt lat="37.200000" lon="37.300000"/>'));
    expect(gpx, contains('</trkseg>'));
    expect(gpx, contains('</trk>'));
  });
}
