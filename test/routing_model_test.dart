import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:kadansas/routing/model.dart';

void main() {
  test('Rota JSON dönüşümü çizgiyi, talimatı ve istasyonu korur', () {
    final rota = Rota(
      id: 'test-1', ad: 'Deneme', etiket: 'Sakin',
      cizgi: [LatLng(37.0, 37.0), LatLng(37.1, 37.1)],
      talimatlar: [Talimat(1, 'sağa dön', gecit: true)],
      uzunluk: 1234, sure: 456, tirmanis: 12,
      hedefler: [LatLng(37.1, 37.1)],
      istasyonlar: [Nokta('n1', 'su', 'Su', LatLng(37.05, 37.05))],
      uyarilar: ['test'],
    );
    final kopya = Rota.fromJson(rota.toJson());
    expect(kopya.id, rota.id);
    expect(kopya.cizgi.length, 2);
    expect(kopya.cizgi.last.latitude, closeTo(37.1, 1e-6));
    expect(kopya.talimatlar.single.gecit, isTrue);
    expect(kopya.istasyonlar.single.ad, 'Su');
    expect(kopya.uyarilar, ['test']);
  });
}
