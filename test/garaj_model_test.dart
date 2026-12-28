import 'package:flutter_test/flutter_test.dart';
import 'package:kadansas/garage/garaj_model.dart';

void main() {
  test('garaj bisikleti tasarım türü ve parça seçimleri JSON içinde korunur', () {
    const bike = GarajBisikleti(
      id: 'bike-1',
      ad: 'Mavi Hayal',
      tip: 'road_race',
      kadroRengi: '#4D83C5',
      ikincilRenk: '#F1CF9B',
      jantRengi: '#E0A04B',
      yanakRengi: '#315B4B',
      gidonBandiRengi: '#E56F65',
      seleRengi: '#8F6BB3',
      gidon: 'drop',
      sele: 'race',
      teker: '700c',
      fren: 'disc_mech',
      jantTipi: 'tri_spoke',
      masaTipi: 'suspension',
      aktarma: 'mtb',
      pedal: 'clipless',
      aksesuarlar: ['front_light', 'bottle'],
      ana: true,
      kaynak: 'dream',
      fotografDemoKullanildi: true,
      olusturulma: '2026-12-28T10:00:00.000',
      guncellenme: '2026-12-28T10:05:00.000',
    );

    final restored = GarajBisikleti.fromJson(bike.toJson());

    expect(restored.id, 'bike-1');
    expect(restored.kaynak, 'dream');
    expect(restored.fotografDemoKullanildi, isTrue);
    expect(restored.aksesuarlar, ['front_light', 'bottle']);
    expect(restored.ana, isTrue);
    expect(restored.jantRengi, '#E0A04B');
    expect(restored.yanakRengi, '#315B4B');
    expect(restored.gidonBandiRengi, '#E56F65');
    expect(restored.seleRengi, '#8F6BB3');
    expect(restored.jantTipi, 'tri_spoke');
    expect(restored.masaTipi, 'suspension');
    expect(restored.aktarma, 'mtb');
    expect(restored.pedal, 'clipless');
  });

  test('eski kayıtlar varsayılan alanlarla açılır ve hatalı renk düzeltilir', () {
    final bike = GarajBisikleti.fromJson({
      'id': 'old-bike',
      'ad': 'Eski kayıt',
      'tip': 'city_hybrid',
      'kadroRengi': 'hatalı',
    });

    expect(bike.kaynak, 'owned');
    expect(bike.fotografDemoKullanildi, isFalse);
    expect(bike.kadroRengi, '#4D83C5');
    expect(bike.semaSurumu, 1);
    expect(bike.jantTipi, 'spoked');
    expect(bike.masaTipi, 'rigid');
    expect(bike.aktarma, 'road');
    expect(bike.pedal, 'flat');
  });

  test('tanınmayan tasarım türü varsayılan türe geri döner', () {
    final bike = GarajBisikleti.fromJson({
      'id': 'future-bike',
      'kaynak': 'unknown-value',
    });
    expect(bike.kaynak, 'owned');
  });
}
