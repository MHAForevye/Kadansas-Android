import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/depo.dart';
import '../core/tema.dart';

/// Saklı oturum artık yenilenemiyor.
class OturumHatasi extends Hata {
  const OturumHatasi()
      : super('Oturum yenilenemedi. Profil bölümünden e-posta hesabınla yeniden giriş yap.');
}

/// Supabase'e doğrudan REST ile bağlanır. Adres ve anahtar derleme sırasında
/// verilir; verilmezse uygulama sunucusuz çalışır.
class Sunucu {
  static const url = String.fromEnvironment('SUPABASE_URL');
  static const anahtar = String.fromEnvironment('SUPABASE_ANON_KEY');
  static const oauthYonlendirme = String.fromEnvironment(
    'OAUTH_REDIRECT_URL',
    defaultValue: 'io.github.kadansas.app://login-callback',
  );

  bool get hazir => url.isNotEmpty && anahtar.isNotEmpty;

  bool _authSdkHazir = false;
  String? _authSdkHatasi;
  bool get googleAuthHazir => hazir && _authSdkHazir;
  String? get googleAuthHatasi => _authSdkHatasi;

  void authSdkDurumunuKaydet({required bool hazir, Object? hata}) {
    _authSdkHazir = hazir;
    _authSdkHatasi = hata?.toString();
  }

  String? _erisim;
  int _bitis = 0;
  Future<void>? _acilis;

  /// Google kimliği bu cihazdaki oturumda görünüyor mu?
  bool get googleBagli {
    if (!googleAuthHazir) return false;
    try {
      final k = Supabase.instance.client.auth.currentUser;
      return k != null &&
          k.id == kimlik &&
          (k.identities?.any((i) => i.provider == 'google') ?? false);
    } catch (_) {
      return false;
    }
  }

  String? get kimlik => depo.oku('kimlik');
  String? get hesapEpostasi => depo.oku('hesap_eposta');

  /// Kısa ömürlü Cloudflare grup bileti almak için yenilenmiş Supabase erişim belirteci.
  Future<String> erisimBelirteci() async {
    await oturum();
    final token = _erisim;
    if (token == null || token.isEmpty) throw const Hata('Oturum belirteci alınamadı.');
    return token;
  }

  /// Mevcut REST oturumunu Supabase Auth'a aktarır ve Google kimliğini
  /// aynı UID'ye bağlar. Yeni kullanıcı oluşturmaz.
  Future<void> googleKimligiBagla() async {
    if (!hazir) throw const Hata('Google bağlantısı bu APK içinde yapılandırılmamış.');
    if (!_authSdkHazir) {
      throw Hata('Google bağlantı bileşeni başlatılamadı. '
          '${_authSdkHatasi ?? 'Supabase Flutter oturumu hazır değil.'}');
    }
    await oturum();
    final refresh = depo.oku('yenileme');
    if (refresh == null || refresh.isEmpty) {
      throw const Hata('Mevcut Kadansas oturumu bulunamadı.');
    }
    final auth = Supabase.instance.client.auth;
    final sonuc = await auth.setSession(refresh);
    if (sonuc.user == null || sonuc.user!.id != kimlik) {
      await auth.signOut();
      throw const Hata('Mevcut Kadansas hesabı doğrulanamadı; işlem durduruldu.');
    }
    await auth.linkIdentity(
      OAuthProvider.google,
      redirectTo: oauthYonlendirme,
    );
  }

  /// OAuth callback'inden gelen oturumu mevcut REST veri katmanına aktarır.
  Future<void> disOturumuKaydet(Session session) async {
    final oncekiKimlik = kimlik;
    if (oncekiKimlik != null && oncekiKimlik != session.user.id) {
      throw const Hata('Google hesabı farklı bir kullanıcıya bağlı. UID korunamadığı için işlem reddedildi.');
    }
    _erisim = session.accessToken;
    _bitis = session.expiresAt ??
        (DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600);
    await depo.yaz('yenileme', session.refreshToken);
    await depo.yaz('kimlik', session.user.id);
    final email = session.user.email;
    if (email != null && email.isNotEmpty) {
      await depo.yaz('hesap_eposta', email.toLowerCase());
      await depo.yaz('hesap_eposta_bekliyor', null);
    }
  }

  Future<void> googleOturumunuEsitle() async {
    final session = Supabase.instance.client.auth.currentSession;
    if (session != null) await disOturumuKaydet(session);
  }

  /// Hesap silindikten sonra silinmiş JWT'nin uygulama belleğinde
  /// kullanılmasını engeller.
  void oturumBilgisiniTemizle() {
    _erisim = null;
    _bitis = 0;
    _acilis = null;
  }

