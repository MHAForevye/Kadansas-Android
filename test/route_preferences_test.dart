import 'package:flutter_test/flutter_test.dart';
import 'package:kadansas/routing/planla.dart';

void main() {
  test('Sakin yol web ile ayni temel BRouter profilini ve bayragini kullanir', () {
    expect(brouterProfilTercihi('sakin'), 'trekking');
    expect(
      brouterEkTercihleri('sakin', merdivensiz: false),
      {'profile:avoid_unsafe': '1'},
    );
  });

  test('Köprü tercihi web gibi allow_steps bayrağını yalnızca asla için kapatır', () {
    expect(brouterMerdivensizTercihi('sorun_degil'), isFalse);
    expect(brouterMerdivensizTercihi('olmasin'), isFalse);
    expect(brouterMerdivensizTercihi('asla'), isTrue);
  });

  test('Az yokus ve en kisa tercihleri web eslemesini korur', () {
    expect(brouterProfilTercihi('kisa'), 'shortest');
    expect(brouterEkTercihleri('duz', merdivensiz: false),
        {'profile:consider_elevation': '1'});
  });
}
