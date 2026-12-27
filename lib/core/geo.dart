import 'dart:math';

import 'package:maplibre_gl/maplibre_gl.dart';

const _dunya = 6371000.0;
double _rad(double d) => d * pi / 180;
double _der(double r) => r * 180 / pi;

/// İki nokta arası metre.
double mesafe(LatLng a, LatLng b) {
  final dLat = _rad(b.latitude - a.latitude);
  final dLon = _rad(b.longitude - a.longitude);
  final h = pow(sin(dLat / 2), 2) +
      cos(_rad(a.latitude)) * cos(_rad(b.latitude)) * pow(sin(dLon / 2), 2);
  return 2 * _dunya * asin(min(1.0, sqrt(h)));
}

/// a'dan b'ye pusula yönü (0 = kuzey).
double yon(LatLng a, LatLng b) {
  final dLon = _rad(b.longitude - a.longitude);
  final y = sin(dLon) * cos(_rad(b.latitude));
  final x = cos(_rad(a.latitude)) * sin(_rad(b.latitude)) -
      sin(_rad(a.latitude)) * cos(_rad(b.latitude)) * cos(dLon);
  return (_der(atan2(y, x)) + 360) % 360;
}

/// -180..180 arası fark; eksi = sola.
double aciFarki(double a, double b) => ((b - a + 540) % 360) - 180;

LatLng otele(LatLng p, double metre, double derece) {
  final d = metre / _dunya, t = _rad(derece);
  final f1 = _rad(p.latitude), l1 = _rad(p.longitude);
  final f2 = asin(sin(f1) * cos(d) + cos(f1) * sin(d) * cos(t));
  final l2 = l1 +
      atan2(sin(t) * sin(d) * cos(f1), cos(d) - sin(f1) * sin(f2));
  return LatLng(_der(f2), _der(l2));
}

class Izdusum {
  final int parca;
  final double uzaklik;
  final LatLng nokta;
  Izdusum(this.parca, this.uzaklik, this.nokta);
}

/// Çizgi üzerinde p'ye en yakın yer.
Izdusum enYakin(LatLng p, List<LatLng> cizgi, {int bas = 0, int? son}) {
  if (cizgi.length < 2) {
    return Izdusum(0, mesafe(p, cizgi.first), cizgi.first);
  }
  final kx = cos(_rad(p.latitude)) * 111320;
  const ky = 110540.0;
  final bitis = min(son ?? cizgi.length - 1, cizgi.length - 1);
  var ilk = max(0, bas);
  if (ilk >= bitis) ilk = max(0, bitis - 1);
  var en = double.infinity;
  var parca = ilk;
  var nokta = cizgi[ilk];
  for (var i = ilk; i < bitis; i++) {
    final a = cizgi[i], b = cizgi[i + 1];
    final ax = (a.longitude - p.longitude) * kx;
    final ay = (a.latitude - p.latitude) * ky;
    final dx = (b.longitude - a.longitude) * kx;
    final dy = (b.latitude - a.latitude) * ky;
    final boy = dx * dx + dy * dy;
    final t = boy == 0 ? 0.0 : (-(ax * dx + ay * dy) / boy).clamp(0.0, 1.0);
    final x = ax + t * dx, y = ay + t * dy;
    final d = sqrt(x * x + y * y);
    if (d < en) {
      en = d;
      parca = i;
      nokta = LatLng(a.latitude + t * (b.latitude - a.latitude),
          a.longitude + t * (b.longitude - a.longitude));
    }
  }
  return Izdusum(parca, en, nokta);
}

double cizgiUzunlugu(List<LatLng> c, [int bas = 0, int? son]) {
  var t = 0.0;
  final bitis = min(son ?? c.length - 1, c.length - 1);
  for (var i = max(0, bas); i < bitis; i++) {
    t += mesafe(c[i], c[i + 1]);
  }
  return t;
}

/// Uzun parçaları böler; kırpma sırasında bölgenin içinden atlanmasın.
List<LatLng> sikilastir(List<LatLng> c, [double adim = 20]) {
  if (c.length < 2) return List.of(c);
  final s = <LatLng>[c.first];
  for (var i = 1; i < c.length; i++) {
    final a = c[i - 1], b = c[i];
    final n = (mesafe(a, b) / adim).ceil();
    for (var k = 1; k < n; k++) {
      s.add(LatLng(a.latitude + (b.latitude - a.latitude) * k / n,
          a.longitude + (b.longitude - a.longitude) * k / n));
    }
    s.add(b);
  }
  return s;
}

LatLngBounds sinirlar(List<LatLng> c, {double pay = 0.003}) {
  var g = c.first.latitude, k = g, b = c.first.longitude, d = b;
  for (final p in c) {
    g = min(g, p.latitude);
    k = max(k, p.latitude);
    b = min(b, p.longitude);
    d = max(d, p.longitude);
  }
  return LatLngBounds(
      southwest: LatLng(g - pay, b - pay), northeast: LatLng(k + pay, d + pay));
}
