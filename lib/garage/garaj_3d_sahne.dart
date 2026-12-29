import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'garaj_model.dart';

/// Garajın 3B sahnesi: GLB okuma, parça seçimi/boyama ve ekrana izdüşüm.
///
/// Flutter'a ve native eklentiye bağlı değildir; düz Dart olduğu için
/// `flutter test` ile cihazsız sınanabilir.

const garaj3dModelYolu = 'assets/garaj/models/road_race_v2.glb';

/// Hazır GLB yalnızca tüm seçimleri karşılayan yarış yol bisikletinde kullanılır;
/// diğer her tasarım `garaj3dUret` ile kodla üretilir.
bool garaj3dGlbUygun(GarajBisikleti b) =>
    b.tip == 'road_race' && garaj3dSaydamlar(b).isEmpty && garaj3dGorunmeyenler(b).isEmpty;

const _gidonlar3d = {'drop', 'flat', 'riser'};
const _seleler3d = {'race', 'comfort', 'spring'};
const _jantlar3d = {'spoked', 'deep', 'tri_spoke'};
const _masalar3d = {'rigid', 'suspension'};
const _frenler3d = {'disc_mech', 'disc_hyd', 'caliper', 'none'};
const _pedallar3d = {'flat', 'clipless'};
const _olculer3d = {'700c', '29'};

String _ad(List<GarajSecenek> secenekler, String id) {
  for (final e in secenekler) {
    if (e.id == id) return e.ad;
  }
  return id;
}

/// 3B modeli henüz olmayan seçimler; sahnede standart parça saydam çizilir.
List<String> garaj3dSaydamlar(GarajBisikleti b) => [
      if (!_gidonlar3d.contains(b.gidon)) 'Gidon: ${_ad(garajGidonlar, b.gidon)}',
      if (!_seleler3d.contains(b.sele)) 'Sele: ${_ad(garajSeleler, b.sele)}',
      if (!_jantlar3d.contains(b.jantTipi)) 'Jant: ${_ad(garajJantTipleri, b.jantTipi)}',
      if (!_masalar3d.contains(b.masaTipi)) 'Maşa: ${_ad(garajMasalar, b.masaTipi)}',
      if (!_frenler3d.contains(b.fren)) 'Fren: ${_ad(garajFrenler, b.fren)}',
      if (!_pedallar3d.contains(b.pedal)) 'Pedal: ${_ad(garajPedallar, b.pedal)}',
      if (b.aktarma != 'road') 'Aktarma: ${_ad(garajAktarmalar, b.aktarma)}',
    ];

/// 3B sahnede hiç gösterilemeyen seçimler.
List<String> garaj3dGorunmeyenler(GarajBisikleti b) => [
      if (!_olculer3d.contains(b.teker)) 'Ölçü: ${_ad(garajTekerler, b.teker)}',
      for (final a in b.aksesuarlar)
        if (a != 'bottle') _ad(garajAksesuarlar, a),
    ];

/// Sahnenin görünümünü etkileyen alanlar; değişmezse sahne yeniden kurulmaz.
String garaj3dImzasi(GarajBisikleti b) => [
      b.kadroRengi, b.ikincilRenk, b.jantRengi, b.yanakRengi,
      b.gidonBandiRengi, b.seleRengi, b.yuzey, b.gidon, b.sele, b.jantTipi,
      b.masaTipi, b.fren, b.pedal, b.aktarma,
      b.tip, b.teker, b.aksesuarlar.join(','),
    ].join('|');

class Parca3d {
  Parca3d({
    required this.ad,
    required this.konum,
    required this.normal,
    required this.ucgen,
    required this.renk,
    required this.gizliMalzeme,
    required this.metalik,
    this.stil,
  });

  final String ad;
  final Float32List konum;
  final Float32List normal;
  final Uint32List ucgen;
  final int renk;

  /// GLB'de alfa=0 ile saklanan alternatif parça.
  final bool gizliMalzeme;
  final double metalik;

  /// Kodla üretilen parçaların hazır görünümü; GLB parçalarında null.
  final Stil3d? stil;
}

class Model3d {
  Model3d(this.parcalar);

