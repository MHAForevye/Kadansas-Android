import 'dart:convert';
import 'dart:math';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:path_provider/path_provider.dart';

import '../routing/model.dart';
import 'geo.dart';
import 'yerel.dart';

/// Telefonda saklanan her şey. Ev bölgesi buradan dışarı çıkmaz.
class Depo extends ChangeNotifier {
  late SharedPreferences _p;

  Future<void> yukle() async {
    _p = await SharedPreferences.getInstance();
  }

  String? oku(String anahtar) => _p.getString(anahtar);

  Future<void> yaz(String anahtar, String? deger) async {
    if (deger == null) {
      await _p.remove(anahtar);
    } else {
      await _p.setString(anahtar, deger);
    }
    notifyListeners();
  }

  List<Map<String, dynamic>> _liste(String anahtar) => [
        for (final e in (jsonDecode(_p.getString(anahtar) ?? '[]') as List))
          Map<String, dynamic>.from(e as Map)
      ];

  Future<void> _listeYaz(String anahtar, List<Map<String, dynamic>> l) =>
      yaz(anahtar, jsonEncode(l));

  // ---- ayarlar ve anket ----
  bool get tanitimBitti => oku('tanitim') == '1';
  String get gecis => oku('gecis') ?? 'gecit'; // gecit | donus
  String get kopru => oku('kopru') ?? 'olmasin'; // sorun_degil | olmasin | asla
  String get yolTercihi => oku('yol') ?? 'sakin'; // kisa | sakin | duz
  bool get sessiz => oku('sessiz') == '1';
  String get ad => oku('ad') ?? 'Sürücü';

  /// Geçit oylarında "aynı cihaz" kontrolü için rastgele kimlik.
  String get cihaz {
    final var_ = oku('cihaz');
    if (var_ != null) return var_;
    final r = Random.secure();
    final yeni =
        List.generate(16, (_) => r.nextInt(16).toRadixString(16)).join();
    _p.setString('cihaz', yeni);
    return yeni;
  }

  // ---- ev bölgesi ----
  LatLng? _konumOku(String anahtar) {
    final s = oku(anahtar);
    return s == null ? null : llOku(jsonDecode(s));
  }

  LatLng? get evMerkezi => _konumOku('ev_merkez');

  /// Kaydırma bir kez üretilir. Aynı ev tekrar ayarlanırsa merkez değişmez,
  /// yoksa farklı daireler üst üste konup ev bulunabilirdi.
  Future<void> evAyarla(LatLng ev) async {
    final eski = _konumOku('ev_gercek');
    if (eski != null && mesafe(eski, ev) < 200 && evMerkezi != null) return;
    final r = Random.secure();
    final merkez =
        otele(ev, 60 + r.nextDouble() * 120, r.nextDouble() * 360);
    await _p.setString('ev_gercek', jsonEncode(llJson(ev)));
    await yaz('ev_merkez', jsonEncode(llJson(merkez)));
  }

  /// Gizlenen varış noktaları için de kaydırılmış merkez saklanır.
  Future<LatLng> gizliVaris(LatLng varis) async {
    final liste = _liste('varislar');
    for (final v in liste) {
      if (mesafe(llOku(v['g']), varis) < 150) return llOku(v['m']);
    }
    final r = Random.secure();
    final m = otele(varis, 60 + r.nextDouble() * 120, r.nextDouble() * 360);
    liste.add({'g': llJson(varis), 'm': llJson(m)});
    await _listeYaz('varislar', liste);
    return m;
  }

  // ---- rotalar ----
  List<Rota> get rotalar => _liste('rotalar').map(Rota.fromJson).toList();

  Future<void> rotaEkle(Rota r) async {
    final l = _liste('rotalar')..removeWhere((e) => e['id'] == r.id);
    l.insert(0, r.toJson());
    await _listeYaz('rotalar', l);
  }

  Future<void> rotaSil(String id) async {
    await _listeYaz(
        'rotalar', _liste('rotalar')..removeWhere((e) => e['id'] == id));
  }

  // ---- kendi noktalarım ----
  List<Nokta> get noktalar => _liste('noktalar').map(Nokta.fromJson).toList();

