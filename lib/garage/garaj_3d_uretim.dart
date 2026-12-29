import 'dart:math' as math;

import 'garaj_3d_sahne.dart';
import 'garaj_model.dart';

/// Hazır GLB'si olmayan tasarımların 3B modelini seçimlerden kodla üretir.
typedef _N = List<double>; // [x, y, z]

_N _p(double x, double y, [double z = 0]) => [x, y, z];
_N _ara(_N a, _N b, double t) => [for (var i = 0; i < 3; i++) a[i] + (b[i] - a[i]) * t];
_N _yan(_N a, double z) => [a[0], a[1], a[2] + z];

const _metal = 0xFFAEB4BD, _siyah = 0xFF22262D, _koyu = 0xFF4A505A;

Model3d garaj3dUret(GarajBisikleti b) {
  final parcalar = <Parca3d>[];
  final tip = b.tip;
  // Uzun gövdeli tipler kadraja sığsın diye küçültülür.
  final olcek = tip == 'tandem_road' ? 0.82 : (tip == 'recumbent' ? 0.92 : 1.0);
  int hex(String s) => 0xFF000000 | (int.tryParse(s.replaceFirst('#', ''), radix: 16) ?? 0x4D83C5);
  final (parlama, keskinlik) = switch (b.yuzey) {
    'matte' => (0.03, 1),
    'satin' => (0.22, 3),
    _ => (0.60, 5),
  };
  final kadro = hex(b.kadroRengi), detay = hex(b.ikincilRenk), jant = hex(b.jantRengi);
  final bant = hex(b.gidonBandiRengi), seleR = hex(b.seleRengi);

  /// [yol] boyunca boru. [r2] uç yarıçapı, [ez] yanal basıklık/genişlik.
  void boru(String ad, List<_N> yol, double r, int renk,
      {double? r2, double ez = 1, int n = 8, bool kapali = false, bool boya = false}) {
    final nokta = <double>[];
    final indis = <int>[];
    final m = yol.length;
    for (var i = 0; i < m; i++) {
      final once = yol[kapali ? (i - 1 + m) % m : math.max(0, i - 1)];
      final sonra = yol[kapali ? (i + 1) % m : math.min(m - 1, i + 1)];
      var t = [for (var k = 0; k < 3; k++) sonra[k] - once[k]];
      final tb = math.sqrt(t[0] * t[0] + t[1] * t[1] + t[2] * t[2]);
      t = [for (final d in t) d / (tb == 0 ? 1 : tb)];
      // u: t'ye dik; v = t × u
      final yardimci = t[2].abs() < 0.9 ? const [0.0, 0.0, 1.0] : const [0.0, 1.0, 0.0];
      _N carp(_N a, _N c) => [a[1] * c[2] - a[2] * c[1], a[2] * c[0] - a[0] * c[2], a[0] * c[1] - a[1] * c[0]];
      var u = carp(yardimci, t);
      final ub = math.sqrt(u[0] * u[0] + u[1] * u[1] + u[2] * u[2]);
      u = [for (final d in u) d / ub];
      final v = carp(t, u);
      final yr = r2 == null || m < 2 ? r : r + (r2 - r) * i / (m - 1);
      for (var k = 0; k < n; k++) {
        final a = 2 * math.pi * k / n + (n == 4 ? math.pi / 4 : 0);
        for (var e = 0; e < 3; e++) {
          final sapma = yr * (math.cos(a) * u[e] + math.sin(a) * v[e]);
          nokta.add((yol[i][e] + sapma * (e == 2 ? ez : 1)) * olcek);
        }
      }
    }
    final halka = kapali ? m : m - 1;
    for (var i = 0; i < halka; i++) {
      for (var k = 0; k < n; k++) {
        final a = i * n + k, c = i * n + (k + 1) % n;
        final d = ((i + 1) % m) * n + k, e = ((i + 1) % m) * n + (k + 1) % n;
        indis.addAll([a, c, e, a, e, d]);
      }
    }
    if (!kapali) {
      for (final uc in [0, m - 1]) {
        final orta = nokta.length ~/ 3;
        nokta.addAll([for (final d in yol[uc]) d * olcek]);
        for (var k = 0; k < n; k++) {
          final a = uc * n + k, c = uc * n + (k + 1) % n;
          indis.addAll(uc == 0 ? [orta, c, a] : [orta, a, c]);
        }
      }
    }
    Model3d.parcaUret(parcalar, ad,
        nokta: nokta,
        indis: indis,
        stil: Stil3d(renk,
            parlama: boya ? parlama : (renk == _metal ? 0.38 : 0.07),
            keskinlik: boya ? keskinlik : (renk == _metal ? 4 : 2)));
  }

  void cizgi(String ad, _N a, _N c, double r, int renk, {bool boya = false, int n = 8}) =>
      boru(ad, [a, c], r, renk, boya: boya, n: n);
  void cift(String ad, _N a, _N c, double z, double r, int renk, {bool boya = false}) {
    for (final s in [-z, z]) {
      cizgi(ad, _yan(a, s), _yan(c, s), r, renk, boya: boya);
    }
  }

  List<_N> cember(_N o, double r, [int n = 36]) => [
        for (var i = 0; i < n; i++)
          _p(o[0] + r * math.cos(2 * math.pi * i / n), o[1] + r * math.sin(2 * math.pi * i / n), o[2]),
      ];
  void disk(String ad, _N o, double r, double kalinlik, int renk) =>
      boru(ad, [_yan(o, -kalinlik / 2), _yan(o, kalinlik / 2)], r, renk, n: 20);

  // Ölçüler
  final R = const {'12': .165, '16': .21, '20': .255, '24': .30, '26': .33, '27.5': .348, '29': .368}[b.teker] ??
      (tip == 'bmx' || tip == 'folding' ? .255 : .346);
  final kalin = tip == 'fatbike' || b.teker == 'fat'
      ? .058
      : const {'road_race': .016, 'gravel': .023, 'mtb_hardtail': .032, 'bmx': .03, 'cruiser': .032}[tip] ?? .022;
  final wb = switch (tip) {
    'tandem_road' => 1.66,
    'bmx' => .94,
    'folding' => 1.02,
    'cruiser' || 'recumbent' => 1.2,
    _ => math.max(1.12, 2 * R + .2),
  };
  final A = _p(-wb / 2, R), F = _p(wb / 2, R);
  final alcak = tip == 'bmx';
  final yatar = tip == 'recumbent';
  final bb = yatar ? _p(F[0] + .12, .55) : _p(A[0] + .43, math.max(.25, R - .07));
  final st = _p(bb[0] - .13, alcak ? .56 : (tip == 'mtb_hardtail' || tip == 'fatbike' ? .72 : .79));
  final ust = _p(F[0] - .17, alcak ? .70 : .82);
  final alt = _p(F[0] - .13, alcak ? .60 : .68);
  final sele = yatar ? _p(-.16, .46) : _p(st[0] - .03, alcak ? .66 : .91);
  final bb2 = _p(bb[0] + .62, bb[1]);
  final st2 = _p(st[0] + .62, st[1]);

  // Tekerlekler
  void teker(_N o, String ad) {
    boru('Lastik_$ad', cember(o, R - kalin), kalin, _siyah, kapali: true);
    for (final s in [-1.0, 1.0]) {
      boru('Yanak_$ad', cember(_yan(o, s * kalin * .82), R - kalin * 1.25), kalin * .3, hex(b.yanakRengi),
          kapali: true, n: 5);
    }
    final jr = R - 2 * kalin - .006;
    boru('Jant_$ad', cember(o, jr), .011, jant, kapali: true, n: 6);
    disk('Gobek_$ad', o, .026, .09, _metal);
    switch (b.jantTipi) {
      case 'disc':
        disk('Jant_Disk_$ad', o, jr, .022, jant);
      case 'tri_spoke':
        for (var i = 0; i < 3; i++) {
          final a = 2 * math.pi * i / 3 + .5;
          boru('Jant_Kol_$ad', [o, _p(o[0] + jr * math.cos(a), o[1] + jr * math.sin(a), o[2])], .038, jant,
              r2: .018, ez: .35);
        }
      default:
        if (b.jantTipi == 'deep') boru('Jant_Derin_$ad', cember(o, jr - .03), .025, jant, kapali: true, ez: .45);
        final uclar = cember(o, b.jantTipi == 'deep' ? jr - .05 : jr, 16);
        for (var i = 0; i < 16; i++) {
          cizgi('Tel_$ad', _yan(o, i.isEven ? .03 : -.03), uclar[i], .0028, _metal, n: 4);
        }
    }
    // Fren
    switch (b.fren) {
      case 'disc_mech' || 'disc_hyd':
        disk('Fren_Disk_$ad', _yan(o, .052), .085, .005, _metal);
        cizgi('Fren_Kaliper_$ad', _p(o[0] - .09, o[1] + .02, o[2] + .06), _p(o[0] - .06, o[1] + .07, o[2] + .06),
            b.fren == 'disc_hyd' ? .023 : .018, _siyah);
      case 'caliper' || 'v' || 'canti':
        final y = o[1] + jr;
        final z = kalin + .012;
        final acik = b.fren == 'canti' ? .05 : 0.0;
        cift('Fren_Kol_$ad', _p(o[0], y - .01, o[2]), _p(o[0], y + (b.fren == 'v' ? .09 : .05), o[2]), z + acik,
            .009, b.fren == 'caliper' ? _metal : _siyah);
        cizgi('Fren_Kopru_$ad', _p(o[0], y + .05, o[2] - z - acik), _p(o[0], y + .05, o[2] + z + acik), .006, _metal);
      case 'drum' || 'coaster':
        disk('Fren_Kampana_$ad', o, b.fren == 'drum' ? .07 : .045, .085, _koyu);
        if (b.fren == 'coaster') cizgi('Fren_Kontra_$ad', _yan(o, .05), _p(o[0] + .14, o[1], .05), .008, _metal);
    }
  }

  if (tip == 'trike') {
    for (final s in [-.27, .27]) {
      teker(_yan(A, s), 'Arka');
    }
    cizgi('Aks', _yan(A, -.27), _yan(A, .27), .018, kadro, boya: true);
  } else {
    teker(A, 'Arka');
  }
  teker(F, 'On');

  // Kadro
  void k(List<_N> yol, [double r = .022]) => boru('Kadro', yol, r, kadro, boya: true);
  switch (tip) {
    case 'recumbent':
      k([A, _p(A[0] + .3, .37), _p(.18, .37), bb], .03);
      k([_p(.18, .37), alt]);
    case 'tandem_road':
      k([A, bb, st, A]);
      k([bb, bb2, alt]);
      k([st, st2, ust]);
      k([bb2, st2]);
      k([st, bb2], .016);
    case 'folding':
      k([A, bb, st, A], .018);
      k([bb, _ara(bb, alt, .5), alt], .034);
      disk('Katlama_Mentesesi', _ara(bb, alt, .5), .045, .09, _metal);
    case 'step_through':
      k([A, bb, st, A]);
      k([bb, _p(bb[0] + .2, bb[1] + .03), alt], .028);
      k([_ara(bb, st, .3), _p(bb[0] + .18, bb[1] + .15), _ara(alt, ust, .3)]);
    case 'cruiser':
      k([A, bb, st, A]);
      k([bb, _p(bb[0] + .3, bb[1] + .08), alt]);
      k([A, _ara(A, st, .9), _p(st[0] + .25, .86), ust]);
    case 'custom':
      k([A, bb, st, A]);
      k([bb, alt], .032);
      k([st, _p(0, .91), ust]);
    default:
      k([A, bb, st, A]);
      k([bb, alt], tip == 'e_city' ? .034 : .025);
      k([st, ust]);
  }
  boru('Kafa', [alt, ust], .031, detay, boya: true);

  // Maşa
  final taksim = kalin + .025;
  final catal = _ara(alt, F, .5);
  switch (b.masaTipi) {
    case 'suspension' || 'dual_crown':
      final cifte = b.masaTipi == 'dual_crown';
      cift('Masa_Ust', cifte ? ust : alt, catal, taksim, .015, _metal);
      cift('Masa_Alt', catal, F, taksim, .026, detay, boya: true);
      for (final y in [alt, if (cifte) ust]) {
        cizgi('Masa_Tac', _yan(y, -taksim), _yan(y, taksim), .022, _koyu);
      }
    default:
      cift('Masa', alt, F, taksim, .016, detay, boya: true);
      cizgi('Masa_Tac', _yan(alt, -taksim), _yan(alt, taksim), .02, detay, boya: true);
  }

  // Gidon: (x, y, z) kelepçeye göre; iki yana aynalanır.
  final kelepce = yatar ? _p(alt[0] - .05, .86) : _p(ust[0] + .06, ust[1] + .08);
  cizgi('Gidon_Bogazi', ust, _p(ust[0] - .01, ust[1] + .08), .018, _koyu);
  cizgi('Gidon_Bogazi', _p(ust[0] - .01, ust[1] + .08), kelepce, .018, _koyu);
  final bicim = switch (b.gidon) {
    'riser' => [_p(0, 0, .08), _p(-.01, .06, .15), _p(-.03, .06, .31)],
    'drop' => [_p(0, 0, .2), _p(.08, -.01, .21), _p(.1, -.08, .21), _p(.05, -.13, .21), _p(-.04, -.13, .21)],
    'gravel' => [_p(0, 0, .19), _p(.08, -.01, .22), _p(.09, -.08, .25), _p(.04, -.12, .28), _p(-.04, -.12, .29)],
    'bullhorn' => [_p(0, 0, .19), _p(.04, 0, .22), _p(.15, .02, .22), _p(.16, .07, .22)],
    'butterfly' => [_p(.09, 0, .14), _p(.08, .01, .28), _p(-.04, .02, .29), _p(-.09, .02, .16), _p(-.08, .02, .02)],
    'cruiser' => [_p(0, .02, .12), _p(-.04, .08, .25), _p(-.2, .08, .3)],
    'bmx' => [_p(0, 0, .06), _p(-.02, .17, .13), _p(-.04, .18, .3)],
    'apehanger' => [_p(0, 0, .09), _p(-.03, .31, .2), _p(-.13, .32, .3)],
    'under_seat' => [_p(0, 0, .1), _p(-.1, 0, .26)],
    _ => [_p(0, 0, .31)],
  };
  final merkez = b.gidon == 'under_seat' ? _p(sele[0] + .05, sele[1] - .2) : kelepce;
  if (b.gidon == 'under_seat') cizgi('Gidon_Baglanti', merkez, kelepce, .012, _metal);
  for (final s in [-1.0, 1.0]) {
    final yol = [merkez, for (final q in bicim) _p(merkez[0] + q[0], merkez[1] + q[1], q[2] * s)];
    boru('Gidon', yol, .012, _metal);
    final son = yol.last, onceki = yol[yol.length - 2];
    cizgi('Gidon_Elcik', _ara(son, onceki, b.gidon == 'flat' ? .4 : .75), son, .018, bant);
    if (b.fren != 'none' && b.fren != 'coaster') {
      final kol = _ara(son, onceki, .65);
      cizgi('Fren_Elcek', kol, _p(kol[0] + .07, kol[1] - .06, kol[2]), .008, _siyah);
    }
  }
  if (b.gidon == 'bmx') {
    cizgi('Gidon_Ara', _p(kelepce[0] - .02, kelepce[1] + .11, -.11), _p(kelepce[0] - .02, kelepce[1] + .11, .11), .01, _metal);
  }

  // Sele
  void koltuk(_N s, String bicimi) {
    final x = s[0], y = s[1];
    void minder(List<_N> yol, double r, double r2, double genis) =>
        boru('Sele', yol, r, seleR, r2: r2, ez: genis);
    switch (bicimi) {
      case 'comfort' || 'spring' || 'cruiser':
        final g = bicimi == 'cruiser' ? 3.1 : 2.4;
        minder([_p(x - .11, y), _p(x, y), _p(x + .14, y)], .045, .018, g);
        if (bicimi == 'spring') {
          for (var i = 0; i < 3; i++) {
            for (final z in [-.06, .06]) {
              boru('Yay', cember(_p(x - .08, y - .045 - i * .018, z), .018, 10), .004, _metal, kapali: true, n: 4);
            }
          }
        }
      case 'banana':
        minder([_p(x - .3, y + .18), _p(x - .24, y + .04), _p(x - .08, y), _p(x + .17, y + .02)], .035, .025, 1.7);
      case 'passenger':
        minder([_p(x - .3, y), _p(x + .1, y)], .045, .035, 2);
      case 'backrest':
        minder([_p(x - .08, y), _p(x + .16, y)], .045, .03, 2.6);
        minder([_p(x - .1, y + .01), _p(x - .2, y + .2), _p(x - .27, y + .4)], .04, .03, 3);
      case 'retro':
        minder([_p(x - .11, y - .005), _p(x, y - .015), _p(x + .15, y + .01)], .04, .014, 1.9);
      case 'bmx':
        minder([_p(x - .09, y + .02), _p(x, y - .01), _p(x + .11, y + .015)], .04, .025, 1.3);
      default:
        minder([_p(x - .11, y), _p(x, y - .005), _p(x + .15, y)], .03, .011, 2.1);
    }
  }

  cizgi('Sele_Borusu', yatar ? _p(sele[0], .37) : st, sele, .014, _metal);
  koltuk(sele, yatar && b.sele == 'comfort' ? 'backrest' : b.sele);
  if (tip == 'tandem_road') {
    final s2 = _p(st2[0] - .03, sele[1]);
    cizgi('Sele_Borusu', st2, s2, .014, _metal);
    koltuk(s2, b.sele);
    cift('Arka_Gidon', _p(st2[0] - .06, .8), _p(sele[0] + .13, .8), .15, .011, _metal);
    cizgi('Arka_Gidon', _p(st2[0] - .06, .8, -.15), _p(st2[0] - .06, .8, .15), .011, _metal);
  }

  // Aktarma ve pedallar
  final dag = b.aktarma == 'mtb';
  final halkaR = dag ? .08 : .1;
  final disliR = dag ? .085 : (b.aktarma == 'road' ? .055 : .036);
  const zz = .065;
  for (final m in [bb, if (tip == 'tandem_road') bb2]) {
    boru('Aynakol_Dislisi', cember(_yan(m, zz), halkaR, 24), .008, _metal, kapali: true, n: 5);
    disk('Orta_Gobek', m, .035, .14, _koyu);
    for (final s in [-1.0, 1.0]) {
      final uc = _p(m[0] + .14 * s, m[1] - .07 * s, .1 * s);
      cizgi('Krank', _p(m[0], m[1], .08 * s), uc, .012, _koyu);
      final (en, boy) = switch (b.pedal) {
        'clipless' => (.028, .06),
        'bmx' => (.065, .11),
        'folding' => (.035, .07),
        _ => (.045, .09),
      };
      boru('Pedal', [_p(uc[0], uc[1], .1 * s), _p(uc[0], uc[1], (.1 + boy) * s)], en,
          b.pedal == 'folding' ? detay : _siyah, n: 4, ez: 1);
    }
  }
  disk('Arka_Disli', _yan(A, zz), disliR, .018, _koyu);
  for (final s in [-1.0, 1.0]) {
    cizgi('Zincir', _p(A[0], A[1] + disliR * s, zz), _p(bb[0], bb[1] + halkaR * s, zz), .006, _siyah, n: 4);
    if (tip == 'tandem_road') {
      cizgi('Zincir', _p(bb[0], bb[1] + halkaR * s, zz), _p(bb2[0], bb[1] + halkaR * s, zz), .006, _siyah, n: 4);
    }
  }
  if (b.aktarma == 'road' || dag) {
    boru('Vites_Aktarici', [_p(A[0], A[1] - .03, .08), _p(A[0] + .03, A[1] - disliR - (dag ? .07 : .04), .08)], .016, _siyah);
  }
  if (b.aktarma == 'internal_hub') disk('Vites_Gobegi', A, .058, .1, _metal);
  if (b.aktarma == 'electric' || tip == 'e_city') {
    disk('Motor', bb, .075, .12, _siyah);
    boru('Batarya', [_ara(bb, alt, .25), _ara(bb, alt, .72)], .052, _siyah);
  }

  // Aksesuarlar
  final ek = {...b.aksesuarlar, if (tip == 'rear_seat') 'passenger'};
  final rafY = R * 2 + .06;
  if (ek.contains('rack') || ek.contains('passenger') || ek.contains('bags') || ek.contains('child_seat')) {
    cift('Bagaj', _p(A[0] - .17, rafY), _p(A[0] + .16, rafY), .07, .009, _koyu);
    cift('Bagaj_Ayak', A, _p(A[0] - .08, rafY), .075, .008, _koyu);
  }
  if (ek.contains('bags')) {
    for (final z in [-.13, .13]) {
      boru('Canta', [_p(A[0] - .05, rafY - .02, z), _p(A[0] - .05, rafY - .25, z)], .11, detay, ez: .5, n: 10);
    }
  }
  if (ek.contains('passenger')) {
    koltuk(_p(A[0] + .06, rafY + .05), 'passenger');
    cift('Basamak', A, _p(A[0], A[1], .09), .09, .016, _metal);
  }
  if (ek.contains('child_seat')) {
    boru('Cocuk_Koltugu', [_p(A[0] + .12, rafY + .08), _p(A[0] - .1, rafY + .08), _p(A[0] - .17, rafY + .36)], .055,
        _koyu, ez: 2);
  }
  if (ek.contains('basket')) {
    final x = F[0] + .02, y = math.max(rafY + .02, .72);
    for (var i = 0; i < 3; i++) {
      final h = y + i * .075, g = .11 + i * .012;
      boru('Sepet', [_p(x - g, h, -g), _p(x + g, h, -g), _p(x + g, h, g), _p(x - g, h, g)], .007, _koyu,
          kapali: true, n: 5);
    }
    for (final dx in [-1.0, 1.0]) {
      cift('Sepet_Dik', _p(x + dx * .11, y), _p(x + dx * .134, y + .15), .122, .006, _koyu);
    }
    cizgi('Sepet_Ayak', alt, _p(x, y), .01, _koyu);
  }
  if (ek.contains('mudguards')) {
    for (final o in [A, F]) {
      boru('Camurluk', cember(o, R + .028, 36).sublist(3, o == A ? 19 : 16), .014, detay, ez: kalin * 100 + 1, boya: true);
    }
  }
  if (ek.contains('front_light')) {
    boru('On_Far', [_p(alt[0] + .06, alt[1] + .08), _p(alt[0] + .12, alt[1] + .08)], .025, 0xFFFFE08A, r2: .04);
  }
  if (ek.contains('rear_light')) {
    disk('Arka_Isik', _p(sele[0] - .06, sele[1] - .09), .028, .045, 0xFFE5362B);
  }
  if (ek.contains('bottle')) {
    final a = _ara(bb, st, .3), c = _ara(bb, st, .65);
    boru('Suluk', [_p(a[0] + .07, a[1] + .02), _p(c[0] + .07, c[1] + .02)], .036, detay);
  }
  if (ek.contains('kickstand')) {
    cizgi('Ayaklik', _p(bb[0] - .08, bb[1], -.06), _p(bb[0] - .22, .02, -.2), .012, _koyu);
  }
  return Model3d(parcalar);
}
