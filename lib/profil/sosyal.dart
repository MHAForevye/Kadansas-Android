import 'package:flutter/foundation.dart';

import '../core/depo.dart';
import '../core/tema.dart';
import '../data/sunucu.dart';
import 'veri.dart';

class Kisi {
  const Kisi({
    required this.id,
    required this.ad,
    required this.kod,
    this.kullaniciAdi = '',
    this.bio = '',
    this.avatar = '',
    this.cerceve = 'yok',
  });

  factory Kisi.fromJson(Map j) => Kisi(
        id: '${j['id']}',
        ad: '${j['display_name'] ?? 'Bisikletli'}',
        kod: '${j['friend_code'] ?? ''}',
        kullaniciAdi: '${j['username'] ?? ''}',
        bio: '${j['bio'] ?? ''}',
        avatar: '${j['avatar'] ?? ''}',
        cerceve: '${j['frame'] ?? 'yok'}',
      );

  final String id, ad, kod, kullaniciAdi, bio, avatar, cerceve;
}

/// Bir arkadaşlık satırı ve karşıdaki kişi.
class Istek {
  const Istek(this.id, this.kisi);
  final String id;
  final Kisi kisi;
}

class SosyalDurum {
  const SosyalDurum(this.ben, this.arkadaslar, this.gelen, this.giden);
  final Kisi ben;
  final List<Istek> arkadaslar, gelen, giden;
}

const _sqlGerekli = 'Arkadaşlık tabloları hazır değil. Supabase SQL Editor’da '
    'supabase/profil-migration.sql dosyasını bir kez çalıştır.';

/// Supabase üzerindeki profil ve arkadaşlık (istek → kabul) işlemleri.
class Sosyal {
  static final durum = ValueNotifier<SosyalDurum?>(null);
  static final hata = ValueNotifier<String?>(null);
  static bool _ekAlanlar = true;
  static Future<void>? _surmekte;

  static const _temel = 'id,display_name,friend_code';
  static const _tum = '$_temel,username,bio,avatar,frame';

  static void temizle() {
    durum.value = null;
    hata.value = null;
  }

  static Object _cevir(Object e) {
    if (e is Hata &&
        (e.yazi.contains('schema cache') || e.yazi.contains('does not exist'))) {
      return const Hata(_sqlGerekli);
    }
    return e;
  }

  static Future<void> yenile() =>
      _surmekte ??= _yenile().whenComplete(() => _surmekte = null);

  static Future<void> _tazele() async {
    await _surmekte;
    await yenile();
  }

  static Future<void> _yenile() async {
    if (durum.value != null && durum.value!.ben.id != sunucu.kimlik) {
      durum.value = null;
    }
    try {
      if (!sunucu.hazir) {
        throw const Hata('Arkadaşlık için Supabase ayarlı bir APK gerekli.');
      }
      final ben = await esitle();
      final satirlar = await sunucu.sec(
          'friend_requests?select=id,from_user,to_user,status&status=neq.declined'
          '&or=(from_user.eq.${ben.id},to_user.eq.${ben.id})&order=created_at.desc');
      final digerleri = [
        for (final s in satirlar)
          '${s['from_user'] == ben.id ? s['to_user'] : s['from_user']}'
      ];
      final kisiler = <String, Kisi>{};
      for (var i = 0; i < digerleri.length; i += 50) {
        final grup = digerleri.skip(i).take(50).join(',');
        for (final k in await _kisiSec('id=in.($grup)')) {
          kisiler[k.id] = k;
        }
      }
      final arkadaslar = <Istek>[], gelen = <Istek>[], giden = <Istek>[];
      for (final s in satirlar) {
        final benden = s['from_user'] == ben.id;
        final diger = '${benden ? s['to_user'] : s['from_user']}';
        final istek = Istek('${s['id']}',
            kisiler[diger] ?? Kisi(id: diger, ad: 'Bisikletli', kod: ''));
        if (s['status'] == 'accepted') {
          arkadaslar.add(istek);
        } else if (benden) {
          giden.add(istek);
        } else {
          gelen.add(istek);
        }
      }
      durum.value = SosyalDurum(ben, arkadaslar, gelen, giden);
      hata.value = null;
    } catch (e) {
      hata.value = hataYazisi(_cevir(e));
    }
  }

