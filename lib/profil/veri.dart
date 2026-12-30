import 'dart:io';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';

import '../core/depo.dart';
import '../core/tema.dart';
import '../garage/garaj_model.dart';
import 'hesap.dart';

/// Profilin telefonda saklanan alanları ve sürüş özetleri.
class ProfilVeri {
  static final _bellek = <String, SurusOzeti>{};

  static String _anahtar(Map h) => '${h['id']}:${h['mesafe']}:${h['sure_s']}';

  /// Sürüş listesi değişti mi anlamak için.
  static String surusImzasi() => depo.surusler.map(_anahtar).join('|');

  static Future<List<SurusOzeti>> surusler() async {
    final sonuc = <SurusOzeti>[];
    for (final h in depo.surusler) {
      final anahtar = _anahtar(h);
      var o = _bellek[anahtar];
      if (o == null) {
        final kayit = await depo.surusOku('${h['id']}');
        try {
          o = ozetle(kayit ?? h);
        } catch (_) {
          o = ozetle(h); // bozuk kayıt listeyi düşürmesin
        }
        if (o != null) _bellek[anahtar] = o;
      }
      if (o != null) sonuc.add(o);
    }
    return sonuc;
  }

  static String get kullaniciAdi => depo.oku('profil_kadi') ?? '';
  static String get biyografi => depo.oku('profil_bio') ?? '';
  static String get avatar => depo.oku('profil_avatar') ?? ''; // base64 JPEG
  static String get cerceve => depo.oku('profil_cerceve') ?? 'yok';
  static String get kapak => depo.oku('profil_kapak') ?? 'dag';
  static bool get bisikletFotosuSecili => depo.oku('profil_vitrin') == 'foto';

  static GarajBisikleti? get vitrinBisikleti {
    final id = depo.oku('profil_bisiklet');
    for (final b in GarajVeri.bisikletler) {
      if (b.id == id) return b;
    }
    return GarajVeri.anaBisiklet;
  }

  static Future<File?> foto(String anahtar) async {
    final ad = depo.oku(anahtar);
    if (ad == null) return null;
    final dir = await getApplicationDocumentsDirectory();
    final dosya = File('${dir.path}/$ad');
    return await dosya.exists() ? dosya : null;
  }

  static Future<void> fotoKaydet(String anahtar, Uint8List veri) async {
    final dir = await getApplicationDocumentsDirectory();
    final eski = depo.oku(anahtar);
    final ad = '${anahtar}_${DateTime.now().millisecondsSinceEpoch}.jpg';
    await File('${dir.path}/$ad').writeAsBytes(veri, flush: true);
    await depo.yaz(anahtar, ad);
    if (eski != null) {
      try {
        await File('${dir.path}/$eski').delete();
      } catch (_) {}
    }
  }
}

/// Profil fotoğrafını kare küçük resme çevirir, EXIF bilgisini siler.
Uint8List kucukAvatar(Uint8List veri) {
  final ham = img.decodeImage(veri);
  if (ham == null) throw const Hata('Bu fotoğraf okunamadı.');
  final kare = img.copyResizeCropSquare(img.bakeOrientation(ham), size: 192);
  kare.exif = img.ExifData();
  return img.encodeJpg(kare, quality: 80);
}
