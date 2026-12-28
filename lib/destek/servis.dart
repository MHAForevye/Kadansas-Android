import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import '../core/depo.dart';
import '../core/tema.dart';
import '../data/sunucu.dart';
import 'model.dart';

class DestekServisi extends ChangeNotifier {
  DestekDurumu durum = const DestekDurumu();
  String? hata;
  List<Hediye>? _envanter;

  /// Sahip olunan hediyeler. Süsler çevrimdışıyken de görünsün diye telefonda tutulur.
  List<Hediye> get envanter {
    if (_envanter != null) return _envanter!;
    try {
      return _envanter = hediyeListe(jsonDecode(depo.oku('ds_envanter') ?? '[]'));
    } catch (_) {
      return _envanter = <Hediye>[];
    }
  }

  Hediye? etkin(String kategori) => etkinOlan(envanter, kategori);

  String? get sehir => depo.oku('sehir');

  Future<void> sehirSec(String? il) async {
    await depo.yaz('sehir', il);
    await yukle();
  }

  int _istek = 0;

  Future<void> yukle() async {
    if (!sunucu.hazir) return;
    final sira = ++_istek;
    try {
      final j = await sunucu.rpc('ds_durum', {'p_sehir': sehir}) as Map;
      if (sira != _istek) return; // daha yeni istek var
      durum = DestekDurumu.fromJson(j);
      _envanter = hediyeListe(j['envanter']);
      _kisiler.clear();
      hata = null;
      await depo.yaz('ds_envanter', jsonEncode([for (final h in _envanter!) h.toJson()]));
    } catch (e) {
      if (sira != _istek) return;
      // Durum doğrulanamıyorsa ödeme ve etkinlik gösterme.
      durum = const DestekDurumu();
      hata = hataYazisi(e);
    }
    notifyListeners();
  }

  /// Hesap silinince veya değişince.
  void sifirla() {
    _istek++;
    durum = const DestekDurumu();
    _envanter = null;
    _kisiler.clear();
    notifyListeners();
  }

  Future<void> etkinlestir(Hediye h, bool acik) async {
    await sunucu.rpc('ds_etkinlestir', {'p_hediye': h.id, 'p_acik': acik});
    await yukle();
  }

  Future<void> vitrineKoy(Hediye h, bool goster) async {
    await sunucu.rpc('ds_vitrine_koy', {'p_hediye': h.id, 'p_goster': goster});
    await yukle();
  }

  Future<void> ucretsizAl(UcretsizHediye u) async {
    await sunucu.rpc('ds_ucretsiz_al',
        {'p_etkinlik': u.etkinlikId, 'p_hediye': u.hediye.id, 'p_sehir': sehir});
    await yukle();
  }

  Future<void> hediyeSec(String islem, String bir, String iki) async {
    await sunucu.rpc('ds_hediye_sec', {'p_islem': islem, 'p_bir': bir, 'p_iki': iki});
    await yukle();
  }

  /// Sipariş açar ve sağlayıcının ödeme sayfasına yollar. Hediye yalnızca
  /// sunucu ödemeyi doğruladıktan sonra seçilebilir.
  Future<void> odemeBaslat(Paket p) async {
    final siparis = await sunucu.rpc('ds_siparis_olustur', {'p_paket': p.id, 'p_sehir': sehir}) as Map;
    final r = await http
        .post(Uri.parse('${Sunucu.url}/functions/v1/odeme-baslat'),
            headers: {...sunucu.basliklar, 'Content-Type': 'application/json'},
            body: jsonEncode({'islem_id': siparis['id']}))
        .timeout(const Duration(seconds: 20));
    Map? j;
    try {
      j = jsonDecode(utf8.decode(r.bodyBytes)) as Map;
    } catch (_) {}
    final adres = Uri.tryParse('${j?['url'] ?? ''}');
    if (r.statusCode >= 300 || adres == null || adres.scheme != 'https') {
      throw Hata('${j?['message'] ?? 'Ödeme sayfası açılamadı. Tahsilat yapılmadı.'}');
    }
    if (!await launchUrl(adres, mode: LaunchMode.externalApplication)) {
      throw const Hata('Ödeme sayfası açılamadı.');
    }
  }

  // ---- başkalarının süsleri: aynı karedeki istekler tek çağrıda ----
  final _kisiler = <String, Completer<List<Hediye>>>{};
  final _sirada = <String, Completer<List<Hediye>>>{};

  Future<List<Hediye>> kisiSusleri(String kimlik) {
    final var_ = _kisiler[kimlik];
    if (var_ != null) return var_.future;
    final c = _kisiler[kimlik] = Completer<List<Hediye>>();
    if (_sirada.isEmpty) scheduleMicrotask(_topluAl);
    _sirada[kimlik] = c;
    return c.future;
  }

  Future<void> _topluAl() async {
    final istek = Map.of(_sirada);
    _sirada.clear();
    final sonuc = <String, List<Hediye>>{};
    try {
      final l = await sunucu.rpc('ds_vitrin', {'p_kisiler': istek.keys.take(60).toList()}) as List;
      for (final s in l) {
        (sonuc['${s['user_id']}'] ??= []).add(Hediye.fromJson(s['hediye'] as Map));
      }
    } catch (_) {} // süs gelmezse paylaşım yine görünür
    for (final e in istek.entries) {
      e.value.complete(sonuc[e.key] ?? const []);
    }
  }

  // ---- yönetim ----
  Future<String> gorselYukle(Uint8List veri) async {
    await sunucu.oturum();
    final png = veri.length > 4 && veri[0] == 0x89 && veri[1] == 0x50;
    final ad = '${DateTime.now().millisecondsSinceEpoch}.${png ? 'png' : 'jpg'}';
    final r = await http
        .post(Uri.parse('${Sunucu.url}/storage/v1/object/destek-gorsel/$ad'),
            headers: {...sunucu.basliklar, 'Content-Type': png ? 'image/png' : 'image/jpeg'}, body: veri)
        .timeout(const Duration(seconds: 40));
    if (r.statusCode >= 300) throw const Hata('Görsel yüklenemedi (en çok 2 MB).');
    return '${Sunucu.url}/storage/v1/object/public/destek-gorsel/$ad';
  }

  Future<void> yonetimGuncelle(String sorgu, Map<String, dynamic> veri) async {
    await sunucu.oturum();
    final r = await http
        .patch(Uri.parse('${Sunucu.url}/rest/v1/$sorgu'),
            headers: {...sunucu.basliklar, 'Content-Type': 'application/json', 'Prefer': 'return=representation'},
            body: jsonEncode(veri))
        .timeout(const Duration(seconds: 15));
    if (r.statusCode >= 300 || (jsonDecode(utf8.decode(r.bodyBytes)) as List).isEmpty) {
      throw const Hata('Kaydedilemedi. Değerleri ve yönetici yetkini kontrol et.');
    }
  }
}

final destek = DestekServisi();