  /// [yeniAcabilir] false ise süresi geçmiş anonim oturumun yerine yenisi
  /// açılmaz (hesap silerken boş bir hesabı silip "silindi" dememek için).
  Future<void> oturum({bool yeniAcabilir = true}) {
    if (!hazir) {
      return Future.error(const Hata('Sunucu henüz ayarlanmadı.'));
    }
    final simdi = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    if (_erisim != null && simdi < _bitis - 60) return Future.value();
    return _acilis ??= _ac(yeniAcabilir).whenComplete(() => _acilis = null);
  }

  /// Sunucu yenileme anahtarını kesin olarak reddetti mi?
  bool _oturumGecersiz(http.Response r) {
    if (![400, 401, 403, 404].contains(r.statusCode)) return false;
    final govde = utf8.decode(r.bodyBytes, allowMalformed: true).toLowerCase();
    return const [
      'refresh_token_not_found',
      'refresh_token_already_used',
      'session_not_found',
      'session_expired',
      'user_not_found',
      'invalid_grant',
      'invalid refresh token',
    ].any(govde.contains);
  }

  Future<void> _ac(bool yeniAcabilir) async {
    final baslik = {'apikey': anahtar, 'Content-Type': 'application/json'};
    final yenileme = depo.oku('yenileme');
    http.Response r;
    if (yenileme != null) {
      r = await http
          .post(Uri.parse('$url/auth/v1/token?grant_type=refresh_token'),
              headers: baslik,
              body: jsonEncode({'refresh_token': yenileme}))
          .timeout(const Duration(seconds: 15));
      // Ağ veya sunucu sorununda yeni hesap AÇMA, sonra tekrar dene.
      if (r.statusCode >= 500 || r.statusCode == 429) {
        throw const Hata('Sunucuya ulaşılamıyor.');
      }
      if (r.statusCode < 300) return _kaydet(r);
      // Anonim hesaba başka yoldan girilemez: kesin reddedildiyse yenisini aç,
      // yoksa kullanıcı sonsuza dek takılı kalır.
      if (!yeniAcabilir || hesapEpostasi != null || !_oturumGecersiz(r)) {
        throw const OturumHatasi();
      }
      for (final k in const [
        'yenileme',
        'kimlik',
        'hesap_eposta_bekliyor',
        'grup_id',
        'grup_kod'
      ]) {
        await depo.yaz(k, null);
      }
    }
    // Supabase Flutter SDK'sının signInAnonymously() isteğiyle aynı gövdeyi
    // gönder. Boş `{}` gövdesi bazı GoTrue sürümlerinde anonim kayıt olarak
    // tanınmayıp normal kayıt doğrulamasına düşebiliyor.
    r = await http
        .post(
          Uri.parse('$url/auth/v1/signup'),
          headers: baslik,
          body: jsonEncode({
            'data': <String, dynamic>{},
            'gotrue_meta_security': <String, dynamic>{
              'captcha_token': null,
            },
          }),
        )
        .timeout(const Duration(seconds: 15));
    if (r.statusCode >= 300) {
      throw Hata(_authHatasi(
        r,
        varsayilan: 'Anonim oturum açılamadı. Supabase Auth ayarlarını kontrol et.',
      ));
    }
    await _kaydet(r);
    await _rpc('profil_hazirla', {'p_ad': depo.ad});
  }

  Future<void> _kaydet(http.Response r) async {
    final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map;
    _erisim = j['access_token'] as String;
    _bitis = DateTime.now().millisecondsSinceEpoch ~/ 1000 +
        (j['expires_in'] as num).toInt();
    await depo.yaz('yenileme', j['refresh_token'] as String);
    await depo.yaz('kimlik', (j['user'] as Map)['id'] as String);
  }


