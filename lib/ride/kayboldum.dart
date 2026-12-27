import 'package:flutter/material.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/depo.dart';
import '../core/geo.dart';
import '../core/kadansas_ui.dart';
import '../core/tema.dart';
import '../data/sunucu.dart';
import '../group/grup.dart';
import '../map/osm.dart';
import '../privacy/gizlilik.dart';
import '../routing/model.dart';
import 'konum.dart';
import 'motor.dart';

Future<void> _git(BuildContext ekran, SurusMotoru m, Nokta hedef,
    {bool izdenDon = false}) async {
  try {
    await m.hedefeGit(hedef, izdenDon: izdenDon);
  } catch (e) {
    if (ekran.mounted) bildir(ekran, hataYazisi(e));
  }
}

Future<void> _istasyonaGit(BuildContext ekran, SurusMotoru m) async {
  final p = m.konum;
  if (p == null) {
    bildir(ekran, 'Konum henüz alınmadı.');
    return;
  }
  final ben = konumdan(p);
  final adaylar = <Nokta>[...depo.noktalar, ...?m.rota?.istasyonlar];
  try {
    adaylar.addAll(await istasyonlariGetir(sinirlar([ben], pay: 0.02)));
  } catch (_) {}
  if (!ekran.mounted) return;
  if (adaylar.isEmpty) {
    bildir(ekran, 'Yakında istasyon bulunamadı.');
    return;
  }
  adaylar.sort((a, b) => mesafe(ben, a.yer).compareTo(mesafe(ben, b.yer)));
  await _git(ekran, m, adaylar.first);
}

Future<void> _sms(BuildContext ekran, LatLng ben) async {
  if (evde(ben)) {
    final devam = await onayla(ekran, 'Ev bölgesindesin',
        'Mesaja tam konumun yazılacak. Devam edilsin mi?');
    if (!devam) return;
  }
  final yazi = 'Konumum: https://maps.google.com/?q='
      '${ben.latitude.toStringAsFixed(5)},${ben.longitude.toStringAsFixed(5)}';
  // Mesaj uygulaması dolu açılır; göndermek kullanıcıya kalır.
  final acildi = await launchUrl(
      Uri.parse('sms:?body=${Uri.encodeComponent(yazi)}'),
      mode: LaunchMode.externalApplication);
  if (!acildi && ekran.mounted) bildir(ekran, 'Mesaj uygulaması açılamadı.');
}

Future<void> _konumYolla(BuildContext ekran, SurusMotoru m) async {
  final p = m.konum;
  if (p == null) {
    bildir(ekran, 'Konum henüz alınmadı.');
    return;
  }
  final ben = konumdan(p);
  final grup = depo.oku('grup_id');
  if (grup != null && sunucu.hazir) {
    if (evde(ben)) {
      final devam = await onayla(ekran, 'Ev bölgesindesin',
          'Konumun gruba 10 dakika boyunca gösterilsin mi?');
      if (!devam) return;
      m.evIzniBitis = DateTime.now().add(const Duration(minutes: 10));
    }
    try {
      await konumGonder(grup, ben);
      // Yalnızca sunucu onaylayınca "gönderildi" denir.
      if (ekran.mounted) bildir(ekran, 'Konumun gruba gönderildi.');
      return;
    } catch (_) {
      if (ekran.mounted) {
        bildir(ekran, 'Gruba ulaşılamadı, SMS hazırlanıyor.');
      }
    }
  }
  if (ekran.mounted) await _sms(ekran, ben);
}

Widget _dugme(Widget ikon, String baslik, String? alt, VoidCallback basinca,
        {Color renk = yesil}) =>
    Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: FilledButton(
        style: FilledButton.styleFrom(
            backgroundColor: renk, minimumSize: const Size.fromHeight(64)),
        onPressed: basinca,
        child: Row(children: [
          ikon,
          const SizedBox(width: 12),
          Expanded(
            child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(baslik, style: const TextStyle(fontSize: 18)),
                  if (alt != null) Text(alt),
                ]),
          ),
        ]),
      ),
    );

Future<void> kayboldumAc(BuildContext ekran, SurusMotoru m) {
  final digerleri = m.uyeler.where((u) => !u.benim && u.yer != null).toList()
    ..sort((a, b) => a.yas.compareTo(b.yas));
  return showModalBottomSheet(
    context: ekran,
    isScrollControlled: true,
    builder: (s) {
      void sec(Future<void> Function() is_) {
        Navigator.pop(s);
        is_();
      }

      final bas = m.baslangicNoktasi;
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('Sorun yok, yolu bulalım',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            if (digerleri.isNotEmpty)
              _dugme(
                  const KadansasIcon('friends', size: 28),
                  'Gruba dön',
                  '${digerleri.first.ad} · ${yasYazisi(digerleri.first.yas)}',
                  () => sec(() => _git(
                      ekran,
                      m,
                      Nokta('uye', 'hedef', digerleri.first.ad,
                          digerleri.first.yer!)))),
            if (bas != null)
              _dugme(
                  const KadansasIcon('goal', size: 28),
                  'Başlangıca dön',
                  null,
                  () => sec(() => _git(
                      ekran, m, Nokta('bas', 'hedef', 'Başlangıç', bas),
                      izdenDon: true))),
            _dugme(const KadansasIcon('nearby', size: 28), 'En yakın istasyona git', null,
                () => sec(() => _istasyonaGit(ekran, m))),
            const Divider(),
            _dugme(const KadansasIcon('share', size: 28), 'Konumumu gönder', null,
                () => sec(() => _konumYolla(ekran, m)),
                renk: asfalt),
            if (depo.oku('grup_id') != null)
              _dugme(const Icon(Icons.sms, size: 28), 'SMS ile gönder', null, () {
                final p = m.konum;
                if (p != null) sec(() => _sms(ekran, konumdan(p)));
              }, renk: asfalt),
            _dugme(const Icon(Icons.call, size: 28), '112\'yi ara', null,
                () => sec(() async {
                      await launchUrl(Uri.parse('tel:112'),
                          mode: LaunchMode.externalApplication);
                    }),
                renk: kirmizi),
          ]),
        ),
      );
    },
  );
}