  final List<Parca3d> parcalar;

  /// Uzun üçgenler bölünür; ressam sıralaması (arkadan öne) böylece doğru çalışır.
  static const double _enUzunKenar = 0.06;

  static Model3d glb(Uint8List bayt) {
    final veri = ByteData.sublistView(bayt);
    if (bayt.length < 28 || veri.getUint32(0, Endian.little) != 0x46546C67) {
      throw const FormatException('GLB dosyası değil');
    }
    final jsonBoyu = veri.getUint32(12, Endian.little);
    final kok = jsonDecode(utf8.decode(Uint8List.sublistView(bayt, 20, 20 + jsonBoyu)))
        as Map<String, dynamic>;
    final ikiliBas = 20 + jsonBoyu + 8;

    final erisimciler = kok['accessors'] as List;
    final gorunumler = kok['bufferViews'] as List;
    final aglar = kok['meshes'] as List;
    final malzemeler = kok['materials'] as List;

    int baslangic(Map<String, dynamic> a) {
      final g = gorunumler[a['bufferView'] as int] as Map<String, dynamic>;
      return ikiliBas + ((g['byteOffset'] ?? 0) as int) + ((a['byteOffset'] ?? 0) as int);
    }

    Float32List noktalar(int i) {
      final a = erisimciler[i] as Map<String, dynamic>;
      final bas = baslangic(a);
      final n = (a['count'] as int) * 3;
      final sonuc = Float32List(n);
      for (var k = 0; k < n; k++) {
        sonuc[k] = veri.getFloat32(bas + k * 4, Endian.little);
      }
      return sonuc;
    }

    List<int> indisler(int i) {
      final a = erisimciler[i] as Map<String, dynamic>;
      final bas = baslangic(a);
      final tur = a['componentType'] as int;
      return List<int>.generate(a['count'] as int, (k) {
        if (tur == 5125) return veri.getUint32(bas + k * 4, Endian.little);
        if (tur == 5123) return veri.getUint16(bas + k * 2, Endian.little);
        return veri.getUint8(bas + k);
      });
    }

    final parcalar = <Parca3d>[];
    for (final ham in kok['nodes'] as List) {
      final dugum = ham as Map<String, dynamic>;
      final agNo = dugum['mesh'] as int?;
      if (agNo == null) continue;
      final ilkel = ((aglar[agNo] as Map)['primitives'] as List).first as Map;
      final malzeme = (malzemeler[ilkel['material'] as int] as Map)['pbrMetallicRoughness'] as Map;
      final temel = (malzeme['baseColorFactor'] as List? ?? const [1, 1, 1, 1])
          .map((e) => (e as num).toDouble())
          .toList();
      int kanal(double v) => (v * 255).round().clamp(0, 255);
      final gizli = temel[3] == 0;
      _parcaEkle(
        parcalar,
        ad: '${dugum['name']}',
        nokta: noktalar((ilkel['attributes'] as Map)['POSITION'] as int),
        indis: indisler(ilkel['indices'] as int),
        renk: gizli
            ? 0xFF9EA8B5
            : 0xFF000000 | (kanal(temel[0]) << 16) | (kanal(temel[1]) << 8) | kanal(temel[2]),
        gizli: gizli,
        metalik: gizli ? 0.5 : ((malzeme['metallicFactor'] as num?) ?? 1).toDouble(),
      );
    }
    return Model3d(parcalar);
  }

  /// Kodla üretilen bir parçayı ekler.
  static void parcaUret(
    List<Parca3d> hedef,
    String ad, {
    required List<double> nokta,
    required List<int> indis,
    required Stil3d stil,
  }) =>
      _parcaEkle(hedef,
          ad: ad,
          nokta: Float32List.fromList(nokta),
          indis: indis,
          renk: stil.renk,
          gizli: false,
          metalik: 0,
          stil: stil);