  /// Anonim oturuma e-posta kimliği ekler. E-posta doğrulaması açıksa
  /// parola, kullanıcı bağlantıyı onayladıktan sonra ayrı istekte belirlenir.
  Future<bool> epostaKimligiEkle(String eposta) async {
    await oturum();
    final r = await http.put(
      Uri.parse('$url/auth/v1/user'),
      headers: {
        'apikey': anahtar,
        'Authorization': 'Bearer $_erisim',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({'email': eposta.trim()}),
    ).timeout(const Duration(seconds: 20));
    final sonuc = _coz(r);
    if (sonuc is! Map) throw const Hata('E-posta kimliği doğrulanamadı.');
    await depo.yaz('hesap_eposta_bekliyor', eposta.trim().toLowerCase());
    return sonuc['email_change_sent_at'] != null;
  }

  /// E-posta onayından sonra oturumu yenileyip kalıcı hesap parolasını belirler.
  Future<void> bekleyenHesabaSifreBelirle(String sifre) async {
    if (sifre.length < 8) throw const Hata('Şifre en az 8 karakter olmalı.');
    final eposta = depo.oku('hesap_eposta_bekliyor');
    if (eposta == null) throw const Hata('Önce e-posta adresini eklemelisin.');
    await oturumuYenile();
    final r = await http.put(
      Uri.parse('$url/auth/v1/user'),
      headers: {
        'apikey': anahtar,
        'Authorization': 'Bearer $_erisim',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({'password': sifre}),
    ).timeout(const Duration(seconds: 20));
    _coz(r);
    await depo.yaz('hesap_eposta', eposta);
    await depo.yaz('hesap_eposta_bekliyor', null);
  }

  /// E-posta onayı tamamlandıktan sonra Auth durumunu tekrar okur.
  Future<void> oturumuYenile() async {
    _erisim = null;
    _bitis = 0;
    await oturum();
  }

  /// Başka telefonda kalıcı hesapla oturum açar.
  Future<void> epostaIleGiris(String eposta, String sifre) async {
    if (!hazir) throw const Hata('Bulut yedeği için Supabase ayarlanmalı.');
    final r = await http.post(
      Uri.parse('$url/auth/v1/token?grant_type=password'),
      headers: {'apikey': anahtar, 'Content-Type': 'application/json'},
      body: jsonEncode({'email': eposta.trim(), 'password': sifre}),
    ).timeout(const Duration(seconds: 20));
    if (r.statusCode >= 300) {
      throw Hata(_authHatasi(r));
    }
    await _kaydet(r);
    await depo.yaz('hesap_eposta', eposta.trim().toLowerCase());
    await depo.yaz('hesap_eposta_bekliyor', null);
  }

  String _authHatasi(
    http.Response r, {
    String varsayilan = 'E-posta veya şifre doğrulanamadı.',
  }) {
    try {
      final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map;
      final kod = (j['error_code'] ?? j['code'])?.toString();
      final mesaj = [
        j['msg'],
        j['message'],
        j['error_description'],
        j['error'],
      ].whereType<String>().map((s) => s.trim()).firstWhere(
            (s) => s.isNotEmpty,
            orElse: () => '',
          );

      if (kod == 'anonymous_provider_disabled') {
        return 'Supabase anonim oturum açmayı reddetti. Auth ayarlarında '
            'Anonymous Sign-Ins seçeneğini kontrol et.';
      }
      if (kod == 'captcha_failed') {
        return 'Supabase CAPTCHA doğrulaması başarısız oldu. CAPTCHA ayarlarını kontrol et.';
      }
      if (mesaj.isNotEmpty) {
        return 'Supabase Auth hatası (${r.statusCode}): $mesaj'
            '${kod == null || kod.isEmpty ? '' : ' [$kod]'}';
      }
    } catch (_) {}
    return '$varsayilan (${r.statusCode}).';
  }

  /// Yeni tamamlanan tek sürüşü hemen buluta yazar.
  Future<void> surusYedekle(Map<String, dynamic> veri) async {
    if (!hazir) throw const Hata('Bulut yedeği için Supabase ayarlanmalı.');
    if (hesapEpostasi == null) {
      throw const Hata('Sürüş yedeği için önce hesabını e-posta/şifre ile kalıcılaştır.');
    }
    await oturum();
    final id = veri['id']?.toString();
    if (id == null || !RegExp(r'^[A-Za-z0-9_-]{1,80}$').hasMatch(id)) {
      throw const Hata('Sürüş kimliği geçersiz.');
    }
    await _surusUpsert(id, veri);
  }

  /// Kullanıcının fotoğraf kovasındaki tüm dosyaları cursor tabanlı Storage
  /// list-v2 API'siyle bulur ve resmi Storage remove API'siyle siler.
  Future<void> fotoKlasoruSil() async {
    await oturum();
    final uid = kimlik;
    if (uid == null) return;
    final yollar = <String>[];
    String? cursor;
    while (true) {
      final sorgu = <String, dynamic>{'prefix': '$uid/', 'limit': 1000};
      if (cursor != null) sorgu['cursor'] = cursor;
      final r = await http.post(
        Uri.parse('$url/storage/v1/object/list-v2/photos'),
        headers: {...basliklar, 'Content-Type': 'application/json'},
        body: jsonEncode(sorgu),
      ).timeout(const Duration(seconds: 20));
      final sonuc = _coz(r);
      if (sonuc is! Map || sonuc['objects'] is! List) {
        throw const Hata('Fotoğraf listesi okunamadı.');
      }
      final nesneler = sonuc['objects'] as List;
      for (final row in nesneler) {
        if (row is Map && row['name'] is String) {
          final ad = row['name'] as String;
          // list-v2 yanıtı tam yolu veya klasöre göre göreli adı döndürebilir.
          yollar.add(ad.startsWith('$uid/') ? ad : '$uid/$ad');
        }
      }
      if (sonuc['hasNext'] != true) break;
      final sonraki = sonuc['nextCursor'];
      if (sonraki is! String || sonraki.isEmpty) {
        throw const Hata('Fotoğraf listesi sayfalaması tamamlanamadı.');
      }
      cursor = sonraki;
    }
    for (var i = 0; i < yollar.length; i += 100) {
      final grup = yollar.skip(i).take(100).toList();
      final r = await http.delete(
        Uri.parse('$url/storage/v1/object/photos'),
        headers: {...basliklar, 'Content-Type': 'application/json'},
        body: jsonEncode({'prefixes': grup}),
      ).timeout(const Duration(seconds: 20));
      _coz(r);
    }
  }

  /// Sürüş geçmişini kullanıcıya ait Supabase satırlarına birleştirir.
  /// Önce bulut kayıtları yerel geçmişe alınır, sonra yerelde bulunmayan
  /// sürüşler dahil bütün yerel kayıtlar buluta upsert edilir.
  Future<int> surusYedekleriniEsitle() async {
    if (!hazir) throw const Hata('Bulut yedeği için Supabase ayarlanmalı.');
    if (hesapEpostasi == null) {
      throw const Hata('Sürüş yedeği için önce hesabını e-posta/şifre ile kalıcılaştır.');
    }
    await oturum();
    final uzak = <dynamic>[];
    for (var offset = 0;; offset += 1000) {
      final sayfa = await sec(
          'ride_backups?select=ride_id,payload,updated_at&order=updated_at.desc&limit=1000&offset=$offset');
      uzak.addAll(sayfa);
      if (sayfa.length < 1000) break;
    }
    var indirilen = 0;
    for (final satir in uzak) {
      final payload = satir['payload'];
      if (payload is! Map) continue;
      final veri = Map<String, dynamic>.from(payload);
      final id = (veri['id'] ?? satir['ride_id'])?.toString();
      if (id == null || !RegExp(r'^[A-Za-z0-9_-]{1,80}$').hasMatch(id)) continue;
      // Silinen sürüş indirilmez, buluttaki kopyası yeniden silinir. Liste her
      // satırda okunur: eşitleme sürerken de silme yapılabilir.
      if (depo.silinmisSurusler.contains(id)) {
        try {
          await _surusDeleteRemote(id);
        } catch (_) {} // sonraki eşitlemede yine denenir
        continue;
      }
      veri['id'] = id;
      // Özet listesinde görünen fakat GPS dosyası kaybolmuş kayıtları da onar.
      if (await depo.surusOku(id) == null) {
        await depo.surusKaydet(veri);
        indirilen++;
      }
    }

    for (final ozet in depo.surusler) {
      final id = ozet['id']?.toString();
      if (id == null || id.isEmpty) continue;
      final veri = await depo.surusOku(id);
      if (veri == null) continue;
      await _surusUpsert(id, veri);
    }
    return indirilen;
  }

  Future<void> _surusUpsert(String id, Map<String, dynamic> veri) async {
    final r = await http.post(
      Uri.parse('$url/rest/v1/ride_backups?on_conflict=user_id,ride_id'),
      headers: {
        ...basliklar,
        'Content-Type': 'application/json',
        'Prefer': 'resolution=merge-duplicates,return=minimal',
      },
      body: jsonEncode({
        'user_id': kimlik,
        'ride_id': id,
        'payload': veri,
        'updated_at': veri['updated_at'] ?? DateTime.now().toUtc().toIso8601String(),
      }),
    ).timeout(const Duration(seconds: 20));
    _coz(r);
  }

  Future<void> _surusDeleteRemote(String id) async {
    await sil('ride_backups?user_id=eq.$kimlik&ride_id=eq.$id');
  }

  Future<void> surusYedeginiSil(String id) async {
    if (!hazir || kimlik == null) return;
    await _surusDeleteRemote(id);
  }

  Map<String, String> get basliklar => {
        'apikey': anahtar,
        'Authorization': 'Bearer $_erisim',
      };

  dynamic _coz(http.Response r) {
    final govde = utf8.decode(r.bodyBytes);
    if (r.statusCode >= 300) {
      var yazi = 'Sunucu isteği başarısız (${r.statusCode}).';
      try {
        final m = (jsonDecode(govde) as Map)['message'];
        if (m is String) yazi = m;
      } catch (_) {}
      throw Hata(yazi);
    }
    return govde.isEmpty ? null : jsonDecode(govde);
  }

  Future<dynamic> rpc(String ad, [Map<String, dynamic> veri = const {}]) async {
    await oturum();
    return _rpc(ad, veri);
  }

  // Oturum beklemez; oturum açılırken de kullanılır.
  Future<dynamic> _rpc(String ad, Map<String, dynamic> veri) async {
    final r = await http
        .post(Uri.parse('$url/rest/v1/rpc/$ad'),
            headers: {...basliklar, 'Content-Type': 'application/json'},
            body: jsonEncode(veri))
        .timeout(const Duration(seconds: 15));
    return _coz(r);
  }

  Future<List> sec(String sorgu) async {
    await oturum();
    final r = await http
        .get(Uri.parse('$url/rest/v1/$sorgu'), headers: basliklar)
        .timeout(const Duration(seconds: 15));
    return _coz(r) as List;
  }

  Future<void> ekle(String tablo, Map<String, dynamic> veri) async {
    await oturum();
    final r = await http
        .post(Uri.parse('$url/rest/v1/$tablo'),
            headers: {
              ...basliklar,
              'Content-Type': 'application/json',
              'Prefer': 'return=minimal'
            },
            body: jsonEncode(veri))
        .timeout(const Duration(seconds: 15));
    _coz(r);
  }

  Future<void> guncelle(String sorgu, Map<String, dynamic> veri) async {
    await oturum();
    final r = await http
        .patch(Uri.parse('$url/rest/v1/$sorgu'),
            headers: {
              ...basliklar,
              'Content-Type': 'application/json',
              'Prefer': 'return=minimal'
            },
            body: jsonEncode(veri))
        .timeout(const Duration(seconds: 15));
    _coz(r);
  }

  /// Satır yoksa ekler, [catisma] sütunu eşleşiyorsa günceller.
  Future<void> ustYaz(
      String tablo, String catisma, Map<String, dynamic> veri) async {
    await oturum();
    final r = await http
        .post(Uri.parse('$url/rest/v1/$tablo?on_conflict=$catisma'),
            headers: {
              ...basliklar,
              'Content-Type': 'application/json',
              'Prefer': 'resolution=merge-duplicates,return=minimal'
            },
            body: jsonEncode(veri))
        .timeout(const Duration(seconds: 20));
    _coz(r);
  }

  /// Kalıcı hesaptan bu telefonda çıkış yapar. Yerel sürüşlere dokunmaz.
  Future<void> cikisYap() async {
    if (_authSdkHazir) {
      // SDK oturumu kalırsa bir sonraki açılışta hesap geri gelirdi.
      try {
        await Supabase.instance.client.auth.signOut();
      } catch (_) {}
    }
    if (_erisim != null) {
      try {
        await http
            .post(Uri.parse('$url/auth/v1/logout?scope=local'),
                headers: basliklar)
            .timeout(const Duration(seconds: 10));
      } catch (_) {} // çevrimdışıyken de telefondan çıkılır
    }
    oturumBilgisiniTemizle();
    for (final k in const [
      'yenileme',
      'kimlik',
      'hesap_eposta',
      'hesap_eposta_bekliyor',
      'grup_id',
      'grup_kod',
    ]) {
      await depo.yaz(k, null);
    }
  }

  Future<void> sil(String sorgu) async {
    await oturum();
    final r = await http
        .delete(Uri.parse('$url/rest/v1/$sorgu'), headers: basliklar)
        .timeout(const Duration(seconds: 15));
    _coz(r);
  }

  Future<String> fotoYukle(String dosyaAdi, Uint8List veri) async {
    await oturum();
    final yol = '$kimlik/$dosyaAdi';
    final r = await http
        .post(Uri.parse('$url/storage/v1/object/photos/$yol'),
            headers: {...basliklar, 'Content-Type': 'image/jpeg'}, body: veri)
        .timeout(const Duration(seconds: 40));
    _coz(r);
    return yol;
  }

  Future<void> fotoSil(String yol) async {
    await oturum();
    await http
        .delete(Uri.parse('$url/storage/v1/object/photos/$yol'),
            headers: basliklar)
        .timeout(const Duration(seconds: 15));
  }

  String fotoAdresi(String yol) =>
      '$url/storage/v1/object/authenticated/photos/$yol';
}

final sunucu = Sunucu();
