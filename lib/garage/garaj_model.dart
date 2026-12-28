import 'dart:convert';

import '../core/depo.dart';

/// Kullanıcının kendi bisikletini veya hayalindeki tasarımı temsil eder.
/// Yarış yol bisikleti 3B (GLB) önizlenir; diğer tipler 2B şema kullanır.
class GarajBisikleti {
  const GarajBisikleti({
    required this.id,
    required this.ad,
    required this.tip,
    required this.kadroRengi,
    required this.ikincilRenk,
    this.jantRengi = '#D4D8DE',
    this.yanakRengi = '#252A32',
    this.gidonBandiRengi = '#252A32',
    this.seleRengi = '#252A32',
    this.jantTipi = 'spoked',
    this.masaTipi = 'rigid',
    this.aktarma = 'road',
    this.pedal = 'flat',
    required this.gidon,
    required this.sele,
    required this.teker,
    required this.fren,
    required this.aksesuarlar,
    this.ana = false,
    this.kaynak = 'owned',
    this.fotografDemoKullanildi = false,
    this.olusturulma = '',
    this.guncellenme = '',
    this.semaSurumu = 1,
    this.yuzey = 'gloss',
  });

  final String id;
  final String ad;
  final String tip;
  final String kadroRengi;
  final String ikincilRenk;
  final String jantRengi;
  final String yanakRengi;
  final String gidonBandiRengi;
  final String seleRengi;
  final String jantTipi;
  final String masaTipi;
  final String aktarma;
  final String pedal;
  final String gidon;
  final String sele;
  final String teker;
  final String fren;
  final List<String> aksesuarlar;
  final bool ana;
  /// owned: kendi bisikletim, dream: hayalimdeki, concept: konsept.
  final String kaynak;
  /// Fotoğrafın yalnızca demo/referans olarak kullanıldığını belirtir; dosya saklanmaz.
  final bool fotografDemoKullanildi;
  final String olusturulma;
  final String guncellenme;
  final int semaSurumu;
  /// Boya yüzeyi: gloss (parlak), satin (saten), matte (mat).
  final String yuzey;

  GarajBisikleti copyWith({
    String? id,
    String? ad,
    String? tip,
    String? kadroRengi,
    String? ikincilRenk,
    String? jantRengi,
    String? yanakRengi,
    String? gidonBandiRengi,
    String? seleRengi,
    String? jantTipi,
    String? masaTipi,
    String? aktarma,
    String? pedal,
    String? gidon,
    String? sele,
    String? teker,
    String? fren,
    List<String>? aksesuarlar,
    bool? ana,
    String? kaynak,
    bool? fotografDemoKullanildi,
    String? olusturulma,
    String? guncellenme,
    int? semaSurumu,
    String? yuzey,
  }) => GarajBisikleti(
        id: id ?? this.id,
        ad: ad ?? this.ad,
        tip: tip ?? this.tip,
        kadroRengi: kadroRengi ?? this.kadroRengi,
        ikincilRenk: ikincilRenk ?? this.ikincilRenk,
        jantRengi: jantRengi ?? this.jantRengi,
        yanakRengi: yanakRengi ?? this.yanakRengi,
        gidonBandiRengi: gidonBandiRengi ?? this.gidonBandiRengi,
        seleRengi: seleRengi ?? this.seleRengi,
        jantTipi: jantTipi ?? this.jantTipi,
        masaTipi: masaTipi ?? this.masaTipi,
        aktarma: aktarma ?? this.aktarma,
        pedal: pedal ?? this.pedal,
        gidon: gidon ?? this.gidon,
        sele: sele ?? this.sele,
        teker: teker ?? this.teker,
        fren: fren ?? this.fren,
        aksesuarlar: aksesuarlar ?? this.aksesuarlar,
        ana: ana ?? this.ana,
        kaynak: kaynak ?? this.kaynak,
        fotografDemoKullanildi: fotografDemoKullanildi ?? this.fotografDemoKullanildi,
        olusturulma: olusturulma ?? this.olusturulma,
        guncellenme: guncellenme ?? this.guncellenme,
        semaSurumu: semaSurumu ?? this.semaSurumu,
        yuzey: yuzey ?? this.yuzey,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'ad': ad,
        'tip': tip,
        'kadroRengi': kadroRengi,
        'ikincilRenk': ikincilRenk,
        'jantRengi': jantRengi,
        'yanakRengi': yanakRengi,
        'gidonBandiRengi': gidonBandiRengi,
        'seleRengi': seleRengi,
        'jantTipi': jantTipi,
        'masaTipi': masaTipi,
        'aktarma': aktarma,
        'pedal': pedal,
        'gidon': gidon,
        'sele': sele,
        'teker': teker,
        'fren': fren,
        'aksesuarlar': aksesuarlar,
        'ana': ana,
        'kaynak': kaynak,
        'fotografDemoKullanildi': fotografDemoKullanildi,
        'olusturulma': olusturulma,
        'guncellenme': guncellenme,
        'semaSurumu': semaSurumu,
        'yuzey': yuzey,
      };