  Future<void> noktaEkle(Nokta n) async {
    await _listeYaz('noktalar', _liste('noktalar')..add(n.toJson()));
  }

  Future<void> noktaAdDegistir(String id, String ad) async {
    final l = _liste('noktalar');
    for (final e in l) {
      if (e['id'] == id) e['ad'] = ad;
    }
    await _listeYaz('noktalar', l);
  }

  Future<void> noktaSil(String id) async {
    await _listeYaz(
        'noktalar', _liste('noktalar')..removeWhere((e) => e['id'] == id));
  }

  // ---- sürüş yedeği ve geçmişi ----
  Future<File> _surusDosyasi(String ad) async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/$ad');
  }

  Future<void> aktifSurusYaz(Map<String, dynamic> veri) async {
    final file = await _surusDosyasi('aktif_surus.json');
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(jsonEncode(veri), flush: true);
    // Android/Linux rename atomik olarak hedef dosyanın yerini alır.
    await tmp.rename(file.path);
    await yerel('yenile');
  }

  Future<Map<String, dynamic>?> aktifSurusOku() async {
    try {
      final file = await _surusDosyasi('aktif_surus.json');
      if (!await file.exists()) return null;
      final data = jsonDecode(await file.readAsString());
      if (data is! Map) return null;
      final kayit = Map<String, dynamic>.from(data);
      // Eski sürümün yedeğinde bu alan yok; dosya zamanı aynı bilgiyi verir.
      kayit['son_kayit'] ??= (await file.lastModified()).toIso8601String();
      return kayit;
    } catch (_) { return null; }
  }

  /// Yarım kalan sürüşü olduğu haliyle geçmişe alır ve yedeği kaldırır.
  /// Kayda değer yol yoksa false döner.
  Future<bool> yarimSurusuArsivle() async {
    final v = await aktifSurusOku();
    if (v == null) return false;
    final id = (v['surus_id'] as String?) ?? yeniKimlik();
    final kayit = yarimKayit(v, id);
    if (kayit != null) await surusKaydet(kayit);
    await aktifSurusSil();
    return kayit != null;
  }

  Future<void> aktifSurusSil() async {
    try {
      final file = await _surusDosyasi('aktif_surus.json');
      if (await file.exists()) await file.delete();
    } catch (_) {}
    await yerel('yenile');
  }

  /// En yeni sürüş en üstte.
  List<Map<String, dynamic>> get surusler =>
      _liste('surus_gecmisi')..sort(_yeniOnce);

  static int _yeniOnce(Map a, Map b) =>
      '${b['baslangic']}'.compareTo('${a['baslangic']}');

  Future<void> surusKaydet(Map<String, dynamic> kayit) async {
    final id = kayit['id'] as String;
    if (!RegExp(r'^[A-Za-z0-9_-]{1,80}$').hasMatch(id)) {
      throw const FormatException('Geçersiz sürüş kimliği.');
    }
    final file = await _surusDosyasi('surus_$id.json');
    await file.writeAsString(jsonEncode(kayit), flush: true);
    final liste = surusler..removeWhere((e) => e['id'] == id)..insert(0, {
      'id': id, 'baslangic': kayit['baslangic'], 'mesafe': kayit['mesafe'],
      'sure_s': kayit['sure_s'], 'rota_adi': kayit['rota_adi'] ?? 'Serbest sürüş'
    });
    // Buluttan geri yüklemede sıra karışmasın.
    liste.sort(_yeniOnce);
    // Tamamlanmış sürüşleri kendiliğinden silme. Silme yalnızca kullanıcı
    // açıkça sildiğinde yapılır; bulut yedeği ayrıca sunucuyla eşitlenir.
    await _listeYaz('surus_gecmisi', liste);
    await yerel('yenile');
  }

  Future<Map<String, dynamic>?> surusOku(String id) async {
    if (!RegExp(r'^[A-Za-z0-9_-]{1,80}$').hasMatch(id)) return null;
    try {
      final file = await _surusDosyasi('surus_$id.json');
      if (!await file.exists()) return null;
      final data = jsonDecode(await file.readAsString());
      return data is Map ? Map<String, dynamic>.from(data) : null;
    } catch (_) { return null; }
  }

  Set<String> get silinmisSurusler =>
      (jsonDecode(oku('silinmis_surusler') ?? '[]') as List).cast<String>().toSet();

  Future<void> surusSilmeEsitlendi(String id) async {
    final liste = silinmisSurusler..remove(id);
    await yaz('silinmis_surusler', jsonEncode(liste.toList()));
  }

  Future<void> surusSil(String id) async {
    if (!RegExp(r'^[A-Za-z0-9_-]{1,80}$').hasMatch(id)) return;
    // Çevrimdışıyken silinen sürüş, sonraki bulut eşitlemesinde geri gelmesin.
    final silinen = silinmisSurusler..add(id);
    await yaz('silinmis_surusler', jsonEncode(silinen.toList()));
    final liste = surusler..removeWhere((e) => e['id'] == id);
    await _listeYaz('surus_gecmisi', liste);
    try { final f = await _surusDosyasi('surus_$id.json'); if (await f.exists()) await f.delete(); } catch (_) {}
    await yerel('yenile');
  }

  // ---- albüm ----
  List<Map<String, dynamic>> get paylasimlar => _liste('paylasimlar');

  Future<void> paylasimEkle(Map<String, dynamic> p) async {
    await _listeYaz('paylasimlar', _liste('paylasimlar')..insert(0, p));
  }

  Future<void> paylasimSil(String id) async {
    await _listeYaz('paylasimlar',
        _liste('paylasimlar')..removeWhere((e) => e['id'] == id));
  }

  // ---- uğranan yerler (ortak albüm için 50 m şartı) ----
  Set<String> get ziyaretler =>
      (jsonDecode(oku('ziyaretler') ?? '[]') as List).cast<String>().toSet();

  Future<void> ziyaretEkle(String id) async {
    final z = ziyaretler;
    if (z.add(id)) await yaz('ziyaretler', jsonEncode(z.toList()));
  }

  Future<void> herSeyiSil() async {
    await _p.clear();
    // Sürüş izleri, indirilen fotoğraflar ve aktif sürüş dosyaları aynı
    // uygulama belge dizininde tutulur; hesap silmede yalnızca indeksleri
    // değil dosyaların kendisini de kaldır.
    final dir = await getApplicationDocumentsDirectory();
    if (await dir.exists()) {
      await for (final entity in dir.list()) {
        await entity.delete(recursive: true);
      }
    }
    await yerel('kur');
    notifyListeners();
  }
}

