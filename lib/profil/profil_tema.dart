import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'hesap.dart';

// Profil ekranı paleti (tasarım gereksinimleri, bölüm 2.1).
const pAna = Color(0xFF345B82),
    pKoyu = Color(0xFF203D58),
    pAcik = Color(0xFFDCE7F2),
    pZemin = Color(0xFFF7F4EC),
    pYuzey = Color(0xFFFFFFFF),
    pMetin = Color(0xFF263747),
    pIkincil = Color(0xFF7D8993),
    pCizgi = Color(0xFFE0E3E5),
    pVurgu = Color(0xFFC6A66A);

ThemeData profilTemasi(ThemeData t) {
  final kose = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
  OutlineInputBorder cerceve(Color c, [double w = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: c, width: w));
  return t.copyWith(
    colorScheme: t.colorScheme.copyWith(
      primary: pAna,
      onPrimary: Colors.white,
      secondaryContainer: pAcik,
      onSecondaryContainer: pMetin,
      surface: pZemin,
      onSurface: pMetin,
    ),
    scaffoldBackgroundColor: pZemin,
    textTheme: t.textTheme.apply(bodyColor: pMetin, displayColor: pMetin),
    appBarTheme: const AppBarTheme(
      backgroundColor: pZemin,
      foregroundColor: pMetin,
      elevation: 0,
      titleTextStyle: TextStyle(
          color: pMetin, fontSize: 20, fontWeight: FontWeight.w700),
    ),
    cardTheme: CardThemeData(
      color: pYuzey,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: const EdgeInsets.symmetric(vertical: 6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: pCizgi),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: pAna,
        foregroundColor: Colors.white,
        minimumSize: const Size(64, 46),
        shape: kose,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: pAna,
        minimumSize: const Size(64, 44),
        side: const BorderSide(color: pCizgi),
        shape: kose,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: pYuzey,
      border: cerceve(pCizgi),
      enabledBorder: cerceve(pCizgi),
      focusedBorder: cerceve(pAna, 2),
    ),
  );
}

/// Profil paletiyle yeni sayfa açar.
Future<T?> profilAc<T>(BuildContext context, Widget sayfa) =>
    Navigator.push<T>(
      context,
      MaterialPageRoute(
        builder: (c) =>
            Theme(data: profilTemasi(Theme.of(c)), child: sayfa),
      ),
    );

class PKart extends StatelessWidget {
  const PKart({super.key, required this.child, this.onTap});
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(padding: const EdgeInsets.all(14), child: child),
        ),
      );
}

class PBaslik extends StatelessWidget {
  const PBaslik(this.ad, {super.key, this.eylem, this.onEylem});
  final String ad;
  final String? eylem;
  final VoidCallback? onEylem;

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(
          child: Text(ad,
              style: const TextStyle(
                  fontSize: 16, fontWeight: FontWeight.w700, color: pMetin)),
        ),
        if (eylem != null)
          TextButton(onPressed: onEylem, child: Text(eylem!)),
      ]);
}

class PBos extends StatelessWidget {
  const PBos(this.yazi, {super.key});
  final String yazi;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Text(yazi, style: const TextStyle(color: pIkincil)),
      );
}

final _fotolar = <String, Uint8List?>{};

// Aynı bayt nesnesi kullanılmazsa Image.memory her karede yeniden çözer.
Uint8List? _fotoCoz(String b64) => b64.isEmpty
    ? null
    : _fotolar.putIfAbsent(b64, () {
        try {
          return base64Decode(b64);
        } catch (_) {
          return null;
        }
      });

/// Profil fotoğrafı ve (varsa) üstündeki çerçeve.
class ProfilFoto extends StatelessWidget {
  const ProfilFoto({
    super.key,
    required this.ad,
    this.foto = '',
    this.cerceve = 'yok',
    this.boyut = 96,
  });

  final String ad, foto, cerceve;
  final double boyut;

  @override
  Widget build(BuildContext context) {
    final c = cerceveBul(cerceve);
    final gorsel = c.gorsel;
    final ic = gorsel == null || c.rozet ? boyut : boyut * 0.76;
    final temiz = ad.trim();
    var harf = temiz.isEmpty ? '?' : String.fromCharCode(temiz.runes.first);
    harf = harf == 'i' ? 'İ' : harf.toUpperCase();
    final Widget yedek = ColoredBox(
      color: pAcik,
      child: Center(
        child: Text(harf,
            style: TextStyle(
                fontSize: ic * 0.42,
                fontWeight: FontWeight.w700,
                color: pAna)),
      ),
    );
    final bayt = _fotoCoz(foto);
    return SizedBox(
      width: boyut,
      height: boyut,
      child: Stack(alignment: Alignment.center, children: [
        ClipOval(
          child: SizedBox(
            width: ic,
            height: ic,
            child: bayt == null
                ? yedek
                : Image.memory(bayt,
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                    errorBuilder: (_, __, ___) => yedek),
          ),
        ),
        if (gorsel != null && !c.rozet)
          Image.asset(gorsel, width: boyut, height: boyut),
        if (gorsel != null && c.rozet)
          Positioned(
              right: 0,
              bottom: 0,
              child: Image.asset(gorsel,
                  width: boyut * 0.4, height: boyut * 0.4)),
      ]),
    );
  }
}

/// Altıgen başarı rozeti. Kazanılmamışsa düşük kontrastlı çizilir.
class Rozet extends StatelessWidget {
  const Rozet(this.basari, {super.key, this.boyut = 58});
  final Basari basari;
  final double boyut;