  /// Keskin kenarları koruyan normaller üretir, uzun kenarları böler ve
  /// lastiklerin yanağını ayrı parça yapar (yanak rengi için).
  static void _parcaEkle(
    List<Parca3d> hedef, {
    required String ad,
    required Float32List nokta,
    required List<int> indis,
    required int renk,
    required bool gizli,
    required double metalik,
    Stil3d? stil,
  }) {
    final ucgenSayisi = indis.length ~/ 3;
    final yuzNormal = Float64List(ucgenSayisi * 3);
    final yuzBirim = Float64List(ucgenSayisi * 3);
    final komsu = List<List<int>>.generate(nokta.length ~/ 3, (_) => <int>[]);
    for (var t = 0; t < ucgenSayisi; t++) {
      final a = indis[t * 3] * 3, b = indis[t * 3 + 1] * 3, c = indis[t * 3 + 2] * 3;
      final ux = nokta[b] - nokta[a], uy = nokta[b + 1] - nokta[a + 1], uz = nokta[b + 2] - nokta[a + 2];
      final vx = nokta[c] - nokta[a], vy = nokta[c + 1] - nokta[a + 1], vz = nokta[c + 2] - nokta[a + 2];
      final nx = uy * vz - uz * vy, ny = uz * vx - ux * vz, nz = ux * vy - uy * vx;
      final boy = math.sqrt(nx * nx + ny * ny + nz * nz);
      final ters = boy > 0 ? 1 / boy : 0.0;
      yuzNormal[t * 3] = nx;
      yuzNormal[t * 3 + 1] = ny;
      yuzNormal[t * 3 + 2] = nz;
      yuzBirim[t * 3] = nx * ters;
      yuzBirim[t * 3 + 1] = ny * ters;
      yuzBirim[t * 3 + 2] = nz * ters;
      for (var k = 0; k < 3; k++) {
        komsu[indis[t * 3 + k]].add(t);
      }
    }

    final konum = <double>[];
    final normal = <double>[];
    final anahtarlar = <int, int>{};
    final ucgenler = <int>[];

    for (var t = 0; t < ucgenSayisi; t++) {
      for (var k = 0; k < 3; k++) {
        final v = indis[t * 3 + k];
        var nx = 0.0, ny = 0.0, nz = 0.0;
        for (final g in komsu[v]) {
          final uyum = yuzBirim[t * 3] * yuzBirim[g * 3] +
              yuzBirim[t * 3 + 1] * yuzBirim[g * 3 + 1] +
              yuzBirim[t * 3 + 2] * yuzBirim[g * 3 + 2];
          if (uyum < 0.64) continue; // yaklaşık 50 dereceden keskin kenar
          nx += yuzNormal[g * 3];
          ny += yuzNormal[g * 3 + 1];
          nz += yuzNormal[g * 3 + 2];
        }
        final boy = math.sqrt(nx * nx + ny * ny + nz * nz);
        if (boy > 0) {
          nx /= boy;
          ny /= boy;
          nz /= boy;
        }
        int q(double d) => ((d + 1) * 31).round();
        final anahtar = v * 262144 + q(nx) * 4096 + q(ny) * 64 + q(nz);
        ucgenler.add(anahtarlar.putIfAbsent(anahtar, () {
          konum.addAll([nokta[v * 3], nokta[v * 3 + 1], nokta[v * 3 + 2]]);
          normal.addAll([nx, ny, nz]);
          return konum.length ~/ 3 - 1;
        }));
      }
    }

    final ortalar = <int, int>{};
    int orta(int i, int j) {
      final anahtar = i < j ? i * 1048576 + j : j * 1048576 + i;
      return ortalar.putIfAbsent(anahtar, () {
        for (var k = 0; k < 3; k++) {
          konum.add((konum[i * 3 + k] + konum[j * 3 + k]) / 2);
        }
        final nx = normal[i * 3] + normal[j * 3];
        final ny = normal[i * 3 + 1] + normal[j * 3 + 1];
        final nz = normal[i * 3 + 2] + normal[j * 3 + 2];
        final boy = math.sqrt(nx * nx + ny * ny + nz * nz);
        final ters = boy > 0 ? 1 / boy : 0.0;
        normal.addAll([nx * ters, ny * ters, nz * ters]);
        return konum.length ~/ 3 - 1;
      });
    }

    double kenar(int i, int j) {
      final x = konum[i * 3] - konum[j * 3];
      final y = konum[i * 3 + 1] - konum[j * 3 + 1];
      final z = konum[i * 3 + 2] - konum[j * 3 + 2];
      return x * x + y * y + z * z;
    }

    final bolunmus = <int>[];
    final kuyruk = List<int>.of(ucgenler);
    while (kuyruk.isNotEmpty) {
      var c = kuyruk.removeLast();
      var b = kuyruk.removeLast();
      var a = kuyruk.removeLast();
      final ab = kenar(a, b), bc = kenar(b, c), ca = kenar(c, a);
      final enUzun = math.max(ab, math.max(bc, ca));
      if (enUzun <= _enUzunKenar * _enUzunKenar) {
        bolunmus.addAll([a, b, c]);
        continue;
      }
      // En uzun kenar a-b olacak şekilde, yönü bozmadan döndür.
      if (enUzun == bc) {
        final eski = a;
        a = b;
        b = c;
        c = eski;
      } else if (enUzun == ca) {
        final eski = a;
        a = c;
        c = b;
        b = eski;
      }
      final m = orta(a, b);
      kuyruk.addAll([a, m, c, m, b, c]);
    }

    final konumlar = Float32List.fromList(konum);
    final normaller = Float32List.fromList(normal);
    Parca3d parca(String isim, List<int> u) => Parca3d(
          ad: isim,
          konum: konumlar,
          normal: normaller,
          ucgen: Uint32List.fromList(u),
          renk: renk,
          gizliMalzeme: gizli,
          metalik: metalik,
          stil: stil,
        );

    if (stil != null || !ad.startsWith('Tire_')) {
      hedef.add(parca(ad, bolunmus));
      return;
    }

    var enAz = double.infinity, enCok = -double.infinity;
    var altY = double.infinity, ustY = -double.infinity;
    for (var i = 0; i < konum.length; i += 3) {
      enAz = math.min(enAz, konum[i]);
      enCok = math.max(enCok, konum[i]);
      altY = math.min(altY, konum[i + 1]);
      ustY = math.max(ustY, konum[i + 1]);
    }
    final mx = (enAz + enCok) / 2, my = (altY + ustY) / 2;
    final disYaricap = (enCok - enAz) / 2;
    final sirt = <int>[], yanak = <int>[];
    double yaricap(int i) {
      final x = konum[i * 3] - mx, y = konum[i * 3 + 1] - my;
      return math.sqrt(x * x + y * y);
    }

    for (var t = 0; t < bolunmus.length; t += 3) {
      final r0 = yaricap(bolunmus[t]);
      final r1 = yaricap(bolunmus[t + 1]);
      final r2 = yaricap(bolunmus[t + 2]);
      // En küçük ve en büyük yarıçapın ortası: aynı halkadaki iki üçgen birlikte kalır.
      final halka = (math.min(r0, math.min(r1, r2)) + math.max(r0, math.max(r1, r2))) / 2;
      (halka > disYaricap - 0.010 ? sirt : yanak).addAll(bolunmus.sublist(t, t + 3));
    }
    hedef.add(parca(ad, sirt));
    hedef.add(parca('${ad}_Yanak', yanak));
  }
}

