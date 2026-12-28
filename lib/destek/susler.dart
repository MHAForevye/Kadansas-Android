/// Hediyelerin uygulama ekranlarındaki görünümü. Hiçbiri veriye veya işleve dokunmaz.
library;

import 'dart:io';

import 'package:flutter/material.dart';

import '../core/depo.dart';
import '../core/tema.dart';
import 'model.dart';
import 'servis.dart';

ImageProvider hediyeResmi(String gorsel) => gorsel.startsWith('asset:')
    ? AssetImage('assets/hediyeler/${gorsel.substring(6)}.png') as ImageProvider
    : NetworkImage(gorsel);

class HediyeGorsel extends StatelessWidget {
  const HediyeGorsel(this.gorsel, {super.key, this.width, this.height, this.fit = BoxFit.contain});
  final String gorsel;
  final double? width, height;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) => Image(
        image: hediyeResmi(gorsel),
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (_, __, ___) => SizedBox(
            width: width, height: height, child: const Icon(Icons.card_giftcard, color: gri)),
      );
}

String basHarfler(String ad) {
  final p = ad.trim().split(RegExp(r'\s+')).where((s) => s.isNotEmpty).take(2);
  return p.map((s) => String.fromCharCode(s.runes.first)).join().toUpperCase();
}

class ProfilResmi extends StatelessWidget {
  const ProfilResmi({super.key, required this.ad, required this.susler, this.foto, this.boyut = 84});
  final String ad;
  final List<Hediye> susler;
  final String? foto;
  final double boyut;

  @override
  Widget build(BuildContext context) {
    final cerceve = etkinOlan(susler, 'profile_frame');
    final yol = foto;
    final File? dosya = yol != null && File(yol).existsSync() ? File(yol) : null;
    return SizedBox.square(
      dimension: boyut,
      child: Stack(alignment: Alignment.center, children: [
        CircleAvatar(
          radius: boyut * .37,
          backgroundColor: lavanta,
          backgroundImage: dosya == null ? null : FileImage(dosya),
          child: dosya != null
              ? null
              : Text(basHarfler(ad),
                  style: TextStyle(color: asfalt, fontWeight: FontWeight.w800, fontSize: boyut * .24)),
        ),
        if (cerceve != null) HediyeGorsel(cerceve.gorsel, width: boyut, height: boyut),
      ]),
    );
  }
}

class Unvan extends StatelessWidget {
  const Unvan(this.hediye, {super.key});
  final Hediye hediye;

  @override
  Widget build(BuildContext context) => Container(
        width: 168,
        height: 42,
        alignment: Alignment.center,
        decoration: BoxDecoration(image: DecorationImage(image: hediyeResmi(hediye.gorsel), fit: BoxFit.contain)),
        child: Text(hediye.ad,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: Color(hediye.yaziRengi), fontWeight: FontWeight.w800, fontSize: 12.5)),
      );
}

/// İsmin yanındaki işaret; büyük paketin amblemi baş harflerle çizilir.
class Imza extends StatelessWidget {
  const Imza(this.hediye, this.ad, {super.key, this.boyut = 30});
  final Hediye hediye;
  final String ad;
  final double boyut;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: boyut,
        child: Stack(alignment: Alignment.center, children: [
          HediyeGorsel(hediye.gorsel, width: boyut, height: boyut),
          if (hediye.katman == 'large')
            Text(basHarfler(ad),
                style: TextStyle(color: Color(hediye.yaziRengi), fontWeight: FontWeight.w900, fontSize: boyut * .3)),
        ]),
      );
}

class ProfilKarti extends StatelessWidget {
  const ProfilKarti({super.key, required this.ad, required this.susler, this.foto, this.resmeDokun});
  final String ad;
  final List<Hediye> susler;
  final String? foto;
  final VoidCallback? resmeDokun;