  @override
  Widget build(BuildContext context) {
    final ikon = switch (basari.ikon) {
      'bisiklet' => Icons.pedal_bike,
      'rota' => Icons.route_outlined,
      'dag' => Icons.terrain_outlined,
      'sure' => Icons.schedule,
      'ozel' => Icons.event_outlined,
      _ => Icons.straighten,
    };
    return Semantics(
      label: '${basari.ad}, ${basari.tamam ? 'kazanıldı' : 'henüz kazanılmadı'}',
      child: SizedBox(
        width: boyut,
        height: boyut,
        child: CustomPaint(
          painter: _Altigen(basari.tamam),
          child: Icon(ikon,
              size: boyut * 0.44,
              color: basari.tamam ? Colors.white : const Color(0xFFA9B1B8)),
        ),
      ),
    );
  }
}

class _Altigen extends CustomPainter {
  const _Altigen(this.tamam);
  final bool tamam;

  @override
  void paint(Canvas canvas, Size size) {
    final m = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 2;
    final yol = Path();
    for (var i = 0; i < 6; i++) {
      final a = -pi / 2 + i * pi / 3;
      final p = m + Offset(cos(a), sin(a)) * r;
      i == 0 ? yol.moveTo(p.dx, p.dy) : yol.lineTo(p.dx, p.dy);
    }
    yol.close();
    canvas.drawPath(
        yol, Paint()..color = tamam ? pKoyu : const Color(0xFFF0F1F2));
    canvas.drawPath(
        yol,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeJoin = StrokeJoin.round
          ..color = tamam ? pVurgu : pCizgi);
  }

  @override
  bool shouldRepaint(_Altigen eski) => eski.tamam != tamam;
}

/// Kayıtlı GPS izinin küçük çizimi (harita karosu indirmez).
class RotaCizimi extends StatelessWidget {
  const RotaCizimi(this.iz, {super.key, this.boyut = 88});
  final List<List<double>> iz;
  final double boyut;

  @override
  Widget build(BuildContext context) => Container(
        width: boyut,
        height: boyut,
        decoration: BoxDecoration(
            color: pAcik, borderRadius: BorderRadius.circular(12)),
        child: iz.length < 2
            ? const Icon(Icons.route_outlined, color: pAna)
            : CustomPaint(painter: _RotaRessami(iz)),
      );
}

class _RotaRessami extends CustomPainter {
  const _RotaRessami(this.iz);
  final List<List<double>> iz;

  @override
  void paint(Canvas canvas, Size size) {
    final k = cos(iz.first[0] * pi / 180);
    final n = [for (final p in iz) Offset(p[1] * k, -p[0])];
    var sol = n.first.dx, sag = sol, ust = n.first.dy, alt = ust;
    for (final p in n) {
      sol = min(sol, p.dx);
      sag = max(sag, p.dx);
      ust = min(ust, p.dy);
      alt = max(alt, p.dy);
    }
    const bosluk = 10.0;
    final genislik = max(sag - sol, 1e-6), yukseklik = max(alt - ust, 1e-6);
    final olcek = min((size.width - 2 * bosluk) / genislik,
        (size.height - 2 * bosluk) / yukseklik);
    final kayma = Offset((size.width - (sag - sol) * olcek) / 2,
        (size.height - (alt - ust) * olcek) / 2);
    Offset yer(Offset p) => (p - Offset(sol, ust)) * olcek + kayma;
    final yol = Path()..moveTo(yer(n.first).dx, yer(n.first).dy);
    for (final p in n.skip(1)) {
      yol.lineTo(yer(p).dx, yer(p).dy);
    }
    canvas.drawPath(
        yol,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = pAna);
    canvas.drawCircle(yer(n.first), 3.5, Paint()..color = pKoyu);
    canvas.drawCircle(yer(n.last), 3.5, Paint()..color = pVurgu);
  }

  @override
  bool shouldRepaint(_RotaRessami eski) => eski.iz != iz;
}

/// Vitrin arka planı: sade dağ ve yol çizimi.
class KapakRessami extends CustomPainter {
  const KapakRessami(this.tur);
  final String tur; // dag | gece | sade

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final gece = tur == 'gece';
    canvas.drawRect(Offset.zero & size,
        Paint()..color = gece ? const Color(0xFF14273A) : pKoyu);
    if (tur != 'sade') {
      void sirt(List<double> y, Color renk) {
        final yol = Path()..moveTo(0, h);
        for (var i = 0; i < y.length; i++) {
          yol.lineTo(w * i / (y.length - 1), h * y[i]);
        }
        yol
          ..lineTo(w, h)
          ..close();
        canvas.drawPath(yol, Paint()..color = renk);
      }

      sirt(const [.62, .40, .55, .30, .50, .42, .58],
          gece ? const Color(0xFF1C344C) : const Color(0xFF2C4F70));
      sirt(const [.70, .64, .72, .58, .68, .56, .66],
          gece ? const Color(0xFF10202F) : const Color(0xFF1A334A));
      canvas.drawRect(Rect.fromLTRB(0, h * .80, w, h),
          Paint()..color = const Color(0xFF34495C));
      final cizgi = Paint()
        ..color = const Color(0x66FFFFFF)
        ..strokeWidth = 2;
      for (var x = 8.0; x < w; x += 36) {
        canvas.drawLine(Offset(x, h * .92), Offset(x + 16, h * .92), cizgi);
      }
    }
    // Koyu kadrolu bisikletler de seçilsin diye arkasına hafif ışık.
    final alan = Rect.fromCenter(
        center: Offset(w / 2, h * .52), width: w * .95, height: h * .85);
    canvas.drawOval(
      alan,
      Paint()
        ..shader = const RadialGradient(
                colors: [Color(0x55DCE7F2), Color(0x00DCE7F2)])
            .createShader(alan),
    );
  }

  @override
  bool shouldRepaint(KapakRessami eski) => eski.tur != tur;
}