  static Future<List<Kisi>> _kisiSec(String filtre) async {
    Future<List> sec(String alanlar) =>
        sunucu.sec('user_profiles?select=$alanlar&$filtre');
    List satirlar;
    try {
      satirlar = await sec(_ekAlanlar ? _tum : _temel);
    } on Hata catch (e) {
      // Migration çalıştırılmamışsa yeni sütunlar yoktur.
      if (!_ekAlanlar ||
          !RegExp(r'username|bio|avatar|frame').hasMatch(e.yazi)) {
        rethrow;
      }
      _ekAlanlar = false;
      satirlar = await sec(_temel);
    }
    return [for (final s in satirlar) Kisi.fromJson(s as Map)];
  }

  /// Telefondaki profili sunucuyla eşitler. Telefonda hiç girilmemiş alanlar
  /// sunucudan alınır; hesaba girişten sonra [sunucuOncelikli] verilir.
  static Future<Kisi> esitle({bool sunucuOncelikli = false}) async {
    await sunucu.oturum();
    final uid = sunucu.kimlik!;
    _ekAlanlar = true;
    final l = await _kisiSec('id=eq.$uid');
    if (l.isNotEmpty) {
      final s = l.first;
      Future<void> al(String anahtar, String deger) async {
        if (deger.isEmpty) return;
        if (sunucuOncelikli || depo.oku(anahtar) == null) {
          await depo.yaz(anahtar, deger);
        }
      }

      if (s.ad != 'Bisikletli') {
        await al('ad', s.ad.length > 30 ? s.ad.substring(0, 30) : s.ad);
      }
      await al('profil_kadi', s.kullaniciAdi);
      await al('profil_bio', s.bio);
      await al('profil_avatar', s.avatar);
      if (s.cerceve != 'yok') await al('profil_cerceve', s.cerceve);
    }
    try {
      await _yayinla();
    } on Hata catch (e) {
      if (!e.yazi.contains('user_profiles_username')) rethrow;
      await depo.yaz('profil_kadi', ''); // başkasına ait
      await _yayinla();
    }
    return (await _kisiSec('id=eq.$uid')).first;
  }

  static Future<void> _yayinla({String? ad, String? kadi, String? bio}) async {
    final k = kadi ?? ProfilVeri.kullaniciAdi;
    final b = bio ?? ProfilVeri.biyografi;
    final Map<String, dynamic> satir = {
      'id': sunucu.kimlik,
      'display_name': ad ?? depo.ad,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
      if (_ekAlanlar) ...{
        'username': k.isEmpty ? null : k,
        'bio': b.isEmpty ? null : b,
        'avatar': ProfilVeri.avatar.isEmpty ? null : ProfilVeri.avatar,
        'frame': ProfilVeri.cerceve,
      },
    };
    try {
      await sunucu.ustYaz('user_profiles', 'id', satir);
    } on Hata catch (e) {
      // Güncellenmemiş SQL 'yilbasi' rozetini tanımaz; profilin kalanı yine gitsin.
      if (!e.yazi.contains('user_profiles_frame_ids')) rethrow;
      await sunucu.ustYaz('user_profiles', 'id', {...satir, 'frame': 'yok'});
    }
  }

  /// Fotoğraf/çerçeve değişiminden sonra; olmazsa sonraki eşitlemede gider.
  static Future<void> gorunumuYayinla() async {
    if (!sunucu.hazir) return;
    try {
      await sunucu.oturum();
      _ekAlanlar = true;
      await _kisiSec('id=eq.${sunucu.kimlik}');
      await _yayinla();
    } catch (_) {}
  }