/// Bir parçanın seçili tasarımdaki görünümü.
class Stil3d {
  const Stil3d(
    this.renk, {
    this.saydam = false,
    this.parlama = 0.18,
    this.keskinlik = 3,
    this.kaydirX = 0,
    this.kaydirY = 0,
  });

  final int renk;
  final bool saydam;

  /// Parlama gücü (0–1).
  final double parlama;

  /// Parlama üssü 2^keskinlik.
  final int keskinlik;

  /// Parçanın model üzerinde kaydırılacağı miktar (metre).
  final double kaydirX, kaydirY;
}

int _renkKodu(String hex) =>
    0xFF000000 | (int.tryParse(hex.replaceFirst('#', ''), radix: 16) ?? 0x4D83C5);

/// Parça bu tasarımda görünmüyorsa null döner.
Stil3d? garaj3dStil(Parca3d p, GarajBisikleti b) {
  if (p.stil != null) return p.stil;
  final ad = p.ad;
  bool bas(String onEk) => ad.startsWith(onEk);
  var saydam = false;

  Stil3d duz([int? renk]) {
    final metal = p.metalik > 0.6;
    return Stil3d(
      renk ?? p.renk,
      saydam: saydam,
      parlama: metal ? 0.38 : 0.07,
      keskinlik: metal ? 4 : 2,
    );
  }

  Stil3d boya(String hex) {
    final (parlama, keskinlik) = switch (b.yuzey) {
      'matte' => (0.03, 1),
      'satin' => (0.22, 3),
      _ => (0.60, 5),
    };
    return Stil3d(_renkKodu(hex), saydam: saydam, parlama: parlama, keskinlik: keskinlik);
  }

  /// Seçim bu gruba aitse true. Seçimin 3B modeli yoksa [standart] grup
  /// saydam gösterilir.
  bool secili(String secim, Set<String> modeller, String grup, String standart) {
    if (modeller.contains(secim)) return secim == grup;
    if (grup != standart) return false;
    saydam = true;
    return true;
  }

  // Kadro ve lastik
  if (bas('Frame_Main') || bas('Frame_Joint')) return boya(b.kadroRengi);
  if (bas('Frame_Accent_HeadTube')) return boya(b.ikincilRenk);
  if (bas('Tire_')) return ad.endsWith('_Yanak') ? duz(_renkKodu(b.yanakRengi)) : duz();

  // Gidon
  if (bas('Handlebar_')) {
    final grup = bas('Handlebar_Flat')
        ? 'flat'
        : bas('Handlebar_Riser')
            ? 'riser'
            : 'drop';
    if (!secili(b.gidon, _gidonlar3d, grup, 'drop')) return null;
    return ad.contains('Tape') || ad.contains('Grip') ? duz(_renkKodu(b.gidonBandiRengi)) : duz();
  }
  if (bas('Brake_Hood') || bas('Brake_Lever')) {
    if (b.fren == 'none') return null;
    saydam = !_gidonlar3d.contains(b.gidon) || !_frenler3d.contains(b.fren);
    // Fren kolları yol gidonuna göre modellendi; düz gidonlarda boruya yaklaştırılır.
    final (kx, ky) = switch (b.gidon) {
      'flat' => (-0.045, 0.0),
      'riser' => (-0.060, 0.030),
      _ => (0.0, 0.0),
    };
    final temel = duz();
    return Stil3d(
      temel.renk,
      saydam: temel.saydam,
      parlama: temel.parlama,
      keskinlik: temel.keskinlik,
      kaydirX: kx,
      kaydirY: ky,
    );
  }

  // Sele
  if (bas('Saddle_')) {
    final grup = bas('Saddle_Comfort')
        ? 'comfort'
        : bas('Saddle_Spring')
            ? 'spring'
            : 'race';
    if (!secili(b.sele, _seleler3d, grup, 'race')) return null;
    return ad.endsWith('_Main') ? duz(_renkKodu(b.seleRengi)) : duz();
  }

  // Tekerlek
  if (bas('TriSpokes')) {
    return secili(b.jantTipi, _jantlar3d, 'tri_spoke', 'spoked') ? duz(_renkKodu(b.jantRengi)) : null;
  }
  if (bas('Spokes_Deep')) {
    return secili(b.jantTipi, _jantlar3d, 'deep', 'spoked') ? duz() : null;
  }
  if (bas('Spokes_')) {
    return secili(b.jantTipi, _jantlar3d, 'spoked', 'spoked') ? duz() : null;
  }
  if (bas('Rim_Deep')) {
    return b.jantTipi == 'deep' ? duz(_renkKodu(b.jantRengi)) : null;
  }
  if (bas('Rim_')) {
    if (b.jantTipi == 'deep') return null;
    return bas('Rim_Lip') ? duz() : duz(_renkKodu(b.jantRengi));
  }

  // Maşa
  if (bas('Fork_Blade')) {
    return secili(b.masaTipi, _masalar3d, 'rigid', 'rigid') ? boya(b.ikincilRenk) : null;
  }
  if (bas('Fork_Suspension')) {
    if (b.masaTipi != 'suspension') return null;
    return bas('Fork_Suspension_Lower') ? boya(b.ikincilRenk) : duz();
  }
  if (bas('Fork_Crown')) return boya(b.ikincilRenk);

  // Fren
  if (bas('Brake_Road_Caliper')) return b.fren == 'caliper' ? duz() : null;
  if (bas('Brake_Rotor') || bas('Rotor_Arm') || bas('Brake_Caliper') || bas('Brake_Hose')) {
    if (b.fren == 'caliper' || b.fren == 'none') return null;
    saydam = !_frenler3d.contains(b.fren);
    return duz();
  }

  // Pedal
  if (bas('Pedal_')) {
    final grup = bas('Pedal_Clipless') ? 'clipless' : 'flat';
    return secili(b.pedal, _pedallar3d, grup, 'flat') ? duz() : null;
  }

  // Aktarma
  if (bas('Chain') || bas('Derailleur') || bas('Cassette') || bas('Crankset')) {
    saydam = b.aktarma != 'road';
    return duz();
  }

  // Suluk kafesi
  if (bas('Bottle')) return b.aksesuarlar.contains('bottle') ? duz() : null;

  return duz();
}

