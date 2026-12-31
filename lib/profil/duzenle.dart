import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../core/depo.dart';
import '../core/tema.dart';
import '../garage/garaj_ekrani.dart';
import '../garage/garaj_model.dart';
import '../privacy/gizlilik.dart';
import 'hesap.dart';
import 'profil_tema.dart';
import 'sosyal.dart';
import 'veri.dart';

Future<String?> _menu(BuildContext context, List<(String, IconData, String)> l) =>
    showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (final (id, ikon, ad) in l)
              ListTile(
                leading: Icon(ikon),
                title: Text(ad),
                onTap: () => Navigator.pop(c, id),
              ),
          ]),
        ),
      ),
    );

/// Kamera ya da galeriden fotoğraf; konum dahil EXIF silinmiş döner.
Future<Uint8List?> _fotoSec(BuildContext context) async {
  final secim = await _menu(context, const [
    ('galeri', Icons.photo_library_outlined, 'Galeriden seç'),
    ('kamera', Icons.photo_camera_outlined, 'Fotoğraf çek'),
  ]);
  if (secim == null) return null;
  final x = await ImagePicker().pickImage(
      source: secim == 'kamera' ? ImageSource.camera : ImageSource.gallery,
      maxWidth: 2000,
      imageQuality: 90);
  if (x == null) return null;
  return compute(temizFoto, await x.readAsBytes());
}

Future<void> avatarSec(BuildContext context) async {
  try {
    final foto = await _fotoSec(context);
    if (foto == null) return;
    final kucuk = await compute(kucukAvatar, foto);
    await depo.yaz('profil_avatar', base64Encode(kucuk));
    unawaited(Sosyal.gorunumuYayinla());
  } catch (e) {
    if (context.mounted) bildir(context, hataYazisi(e));
  }
}

/// Vitrin alanındaki "Düzenle" menüsü.
Future<void> vitrinDuzenle(BuildContext context) async {
  final bisiklet = ProfilVeri.vitrinBisikleti;
  final secim = await _menu(context, [
    ('ekle', Icons.add, 'Bisiklet ekle / garajı aç'),
    if (GarajVeri.bisikletler.length > 1)
      ('sec', Icons.swap_horiz, 'Vitrindeki bisikleti seç'),
    if (bisiklet != null)
      ('model', Icons.tune, 'Modeli ve rengi değiştir'),
    ('foto', Icons.add_a_photo_outlined, 'Bisiklet fotoğrafı yükle'),
    if (ProfilVeri.bisikletFotosuSecili)
      ('3b', Icons.threed_rotation, '3B modele dön'),
    ('kapak', Icons.landscape_outlined, 'Kapak arka planını değiştir'),
  ]);
  if (secim == null || !context.mounted) return;
  try {
    switch (secim) {
      case 'ekle':
        await Navigator.push(context,
            MaterialPageRoute(builder: (_) => const GarajEkrani()));
      case 'sec':
        final id = await _menu(context, [
          for (final b in GarajVeri.bisikletler)
            (b.id, Icons.pedal_bike, b.ad),
        ]);
        if (id != null) {
          await depo.yaz('profil_vitrin', '3b');
          await depo.yaz('profil_bisiklet', id);
        }
      case 'model':
        final yeni = await Navigator.push<GarajBisikleti>(
          context,
          MaterialPageRoute(
              builder: (_) => BisikletDuzenleyici(mevcut: bisiklet)),
        );
        if (yeni != null) {
          await GarajVeri.ekleVeyaGuncelle(yeni);
          await depo.yaz('profil_vitrin', '3b');
        }
      case 'foto':
        final foto = await _fotoSec(context);
        if (foto != null) {
          await ProfilVeri.fotoKaydet('profil_bisiklet_foto', foto);
          await depo.yaz('profil_vitrin', 'foto');
        }
      case '3b':
        await depo.yaz('profil_vitrin', '3b');
      case 'kapak':
        final tur = await _menu(context, const [
          ('dag', Icons.terrain_outlined, 'Dağ yolu'),
          ('gece', Icons.nightlight_outlined, 'Gece yolu'),
          ('sade', Icons.crop_square, 'Sade lacivert'),
          ('foto', Icons.image_outlined, 'Kendi fotoğrafım'),
        ]);
        if (tur == null || !context.mounted) return;
        if (tur == 'foto') {
          final foto = await _fotoSec(context);
          if (foto == null) return;
          await ProfilVeri.fotoKaydet('profil_kapak_foto', foto);
        }
        await depo.yaz('profil_kapak', tur);
    }
  } catch (e) {
    if (context.mounted) bildir(context, hataYazisi(e));
  }
}

class ProfilDuzenle extends StatefulWidget {
  const ProfilDuzenle({super.key});

  @override
  State<ProfilDuzenle> createState() => _ProfilDuzenleState();
}

class _ProfilDuzenleState extends State<ProfilDuzenle> {
  final _ad = TextEditingController(text: depo.ad);
  final _kadi = TextEditingController(text: ProfilVeri.kullaniciAdi);
  final _bio = TextEditingController(text: ProfilVeri.biyografi);
  String? _hata;
  bool _mesgul = false;