  /// Kaydeder; kullanıcıya gösterilecek bir uyarı varsa döndürür.
  /// Kullanıcı adı değişikliği sunucu kabul etmeden telefona yazılmaz.
  static Future<String?> profilKaydet(
      String ad, String kadi, String bio) async {
    String? uyari;
    if (sunucu.hazir) {
      try {
        await sunucu.oturum();
        _ekAlanlar = true;
        await _kisiSec('id=eq.${sunucu.kimlik}');
        await _yayinla(ad: ad, kadi: kadi, bio: bio);
        if (!_ekAlanlar) {
          uyari = 'Telefona kaydedildi. Kullanıcı adı ve biyografinin sunucuda '
              'görünmesi için profil-migration.sql çalıştırılmalı.';
        }
      } catch (e) {
        if (e is Hata && e.yazi.contains('user_profiles_username')) {
          throw const Hata('Bu kullanıcı adı alınmış.');
        }
        final c = _cevir(e);
        if (c is Hata && c.yazi == _sqlGerekli) {
          uyari = 'Telefona kaydedildi. $_sqlGerekli';
        } else if (kadi != ProfilVeri.kullaniciAdi) {
          rethrow;
        } else {
          uyari = 'Telefona kaydedildi, sunucuya gönderilemedi.';
        }
      }
      try {
        await sunucu.rpc('profil_hazirla', {'p_ad': ad});
      } catch (_) {}
    } else if (kadi.isNotEmpty) {
      uyari = 'Telefona kaydedildi. Bu APK sunucusuz olduğu için kullanıcı adı '
          'doğrulanmadı.';
    }
    await depo.yaz('ad', ad);
    await depo.yaz('profil_kadi', kadi);
    await depo.yaz('profil_bio', bio);
    return uyari;
  }

  static Future<List<Kisi>> ara(String sorgu) async {
    final q = sorgu
        .trim()
        .replaceAll(RegExp(r'[^\p{L}\p{N}_. \-]', unicode: true), '');
    if (q.length < 2) throw const Hata('En az 2 karakter yaz.');
    try {
      await sunucu.oturum();
      _ekAlanlar = true;
      final bulunan = <String, Kisi>{};
      Future<void> ekle(String filtre) async {
        for (final k in await _kisiSec('$filtre&limit=20')) {
          bulunan[k.id] = k;
        }
      }

      if (RegExp(r'^[0-9A-Fa-f]{8}$').hasMatch(q)) {
        await ekle('friend_code=eq.${q.toUpperCase()}');
      }
      await ekle('display_name=ilike.*${Uri.encodeComponent(q)}*');
      if (_ekAlanlar) {
        await ekle('username=ilike.*${Uri.encodeComponent(q.toLowerCase())}*');
      }
      bulunan.remove(sunucu.kimlik);
      return bulunan.values.toList();
    } catch (e) {
      throw _cevir(e);
    }
  }

  static Future<void> istekGonder(Kisi k) async {
    try {
      await sunucu.oturum();
      final ben = sunucu.kimlik!;
      final onceki = await sunucu.sec(
          'friend_requests?select=id,from_user,to_user,status'
          '&or=(and(from_user.eq.$ben,to_user.eq.${k.id}),'
          'and(from_user.eq.${k.id},to_user.eq.$ben))');
      if (onceki.isNotEmpty) {
        final s = onceki.first;
        if (s['status'] == 'accepted') throw const Hata('Zaten arkadaşsınız.');
        if (s['status'] == 'pending') {
          throw Hata(s['from_user'] == ben
              ? 'İstek zaten gönderildi.'
              : 'Bu kişi sana istek göndermiş; bekleyen isteklerden kabul et.');
        }
        // Reddeden bensem yeniden ben isteyebilirim.
        if (s['to_user'] != ben) {
          throw const Hata('Bu kişiye daha önce istek gönderildi.');
        }
        await sunucu.sil('friend_requests?id=eq.${s['id']}');
      }
      await sunucu.ekle('friend_requests',
          {'from_user': ben, 'to_user': k.id, 'status': 'pending'});
    } catch (e) {
      throw _cevir(e);
    }
    await _tazele();
  }

  static Future<void> yanitla(String id, bool kabul) async {
    await sunucu.guncelle(
        'friend_requests?id=eq.$id', {'status': kabul ? 'accepted' : 'declined'});
    await _tazele();
  }

  /// Arkadaşlıktan çıkarır ya da gönderilen isteği geri çeker.
  static Future<void> sil(String id) async {
    await sunucu.sil('friend_requests?id=eq.$id');
    await _tazele();
  }
}