/// Ekrana çizilmeye hazır üçgenler (arkadan öne sıralı).
class Kare3d {
  const Kare3d(this.konumlar, this.renkler);

  /// x,y çiftleri; her üçgen için altı değer.
  final Float32List konumlar;

  /// Her köşe için ARGB.
  final Int32List renkler;
}

class Sahne3d {
  Sahne3d(Model3d model, GarajBisikleti bisiklet) {
    var nokta = 0, ucgen = 0;
    for (final p in model.parcalar) {
      final stil = garaj3dStil(p, bisiklet);
      if (stil == null) continue;
      _parcalar.add(p);
      _stiller.add(stil);
      nokta += p.konum.length ~/ 3;
      ucgen += p.ucgen.length ~/ 3;
    }
    _ex = Float32List(nokta);
    _ey = Float32List(nokta);
    _ez = Float32List(nokta);
    _nr = Int32List(nokta);
    _kose = Int32List(ucgen * 3);
    _kova = Int32List(ucgen);
    _secilen = Int32List(ucgen);
    _sirali = Int32List(ucgen);
    _cikisKonum = Float32List(ucgen * 6);
    _cikisRenk = Int32List(ucgen * 3);
    var taban = 0, t = 0;
    for (final p in _parcalar) {
      for (final i in p.ucgen) {
        _kose[t++] = taban + i;
      }
      taban += p.konum.length ~/ 3;
    }
  }

