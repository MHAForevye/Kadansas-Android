import 'dart:async';
import 'dart:math';

import 'package:maplibre_gl/maplibre_gl.dart';

import '../core/geo.dart';
import '../core/tema.dart';
import '../routing/model.dart';
import 'harita.dart';

const _enCokKaro = 600; // OpenFreeMap sınırının (3000 karo, 50 MB) altında

int karoSayisi(LatLngBounds s, int enAz, int enCok) {
  var toplam = 0;
  for (var z = enAz; z <= enCok; z++) {
    final n = 1 << z;
    int x(double lon) => ((lon + 180) / 360 * n).floor();
    int y(double lat) {
      final r = lat * pi / 180;
      return ((1 - log(tan(r) + 1 / cos(r)) / pi) / 2 * n).floor();
    }

    toplam += (x(s.northeast.longitude) - x(s.southwest.longitude) + 1) *
        (y(s.southwest.latitude) - y(s.northeast.latitude) + 1);
  }
  return toplam;
}

/// Rotanın çevresini internetsiz kullanım için indirir (gündüz ve gece).
Future<void> bolgeIndir(Rota r, void Function(int yuzde) ilerleme) async {
  final sinir = sinirlar(r.cizgi, pay: 0.004);
  if (karoSayisi(sinir, 10, 14) > _enCokKaro) {
    throw const Hata('Bu rota tek seferde indirmek için çok büyük.');
  }
  await setHttpHeaders({'User-Agent': uygulamaKimligi});
  for (final stil in ['liberty', 'dark']) {
    final bitti = Completer<void>();
    await downloadOfflineRegion(
      OfflineRegionDefinition(
          bounds: sinir,
          mapStyleUrl: '$haritaStilKoku/$stil',
          minZoom: 10,
          maxZoom: 14),
      metadata: {'ad': '${r.ad} (${stil == 'dark' ? 'gece' : 'gündüz'})'},
      onEvent: (d) {
        if (bitti.isCompleted) return;
        if (d is InProgress) {
          ilerleme(d.progress.round());
        } else if (d is Success) {
          bitti.complete();
        } else if (d is Error) {
          bitti.completeError(const Hata('İndirme yarıda kaldı.'));
        }
      },
    );
    await bitti.future.timeout(const Duration(minutes: 5));
  }
}