  @override
  void dispose() {
    _ad.dispose();
    _kadi.dispose();
    _bio.dispose();
    super.dispose();
  }

  Future<void> _kaydet() async {
    final ad = _ad.text.trim();
    final kadi = _kadi.text.trim().toLowerCase();
    final bio = _bio.text.trim();
    final kural = takmaAdHatasi(ad) ??
        kullaniciAdiHatasi(kadi) ??
        biyografiHatasi(bio);
    if (kural != null) {
      setState(() => _hata = kural);
      return;
    }
    setState(() {
      _mesgul = true;
      _hata = null;
    });
    try {
      final uyari = await Sosyal.profilKaydet(ad, kadi, bio);
      if (!mounted) return;
      bildir(context, uyari ?? 'Kaydedildi.');
      Navigator.pop(context);
    } catch (e) {
      if (mounted) setState(() => _hata = hataYazisi(e));
    } finally {
      if (mounted) setState(() => _mesgul = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Profili düzenle')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          Center(
            child: ListenableBuilder(
              listenable: depo,
              builder: (context, _) => ProfilFoto(
                  ad: depo.ad,
                  foto: ProfilVeri.avatar,
                  cerceve: ProfilVeri.cerceve,
                  boyut: 120),
            ),
          ),
          Center(
            child: TextButton.icon(
              onPressed: () => avatarSec(context),
              icon: const Icon(Icons.photo_camera_outlined),
              label: const Text('Fotoğrafı değiştir'),
            ),
          ),
          TextField(
              controller: _ad,
              maxLength: 30,
              decoration: const InputDecoration(labelText: 'Takma ad')),
          TextField(
              controller: _kadi,
              maxLength: 20,
              autocorrect: false,
              enableSuggestions: false,
              decoration: const InputDecoration(
                  labelText: 'Kullanıcı adı', prefixText: '@')),
          TextField(
              controller: _bio,
              maxLength: 160,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Biyografi')),
          const Text(
              'Bu alanlar ve profil fotoğrafın diğer Kadansas kullanıcılarına görünür.',
              style: TextStyle(color: pIkincil, fontSize: 12)),
          if (_hata != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_hata!, style: const TextStyle(color: kirmizi)),
            ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _mesgul ? null : _kaydet,
            child: Text(_mesgul ? 'Kaydediliyor…' : 'Kaydet'),
          ),
        ]),
      );
}

/// Çerçeve koleksiyonu: seç, önizle, uygula.
class CerceveEkrani extends StatefulWidget {
  const CerceveEkrani({super.key});

  @override
  State<CerceveEkrani> createState() => _CerceveEkraniState();
}

class _CerceveEkraniState extends State<CerceveEkrani> {
  String _secili = ProfilVeri.cerceve;
  double? _toplam;

  // Zaten takılı hediye çerçevesi (eski sürümden Ramazan) açık kalır.
  bool _acik(Cerceve c, double toplam) => c.acik(toplam,
      alindi: depo.oku('hediye_${c.id}') == '1' || ProfilVeri.cerceve == c.id);

  @override
  void initState() {
    super.initState();
    ProfilVeri.surusler().then((l) {
      if (mounted) setState(() => _toplam = Toplam.hesapla(l).mesafe);
    });
  }

  @override
  Widget build(BuildContext context) {
    final toplam = _toplam;
    return Scaffold(
      appBar: AppBar(title: const Text('Profil çerçevesi')),
      body: toplam == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.all(16), children: [
              Center(
                child: ProfilFoto(
                    ad: depo.ad,
                    foto: ProfilVeri.avatar,
                    cerceve: _secili,
                    boyut: 170),
              ),
              const SizedBox(height: 16),
              for (final c in cerceveler)
                PKart(
                  onTap: _acik(c, toplam)
                      ? () => setState(() => _secili = c.id)
                      : null,
                  child: Row(children: [
                    Opacity(
                      opacity: _acik(c, toplam) ? 1 : 0.4,
                      child: ProfilFoto(ad: depo.ad, cerceve: c.id, boyut: 52),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(c.ad,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700)),
                            Text(c.kosul,
                                style: const TextStyle(
                                    color: pIkincil, fontSize: 12)),
                          ]),
                    ),
                    Icon(
                        !_acik(c, toplam)
                            ? Icons.lock_outline
                            : _secili == c.id
                                ? Icons.check_circle
                                : Icons.circle_outlined,
                        color: _secili == c.id ? pAna : pIkincil),
                  ]),
                ),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: () async {
                  final eski = cerceveBul(ProfilVeri.cerceve);
                  if (eski.hediye) await depo.yaz('hediye_${eski.id}', '1');
                  await depo.yaz('profil_cerceve', _secili);
                  unawaited(Sosyal.gorunumuYayinla());
                  if (context.mounted) Navigator.pop(context);
                },
                child: const Text('Uygula'),
              ),
            ]),
    );
  }
}