  static const double _uzaklik = 4.2;
  static const double _merkezY = 0.6;
  static const int _kovaSayisi = 8192;
  static const int _saydamAlfa = 0x4C;

  final List<Parca3d> _parcalar = [];
  final List<Stil3d> _stiller = [];
  late final Float32List _ex, _ey, _ez, _cikisKonum;
  late final Int32List _nr, _kose, _kova, _secilen, _sirali, _cikisRenk;
  final Int32List _sayac = Int32List(_kovaSayisi);

  /// [donme] dikey eksen, [egim] yatay eksen etrafında radyan.
  Kare3d ciz({
    required double donme,
    required double egim,
    required double genislik,
    required double yukseklik,
    double yakinlik = 1,
    double kaydirX = 0,
    double kaydirY = 0,
  }) {
    final cd = math.cos(donme), sd = math.sin(donme);
    final ce = math.cos(egim), se = math.sin(egim);
    final olcek = math.min(genislik / 2.02, yukseklik / 1.36) * yakinlik;
    final ox = genislik / 2 + kaydirX, oy = yukseklik / 2 + kaydirY;

    // Işıklar kameraya sabit: model dönerken aydınlatma yerinde kalır.
    const lx = -0.351, ly = 0.652, lz = 0.672; // ana ışık
    const dx = 0.846, dy = 0.181, dz = 0.501; // dolgu ışığı
    const hx = -0.192, hy = 0.357, hz = 0.914; // yarım vektör

    var taban = 0;
    for (var s = 0; s < _parcalar.length; s++) {
      final p = _parcalar[s];
      final stil = _stiller[s];
      final kirmizi = (stil.renk >> 16) & 0xFF;
      final yesil = (stil.renk >> 8) & 0xFF;
      final mavi = stil.renk & 0xFF;
      final alfa = (stil.saydam ? _saydamAlfa : 0xFF) << 24;
      final sayi = p.konum.length ~/ 3;
      for (var i = 0; i < sayi; i++) {
        final x = p.konum[i * 3] + stil.kaydirX;
        final y = p.konum[i * 3 + 1] + stil.kaydirY - _merkezY;
        final z = p.konum[i * 3 + 2];
        final x1 = cd * x + sd * z;
        final z1 = cd * z - sd * x;
        final y2 = ce * y - se * z1;
        final z2 = se * y + ce * z1;
        final k = olcek * _uzaklik / (_uzaklik - z2);
        final j = taban + i;
        _ex[j] = ox + x1 * k;
        _ey[j] = oy - y2 * k;
        _ez[j] = z2;

        final nx0 = p.normal[i * 3];
        final ny0 = p.normal[i * 3 + 1];
        final nz0 = p.normal[i * 3 + 2];
        final nx = cd * nx0 + sd * nz0;
        final nz1 = cd * nz0 - sd * nx0;
        final ny = ce * ny0 - se * nz1;
        final nz = se * ny0 + ce * nz1;
        var isik = 0.44;
        final a = nx * lx + ny * ly + nz * lz;
        if (a > 0) isik += 0.54 * a;
        final d = nx * dx + ny * dy + nz * dz;
        if (d > 0) isik += 0.18 * d;
        var h = nx * hx + ny * hy + nz * hz;
        var parlak = 0.0;
        if (h > 0) {
          for (var n = 0; n < stil.keskinlik; n++) {
            h *= h;
          }
          parlak = 255 * stil.parlama * h;
        }
        var r = (kirmizi * isik + parlak).toInt();
        var g = (yesil * isik + parlak).toInt();
        var bl = (mavi * isik + parlak).toInt();
        if (r > 255) r = 255;
        if (g > 255) g = 255;
        if (bl > 255) bl = 255;
        _nr[j] = alfa | (r << 16) | (g << 8) | bl;
      }
      taban += sayi;
    }

    _sayac.fillRange(0, _kovaSayisi, 0);
    var adet = 0;
    final toplam = _kose.length ~/ 3;
    for (var t = 0; t < toplam; t++) {
      final a = _kose[t * 3], b = _kose[t * 3 + 1], c = _kose[t * 3 + 2];
      final alan = (_ex[b] - _ex[a]) * (_ey[c] - _ey[a]) - (_ey[b] - _ey[a]) * (_ex[c] - _ex[a]);
      if (alan >= 0) continue; // arkaya bakan yüz
      final derinlik = (_ez[a] + _ez[b] + _ez[c]) / 3;
      var kova = ((derinlik + 1.6) * (_kovaSayisi / 3.2)).toInt();
      if (kova < 0) kova = 0;
      if (kova >= _kovaSayisi) kova = _kovaSayisi - 1;
      _secilen[adet] = t;
      _kova[adet] = kova;
      _sayac[kova]++;
      adet++;
    }
    var sira = 0;
    for (var k = 0; k < _kovaSayisi; k++) {
      final n = _sayac[k];
      _sayac[k] = sira;
      sira += n;
    }
    for (var i = 0; i < adet; i++) {
      _sirali[_sayac[_kova[i]]++] = _secilen[i];
    }
    for (var i = 0; i < adet; i++) {
      final t = _sirali[i];
      for (var k = 0; k < 3; k++) {
        final v = _kose[t * 3 + k];
        _cikisKonum[i * 6 + k * 2] = _ex[v];
        _cikisKonum[i * 6 + k * 2 + 1] = _ey[v];
        _cikisRenk[i * 3 + k] = _nr[v];
      }
    }
    return Kare3d(
      Float32List.sublistView(_cikisKonum, 0, adet * 6),
      Int32List.sublistView(_cikisRenk, 0, adet * 3),
    );
  }
}