  @override
  Widget build(BuildContext context) {
    final tema = etkinOlan(susler, 'profile_card_theme');
    final banner = etkinOlan(susler, 'profile_banner');
    final plaka = etkinOlan(susler, 'profile_plate');
    final unvan = etkinOlan(susler, 'profile_title');
    final imza = etkinOlan(susler, 'profile_signature');
    final vitrin = etkinOlan(susler, 'collection_display');
    final rozetler = susler.where((h) => h.etkin && h.kategori == 'profile_badge').take(3).toList();
    final sergi = susler.where((h) => h.vitrinde).take(6).toList();
    final renk = tema == null ? asfalt : Color(tema.yaziRengi);

    Widget isim = Text(ad,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
            color: plaka == null ? renk : Color(plaka.yaziRengi), fontSize: 19, fontWeight: FontWeight.w800));
    if (plaka != null) {
      isim = Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        alignment: Alignment.center,
        decoration: BoxDecoration(image: DecorationImage(image: hediyeResmi(plaka.gorsel), fit: BoxFit.fill)),
        child: isim,
      );
    }

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: beyaz,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: asfalt, width: 1.6),
        image: tema == null ? null : DecorationImage(image: hediyeResmi(tema.gorsel), fit: BoxFit.cover),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (banner != null) HediyeGorsel(banner.gorsel, height: 96, fit: BoxFit.cover),
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            InkWell(
                onTap: resmeDokun,
                customBorder: const CircleBorder(),
                child: ProfilResmi(ad: ad, susler: susler, foto: foto)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Flexible(child: isim),
                  if (imza != null) ...[const SizedBox(width: 6), Imza(imza, ad)],
                ]),
                if (unvan != null) Unvan(unvan),
                if (rozetler.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Wrap(spacing: 6, children: [
                      for (final r in rozetler)
                        Tooltip(message: r.ad, child: HediyeGorsel(r.gorsel, width: 36, height: 36)),
                    ]),
                  ),
              ]),
            ),
          ]),
        ),
        if (vitrin != null && sergi.isNotEmpty)
          Container(
            height: 110,
            alignment: Alignment.center,
            decoration: BoxDecoration(image: DecorationImage(image: hediyeResmi(vitrin.gorsel), fit: BoxFit.cover)),
            child: Wrap(spacing: 8, children: [
              for (final h in sergi)
                Tooltip(message: h.ad, child: HediyeGorsel(h.gorsel, width: 46, height: 46)),
            ]),
          ),
      ]),
    );
  }
}

/// Albüm kapağı / grup kapağı şeridi; etkin hediye yoksa hiç yer kaplamaz.
class KapakSeridi extends StatelessWidget {
  const KapakSeridi(this.kategori, {super.key, this.yazi = '', this.yukseklik = 110});
  final String kategori, yazi;
  final double yukseklik;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: destek,
        builder: (context, _) {
          final h = destek.etkin(kategori);
          if (h == null) return const SizedBox.shrink();
          return Container(
            height: yukseklik,
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(12),
            alignment: Alignment.bottomLeft,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              image: DecorationImage(image: hediyeResmi(h.gorsel), fit: BoxFit.cover),
            ),
            child: Text(yazi,
                style: TextStyle(color: Color(h.yaziRengi), fontSize: 18, fontWeight: FontWeight.w800)),
          );
        },
      );
}

class GrupAmblemi extends StatelessWidget {
  const GrupAmblemi({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: destek,
        builder: (context, _) {
          final h = destek.etkin('group_emblem');
          return h == null ? const SizedBox.shrink() : HediyeGorsel(h.gorsel, width: 52, height: 52);
        },
      );
}

/// Sürüş özeti sayılarını temalı kartın içine koyar; sayılar aynen kalır.
class OzetKarti extends StatelessWidget {
  const OzetKarti({super.key, required this.yazi});
  final String yazi;

  @override
  Widget build(BuildContext context) {
    final h = destek.etkin('ride_summary_theme');
    final metin = Text(yazi,
        textAlign: h == null ? TextAlign.start : TextAlign.center,
        style: TextStyle(
            fontSize: 20, fontWeight: h == null ? FontWeight.w600 : FontWeight.w800,
            color: h == null ? null : Color(h.yaziRengi)));
    if (h == null) return metin;
    return AspectRatio(
      aspectRatio: 9 / 5,
      child: Container(
        padding: const EdgeInsets.all(16),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: asfalt, width: 1.6),
          image: DecorationImage(image: hediyeResmi(h.gorsel), fit: BoxFit.cover),
        ),
        child: metin,
      ),
    );
  }
}

/// Akıştaki yazar satırında unvan ve işaret; dokununca profil kartı açılır.
class YazarSuslari extends StatelessWidget {
  const YazarSuslari({super.key, required this.kimlik, required this.ad});
  final String kimlik, ad;

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Hediye>>(
        future: destek.kisiSusleri(kimlik),
        builder: (context, s) {
          final l = s.data ?? const <Hediye>[];
          if (l.isEmpty) return const SizedBox.shrink();
          final unvan = etkinOlan(l, 'profile_title');
          final imza = etkinOlan(l, 'profile_signature');
          return InkWell(
            onTap: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              builder: (_) => SafeArea(
                child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16), child: ProfilKarti(ad: ad, susler: l)),
              ),
            ),
            child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 6, children: [
              ProfilResmi(ad: ad, susler: l, boyut: 34),
              if (imza != null) Imza(imza, ad, boyut: 24),
              if (unvan != null) Unvan(unvan),
            ]),
          );
        },
      );
}

String get profilAdi => depo.ad;
String? get profilFotosu => depo.oku('profil_foto');
