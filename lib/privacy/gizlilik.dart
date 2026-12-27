import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:maplibre_gl/maplibre_gl.dart';

import '../core/depo.dart';
import '../core/geo.dart';
import '../core/tema.dart';

const evYaricapi = 300.0;

bool evde(LatLng p) {
  final m = depo.evMerkezi;
  return m != null && mesafe(p, m) <= evYaricapi;
}

/// Ev bölgesindeki (ve istenirse gizli varıştaki) noktaları atar.
/// Geriye birbirinden kopuk parçalar döner.
List<List<LatLng>> kirp(List<LatLng> cizgi, {LatLng? varisMerkezi}) {
  final parcalar = <List<LatLng>>[];
  var simdiki = <LatLng>[];
  for (final p in sikilastir(cizgi)) {
    final gizli = evde(p) ||
        (varisMerkezi != null && mesafe(p, varisMerkezi) <= evYaricapi);
    if (gizli) {
      if (simdiki.length > 1) parcalar.add(simdiki);
      simdiki = <LatLng>[];
    } else {
      simdiki.add(p);
    }
  }
  if (simdiki.length > 1) parcalar.add(simdiki);
  return parcalar;
}

/// Rota hesabı internetteki sunucuda yapıldığı için ev bölgesindeki uç,
/// bölgenin diğer uca bakan kenarıyla değiştirilir.
LatLng disariTasi(LatLng p, LatLng digerUc) {
  final m = depo.evMerkezi;
  if (m == null || !evde(p)) return p;
  if (evde(digerUc)) {
    throw const Hata('İki uç da ev bölgende; bu mesafe için rota çıkarılmıyor.');
  }
  return otele(m, evYaricapi + 25, yon(m, digerUc));
}

/// Fotoğrafı küçültür ve konum dahil tüm EXIF bilgisini siler.
/// compute() ile arka planda çalıştırılır.
Uint8List temizFoto(Uint8List veri) {
  final ham = img.decodeImage(veri);
  if (ham == null) throw const Hata('Bu fotoğraf okunamadı.');
  var g = img.bakeOrientation(ham);
  if (g.width > 1280 || g.height > 1280) {
    g = g.width >= g.height
        ? img.copyResize(g, width: 1280)
        : img.copyResize(g, height: 1280);
  }
  g.exif = img.ExifData();
  return img.encodeJpg(g, quality: 72);
}
