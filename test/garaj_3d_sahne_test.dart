import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kadansas/garage/garaj_3d_sahne.dart';
import 'package:kadansas/garage/garaj_3d_uretim.dart';
import 'package:kadansas/garage/garaj_model.dart';

const _yol = GarajBisikleti(
  id: 'b1',
  ad: 'Deneme',
  tip: 'road_race',
  kadroRengi: '#E56F65',
  ikincilRenk: '#F1CF9B',
  gidon: 'drop',
  sele: 'race',
  teker: '700c',
  fren: 'disc_mech',
  aksesuarlar: ['bottle'],
);

void main() {
  late Model3d model;

  setUpAll(() {
    model = Model3d.glb(File(garaj3dModelYolu).readAsBytesSync());
  });

  Parca3d parca(String ad) => model.parcalar.firstWhere((p) => p.ad == ad);
  Stil3d? stil(String ad, [GarajBisikleti b = _yol]) => garaj3dStil(parca(ad), b);

  test('model okunur ve lastik yanakları ayrılır', () {
    expect(model.parcalar.length, 173);
    expect(parca('Tire_Front').ucgen, isNotEmpty);
    expect(parca('Tire_Front_Yanak').ucgen, isNotEmpty);
  });

  test('yalnız seçili parçalar görünür', () {
    expect(stil('Handlebar_Drop_Crossbar'), isNotNull);
    expect(stil('Handlebar_Drop_L_Joint_1'), isNotNull);
    expect(stil('Handlebar_Flat_Bar'), isNull);
    expect(stil('Saddle_Comfort_Main'), isNull);
    expect(stil('TriSpokes_Front'), isNull);
    expect(stil('Brake_Road_Caliper_ArmA_Front'), isNull);

    final duz = _yol.copyWith(gidon: 'flat', fren: 'caliper', jantTipi: 'deep');
    expect(stil('Handlebar_Flat_Bar', duz), isNotNull);
    expect(stil('Handlebar_Drop_L_Joint_1', duz), isNull);
    expect(stil('Brake_Road_Caliper_ArmA_Front', duz), isNotNull);
    expect(stil('Brake_Hose_Front_0', duz), isNull);
    expect(stil('Rim_Deep_Front', duz), isNotNull);
    expect(stil('Rim_Front', duz), isNull);
    expect(stil('Spokes_Front', duz), isNull);
  });

  test('her alternatif parça en az bir seçimde görünür', () {
    final tasarimlar = [
      _yol.copyWith(gidon: 'flat', sele: 'comfort', jantTipi: 'deep', masaTipi: 'suspension', fren: 'caliper', pedal: 'clipless'),
      _yol.copyWith(gidon: 'riser', sele: 'spring', jantTipi: 'tri_spoke'),
    ];
    for (final p in model.parcalar.where((p) => p.gizliMalzeme)) {
      final gorunur = tasarimlar.any((b) {
        final s = garaj3dStil(p, b);
        return s != null && !s.saydam;
      });
      expect(gorunur, isTrue, reason: p.ad);
    }
  });

  test('3B modeli olmayan seçim saydam gösterilir ve bildirilir', () {
    final b = _yol.copyWith(gidon: 'bullhorn', aksesuarlar: ['basket']);
    expect(stil('Handlebar_Drop_Crossbar', b)!.saydam, isTrue);
    expect(stil('Bottle', b), isNull);
    expect(garaj3dSaydamlar(b), hasLength(1));
    expect(garaj3dGorunmeyenler(b), ['Sepet']);
    expect(garaj3dSaydamlar(_yol), isEmpty);
    expect(garaj3dGlbUygun(b), isFalse);
    expect(garaj3dGlbUygun(_yol), isTrue);
  });

  test('renk seçimi sahneyi değiştirir', () {
    expect(stil('Frame_Main_DownTube')!.renk, 0xFFE56F65);
    final b = _yol.copyWith(yanakRengi: '#E0A04B');
    expect(stil('Tire_Rear_Yanak', b)!.renk, 0xFFE0A04B);
    expect(garaj3dImzasi(b), isNot(garaj3dImzasi(_yol)));
  });

  test('izdüşüm geçerli üçgenler üretir', () {
    final kare = Sahne3d(model, _yol).ciz(donme: 0.42, egim: 0.14, genislik: 360, yukseklik: 280);
    expect(kare.konumlar.length, greaterThan(6000));
    expect(kare.konumlar.length, kare.renkler.length * 2);
    expect(kare.konumlar.every((v) => v.isFinite), isTrue);
  });

  test('her bisiklet tipi 3B üretilir', () {
    for (final t in garajBisikletTipleri) {
      final b = _yol.copyWith(tip: t.id);
      final kare = Sahne3d(garaj3dUret(b), b).ciz(donme: 0.42, egim: 0.14, genislik: 360, yukseklik: 280);
      expect(kare.konumlar, isNotEmpty, reason: t.id);
      expect(kare.konumlar.every((v) => v.isFinite), isTrue, reason: t.id);
    }
  });

  test('boya yüzeyi kaydedilir, eski kayıtlar parlak açılır', () {
    final b = _yol.copyWith(yuzey: 'matte');
    expect(GarajBisikleti.fromJson(b.toJson()).yuzey, 'matte');
    expect(GarajBisikleti.fromJson({'id': 'eski'}).yuzey, 'gloss');
  });
}