/// Bu kadardan kısa sürüş geçmişe yazılmaz (metre).
const enKisaSurus = 50.0;

/// Yarım sürüş yedeğini tamamlanmış sürüş kaydına çevirir; yol yoksa null.
Map<String, dynamic>? yarimKayit(Map<String, dynamic> v, String id) {
  final mesafeM = (v['mesafe'] as num?)?.toDouble() ?? 0;
  final bas = DateTime.tryParse('${v['baslangic'] ?? ''}');
  if (bas == null || mesafeM < enKisaSurus) return null;
  final durdu = v['duraklatildi'] == true;
  final son = DateTime.tryParse(
          '${v[durdu ? 'duraklatma_basladi' : 'son_kayit'] ?? ''}') ??
      bas;
  final mola = (v['duraklanan_ms'] as num?)?.toInt() ?? 0;
  final kapali = (v['kapali_ms'] as num?)?.toInt() ?? 0;
  final sure = max(0, son.difference(bas).inMilliseconds - mola - kapali);
  final rota = v['rota'];
  return {
    'id': id,
    'baslangic': v['baslangic'],
    'sure_s': sure ~/ 1000,
    'mesafe': mesafeM,
    'rota_adi': rota is Map ? rota['ad'] : 'Serbest sürüş',
    'iz': v['iz'] ?? const [],
    'rota': rota,
    'ornekler': v['ornekler'] ?? const [],
    'mola_s': mola ~/ 1000,
    'updated_at': DateTime.now().toUtc().toIso8601String(),
  };
}

final depo = Depo();