  factory GarajBisikleti.fromJson(Map<String, dynamic> j) => GarajBisikleti(
        id: '${j['id'] ?? DateTime.now().microsecondsSinceEpoch}',
        ad: '${j['ad'] ?? 'Yeni bisiklet'}',
        tip: '${j['tip'] ?? 'city_hybrid'}',
        kadroRengi: _renkDogrula('${j['kadroRengi'] ?? '#4D83C5'}'),
        ikincilRenk: _renkDogrula('${j['ikincilRenk'] ?? '#F1CF9B'}'),
        jantRengi: _renkDogrula('${j['jantRengi'] ?? '#D4D8DE'}'),
        yanakRengi: _renkDogrula('${j['yanakRengi'] ?? '#252A32'}'),
        gidonBandiRengi: _renkDogrula('${j['gidonBandiRengi'] ?? '#252A32'}'),
        seleRengi: _renkDogrula('${j['seleRengi'] ?? '#252A32'}'),
        jantTipi: '${j['jantTipi'] ?? 'spoked'}',
        masaTipi: '${j['masaTipi'] ?? 'rigid'}',
        aktarma: '${j['aktarma'] ?? 'road'}',
        pedal: '${j['pedal'] ?? 'flat'}',
        gidon: '${j['gidon'] ?? 'flat'}',
        sele: '${j['sele'] ?? 'comfort'}',
        teker: '${j['teker'] ?? '700c'}',
        fren: '${j['fren'] ?? 'disc_mech'}',
        aksesuarlar: (j['aksesuarlar'] as List? ?? const [])
            .map((e) => '$e')
            .toList(),
        ana: j['ana'] == true,
        kaynak: _kaynakDogrula('${j['kaynak'] ?? 'owned'}'),
        fotografDemoKullanildi: j['fotografDemoKullanildi'] == true,
        olusturulma: '${j['olusturulma'] ?? ''}',
        guncellenme: '${j['guncellenme'] ?? ''}',
        semaSurumu: j['semaSurumu'] is int ? j['semaSurumu'] as int : 1,
        yuzey: _yuzeyDogrula('${j['yuzey'] ?? 'gloss'}'),
      );

  static String _kaynakDogrula(String value) =>
      const {'owned', 'dream', 'concept'}.contains(value) ? value : 'owned';

  static String _yuzeyDogrula(String value) =>
      const {'gloss', 'satin', 'matte'}.contains(value) ? value : 'gloss';

  static String _renkDogrula(String value) {
    final normalized = value.startsWith('#') ? value : '#$value';
    return RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(normalized)
        ? normalized.toUpperCase()
        : '#4D83C5';
  }
}

class GarajVeri {
  static const _anahtar = 'garaj_bisikletler_v1';

  static List<GarajBisikleti> get bisikletler {
    try {
      final raw = depo.oku(_anahtar);
      if (raw == null || raw.isEmpty) return const [];
      final json = jsonDecode(raw);
      if (json is! List) return const [];
      return json
          .whereType<Map>()
          .map((e) => GarajBisikleti.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  static GarajBisikleti? get anaBisiklet {
    final l = bisikletler;
    if (l.isEmpty) return null;
    for (final b in l) {
      if (b.ana) return b;
    }
    return l.first;
  }

  static String get haritaRengi => anaBisiklet?.kadroRengi ?? '#4D83C5';

  static Future<void> kaydet(List<GarajBisikleti> l) async {
    await depo.yaz(_anahtar, jsonEncode(l.map((e) => e.toJson()).toList()));
  }

  static Future<void> ekleVeyaGuncelle(GarajBisikleti b) async {
    final l = bisikletler;
    final index = l.indexWhere((e) => e.id == b.id);
    final anaSecildi = l.isEmpty || b.ana;
    if (anaSecildi) {
      for (var i = 0; i < l.length; i++) {
        l[i] = l[i].copyWith(ana: false);
      }
    }
    if (index < 0) {
      l.add(b.copyWith(ana: anaSecildi));
    } else {
      l[index] = b.copyWith(ana: anaSecildi || b.ana);
    }
    if (!l.any((e) => e.ana) && l.isNotEmpty) {
      l[0] = l[0].copyWith(ana: true);
    }
    await kaydet(l);
  }

  static Future<void> anaYap(String id) async {
    final l = bisikletler
        .map((e) => e.copyWith(ana: e.id == id))
        .toList();
    await kaydet(l);
  }

  static Future<void> sil(String id) async {
    final eski = bisikletler;
    final silinenAna = eski.any((e) => e.id == id && e.ana);
    final l = eski.where((e) => e.id != id).toList();
    if (l.isNotEmpty && (silinenAna || !l.any((e) => e.ana))) {
      for (var i = 0; i < l.length; i++) {
        l[i] = l[i].copyWith(ana: i == 0);
      }
    }
    await kaydet(l);
  }
}

class GarajSecenek {
  const GarajSecenek(this.id, this.ad);
  final String id;
  final String ad;
}

const garajBisikletTipleri = <GarajSecenek>[
  GarajSecenek('road_race', 'Yarış yol bisikleti'),
  GarajSecenek('gravel', 'Gravel / macera'),
  GarajSecenek('touring', 'Tur bisikleti'),
  GarajSecenek('mtb_hardtail', 'Dağ bisikleti'),
  GarajSecenek('city_hybrid', 'Şehir / hibrit'),
  GarajSecenek('step_through', 'Alçak kadrolu'),
  GarajSecenek('folding', 'Katlanır bisiklet'),
  GarajSecenek('e_city', 'Elektrikli şehir bisikleti'),
  GarajSecenek('tandem_road', 'Tandem / çift kişilik'),
  GarajSecenek('rear_seat', 'Arka yolcu oturaklı'),
  GarajSecenek('custom', 'Özgün / hayalimdeki tasarım'),
  GarajSecenek('cruiser', 'Cruiser / sahil bisikleti'),
  GarajSecenek('fatbike', 'Fatbike / kalın lastik'),
  GarajSecenek('bmx', 'BMX'),
  GarajSecenek('trike', 'Üç tekerlekli'),
  GarajSecenek('recumbent', 'Yatar koltuklu'),
];

const garajJantTipleri = <GarajSecenek>[
  GarajSecenek('spoked', 'Telli jant'),
  GarajSecenek('deep', 'Derin profil'),
  GarajSecenek('tri_spoke', 'Üç kollu'),
  GarajSecenek('disc', 'Disk jant'),
];

const garajMasalar = <GarajSecenek>[
  GarajSecenek('rigid', 'Sabit maşa'),
  GarajSecenek('suspension', 'Ön süspansiyon'),
  GarajSecenek('dual_crown', 'Çift taçlı maşa'),
];

const garajAktarmalar = <GarajSecenek>[
  GarajSecenek('road', 'Yol vites sistemi'),
  GarajSecenek('mtb', 'Dağ vites sistemi'),
  GarajSecenek('single_speed', 'Tek vites / sabit'),
  GarajSecenek('internal_hub', 'Göbekten vites'),
  GarajSecenek('electric', 'Elektrik destekli'),
];

const garajPedallar = <GarajSecenek>[
  GarajSecenek('flat', 'Düz platform'),
  GarajSecenek('clipless', 'Kilitli pedal'),
  GarajSecenek('bmx', 'BMX geniş pedal'),
  GarajSecenek('folding', 'Katlanır pedal'),
];

const garajGidonlar = <GarajSecenek>[
  GarajSecenek('flat', 'Düz'),
  GarajSecenek('riser', 'Yükseltilmiş'),
  GarajSecenek('drop', 'Koç boynuzu'),
  GarajSecenek('gravel', 'Açılan drop'),
  GarajSecenek('bullhorn', 'Boğa boynuzu'),
  GarajSecenek('butterfly', 'Kelebek'),
  GarajSecenek('cruiser', 'Geniş cruiser'),
  GarajSecenek('bmx', 'BMX'),
  GarajSecenek('apehanger', 'Yüksek chopper'),
  GarajSecenek('under_seat', 'Koltuk altı'),
];

const garajSeleler = <GarajSecenek>[
  GarajSecenek('race', 'İnce yarış'),
  GarajSecenek('comfort', 'Geniş konfor'),
  GarajSecenek('spring', 'Yaylı konfor'),
  GarajSecenek('retro', 'Klasik'),
  GarajSecenek('banana', 'Muz sele'),
  GarajSecenek('passenger', 'Arka yolcu minderi'),
  GarajSecenek('backrest', 'Sırt dayamalı koltuk'),
  GarajSecenek('cruiser', 'Geniş cruiser sele'),
  GarajSecenek('bmx', 'BMX sele'),
];

const garajTekerler = <GarajSecenek>[
  GarajSecenek('20', '20 inç'),
  GarajSecenek('24', '24 inç'),
  GarajSecenek('26', '26 inç'),
  GarajSecenek('27.5', '27,5 inç'),
  GarajSecenek('29', '29 inç'),
  GarajSecenek('700c', '700c'),
  GarajSecenek('fat', 'Kalın lastik'),
  GarajSecenek('12', '12 inç'),
  GarajSecenek('16', '16 inç'),
];

const garajFrenler = <GarajSecenek>[
  GarajSecenek('caliper', 'Yol tipi jant freni'),
  GarajSecenek('v', 'V fren'),
  GarajSecenek('disc_mech', 'Mekanik disk'),
  GarajSecenek('disc_hyd', 'Hidrolik disk'),
  GarajSecenek('drum', 'Kampana / göbek'),
  GarajSecenek('coaster', 'Kontrpedal'),
  GarajSecenek('none', 'Frensiz görünüm'),
  GarajSecenek('canti', 'Cantilever'),
];

const garajAksesuarlar = <GarajSecenek>[
  GarajSecenek('basket', 'Sepet'),
  GarajSecenek('front_light', 'Ön far'),
  GarajSecenek('rear_light', 'Arka ışık'),
  GarajSecenek('mudguards', 'Çamurluk'),
  GarajSecenek('rack', 'Bagaj'),
  GarajSecenek('bottle', 'Suluk kafesi'),
  GarajSecenek('bags', 'Yan çantalar'),
  GarajSecenek('passenger', 'Yolcu minderi'),
  GarajSecenek('child_seat', 'Çocuk koltuğu görünümü'),
  GarajSecenek('kickstand', 'Ayaklık'),
];
