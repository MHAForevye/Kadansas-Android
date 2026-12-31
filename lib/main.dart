import 'package:flutter/material.dart';
import 'package:maplibre_gl/maplibre_gl.dart' show MapLibreMap;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'album/akis.dart';
import 'album/album.dart';
import 'core/depo.dart';
import 'core/kadansas_ui.dart';
import 'core/tema.dart';
import 'core/yerel.dart';
import 'group/grup.dart';
import 'map/harita_ekrani.dart';
import 'profil/bildirimler.dart';
import 'profil/profil.dart';
import 'profil/tanitim.dart';
import 'ride/surus_ekrani.dart';
import 'routing/model.dart';
import 'ride/sur_sekmesi.dart';
import 'data/sunucu.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Android: harita arka plandan/sekmeden dönünce gri-siyah kalmasın diye
  // TextureView kullanılır (flutter-maplibre-gl #1228). İlk haritadan önce ayarlanmalı.
  MapLibreMap.useHybridComposition = true;
  await depo.yukle();
  final supabaseUrl = const String.fromEnvironment('SUPABASE_URL');
  final supabaseKey = const String.fromEnvironment('SUPABASE_ANON_KEY');
  if (supabaseUrl.isNotEmpty && supabaseKey.isNotEmpty) {
    try {
      await Supabase.initialize(url: supabaseUrl, publishableKey: supabaseKey);
      sunucu.authSdkDurumunuKaydet(hazir: true);
      Supabase.instance.client.auth.onAuthStateChange.listen((data) async {
        final session = data.session;
        if (session == null) return;
        try { await sunucu.disOturumuKaydet(session); } catch (_) {
          // UID uyuşmazlığında mevcut REST hesabı değiştirilmez.
        }
      });
      try { await sunucu.googleOturumunuEsitle(); } catch (_) {}
    } catch (e) {
      sunucu.authSdkDurumunuKaydet(hazir: false, hata: e);
      // Supabase SDK başlatılamazsa yerel uygulama açılır; Profil hatayı gösterir.
    }
  }
  bekleyenKonumSil(); // beklemeden
  runApp(const Uygulama());
}

class Uygulama extends StatelessWidget {
  const Uygulama({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Kadansas',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(
            seedColor: mavi,
            surface: kagit,
            brightness: Brightness.light,
          ).copyWith(
            primary: mavi,
            onPrimary: Colors.white,
            secondary: amber,
            onSecondary: asfalt,
            surface: kagit,
            onSurface: asfalt,
            error: kirmizi,
          ),
          scaffoldBackgroundColor: kagit,
          appBarTheme: const AppBarTheme(
            backgroundColor: kagit,
            foregroundColor: asfalt,
            elevation: 0,
            centerTitle: false,
            titleTextStyle: TextStyle(
              color: asfalt,
              fontSize: 21,
              fontWeight: FontWeight.w800,
            ),
          ),
          cardTheme: CardThemeData(
            color: beyaz,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            margin: const EdgeInsets.symmetric(vertical: 6),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: const BorderSide(color: asfalt, width: 1.35),
            ),
          ),
          navigationBarTheme: NavigationBarThemeData(
            backgroundColor: beyaz,
            surfaceTintColor: Colors.transparent,
            indicatorColor: const Color(0xFFDCE8F6),
            height: 72,
            labelTextStyle: const WidgetStatePropertyAll(
              TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: asfalt),
            ),
          ),
          filledButtonTheme: FilledButtonThemeData(
            style: FilledButton.styleFrom(
              backgroundColor: mavi,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(50),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(26),
                side: const BorderSide(color: asfalt, width: 1.5),
              ),
            ),
          ),
          outlinedButtonTheme: OutlinedButtonThemeData(
            style: OutlinedButton.styleFrom(
              foregroundColor: asfalt,
              side: const BorderSide(color: asfalt, width: 1.4),
              backgroundColor: amber,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
              textStyle: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          inputDecorationTheme: InputDecorationTheme(
            filled: true,
            fillColor: beyaz,
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: asfalt, width: 1.35),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: asfalt, width: 1.2),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: mavi, width: 2.2),
            ),
          ),
          dividerTheme: DividerThemeData(color: asfalt.withOpacity(.15)),
          snackBarTheme: SnackBarThemeData(
            backgroundColor: maviKoyu,
            contentTextStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            behavior: SnackBarBehavior.floating,
          ),
        ),
        home: depo.tanitimBitti ? const Ana() : const Tanitim(),
      );
}

class Ana extends StatefulWidget {
  const Ana({super.key});
  @override
  State<Ana> createState() => _AnaState();
}

class _AnaState extends State<Ana> {
  int secili = 0;
  bool _mesgul = false;
  String? _ertelenen; // hazırlık ekranından "Geri" ile bırakılan yarım sürüş
  late final AppLifecycleListener _yasam;

  /// Widget veya bildirim tıklamasını uygulama içindeki hedefe yönlendirir.
  String _yarimKimligi(Map<String, dynamic> v) =>
      '${v['surus_id'] ?? v['baslangic']}';

  Future<void> _widgetAc() async {
    if (_mesgul) return;
    _mesgul = true;
    try {
      final ac = await yerel('ac');
      final yarim = await depo.aktifSurusOku();
      if (!mounted) return;
      if (yarim != null &&
          !SurusEkrani.acik &&
          (ac == 'sur' || _yarimKimligi(yarim) != _ertelenen)) {
        await _yarimSurusuSor();
      } else if (ac == 'sur' && !SurusEkrani.ekranda) {
        Navigator.push(context, MaterialPageRoute(builder: (_) => const SurusEkrani()));
      } else if (ac == 'istatistik') {
        setState(() => secili = 2);
      } else if (ac == 'hedef') {
        Navigator.push(context, MaterialPageRoute(builder: (_) => const Bildirimler()));
      }
    } finally {
      _mesgul = false;
    }
  }

  /// Yılbaşında ve Ramazanda ücretsiz hediye; bir kez verilir, kalıcıdır.
  Future<void> _hediyeVer() async {
    final gun = await yerel('ozelGun'); // 'yilbasi', 'ramazan' ya da ''
    if (gun == null || gun.isEmpty || depo.oku('hediye_$gun') == '1') return;
    // Sürüş sırasında araya girme; sonraki açılışta verilir.
    if (!mounted || aktifSurus.value != null || SurusEkrani.ekranda) return;
    await depo.yaz('hediye_$gun', '1');
    if (!mounted) return;
    await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
              title: Text(gun == 'yilbasi'
                  ? 'Mutlu yıllar! Hediyen hazır'
                  : 'Hayırlı Ramazanlar! Hediyen hazır'),
              content: Text(
                  '${gun == 'yilbasi' ? 'Yılbaşı rozeti' : 'Ramazan çerçevesi'} artık senin. '
                  'Profil > Profil çerçevesi bölümünden takabilirsin.'),
              actions: [
                FilledButton(
                    onPressed: () => Navigator.pop(c),
                    child: const Text('Tamam')),
              ],
            ));
  }

  @override
  void dispose() {
    _yasam.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    // Widget/bildirim hedefi ve yarım sürüş durumu yenilenir.
    _yasam = AppLifecycleListener(onResume: () async {
      await _widgetAc();
      await _hediyeVer();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await yerel('yenile');
      await _widgetAc();
      await _hediyeVer();
      if (sunucu.hazir && sunucu.hesapEpostasi != null &&
          depo.oku('yenileme') != null) {
        try { await sunucu.surusYedekleriniEsitle(); } catch (_) {}
      }
    });
  }

  /// Yarım sürüş hiçbir zaman sorulmadan silinmez.
  Future<void> _yarimSurusuSor() async {
    final data = await depo.aktifSurusOku();
    if (!mounted || data == null) return;
    final bas = DateTime.tryParse('${data['baslangic'] ?? ''}');
    if (bas == null) {
      await depo.aktifSurusSil(); // okunamayan yedek
      return;
    }
    final eski = DateTime.now().difference(bas).inHours > 24;
    final secim = await showDialog<String>(
        context: context,
        barrierDismissible: false,
        builder: (c) => PopScope(
              canPop: false, // geri tuşu "Sil" sayılmasın
              child: AlertDialog(
                title: const Text('Yarım kalan sürüş bulundu'),
                content: Text(eski
                    ? 'Bir günden eski bir sürüş kapanmamış. Geçmişe kaydedilsin mi?'
                    : 'Son kaydedilen GPS izinden devam edilsin mi?'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(c, 'sil'),
                      child: const Text('Sil')),
                  TextButton(
                      onPressed: () => Navigator.pop(c, 'kaydet'),
                      child: const Text('Bitir ve kaydet')),
                  if (!eski)
                    FilledButton(
                        onPressed: () => Navigator.pop(c, 'devam'),
                        child: const Text('Devam et')),
                ],
              ),
            ));
    if (!mounted) return;
    if (secim == 'devam') {
      Rota? route;
      try {
        final routeData = data['rota'];
        route = routeData is Map ? Rota.fromJson(routeData) : null;
      } catch (_) {} // bozuk rota sürüşü engellemesin
      _ertelenen = _yarimKimligi(data);
      // Beklenmez: yoksa sürüş ekranı açıkken widget dokunuşları yok sayılır.
      Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => SurusEkrani(rota: route, devam: data)));
    } else if (secim == 'kaydet') {
      final kaydedildi = await depo.yarimSurusuArsivle();
      if (mounted) {
        bildir(
            context,
            kaydedildi
                ? 'Sürüş geçmişe kaydedildi.'
                : 'Kayda değer yol olmadığı için sürüş silindi.');
        setState(() {});
      }
    } else if (secim == 'sil') {
      await depo.aktifSurusSil();
    }
  }

  static const sekmeler = [
    ('Harita', 'map'),
    ('Akış', 'friends'),
    ('SÜR', 'bicycle'),
    ('Albüm', 'album'),
    ('Profil', 'settings'),
  ];
  List<Widget> get sayfalar => [
        HaritaEkrani(gorunur: secili == 0),
        const AkisSekmesi(),
        const SurSekmesi(),
        const AlbumSekmesi(),
        const ProfilSekmesi(),
      ];

  /// Sürüş sürerken alt menünün üstünde görünen dönüş düğmesi.
  Widget _surusSeridi() => ValueListenableBuilder(
        valueListenable: aktifSurus,
        builder: (_, m, __) => m == null
            ? const SizedBox.shrink()
            : ListenableBuilder(
                listenable: m,
                builder: (context, __) => Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: FilledButton.icon(
                    icon: const Icon(Icons.pedal_bike),
                    label: Text(
                        '${m.duraklatildi ? 'Mola' : 'Sürüş sürüyor'} · ${mesafeYazisi(m.gidilen)} · Dön'),
                    onPressed: () {
                      if (SurusEkrani.ekranda) return;
                      Navigator.push(context,
                          MaterialPageRoute(builder: (_) => const SurusEkrani()));
                    },
                  ),
                ),
              ),
      );

  // Sürüş sürerken geri tuşu uygulamayı kapatmaz, arka plana alır.
  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: aktifSurus,
        builder: (_, m, child) => PopScope(
          canPop: m == null,
          onPopInvokedWithResult: (cikti, _) {
            if (!cikti) yerel('arkaPlan');
          },
          child: child!,
        ),
        child: _iskelet(),
      );

  Widget _iskelet() => Scaffold(
        body: SafeArea(
          child: Column(children: [
            Expanded(
              // Sekme geçişlerinde harita durumu korunur.
              key: const ValueKey('sayfalar'),
              child: IndexedStack(index: secili, children: [
                for (var i = 0; i < sayfalar.length; i++)
                  i == 0 || i == secili ? sayfalar[i] : const SizedBox.shrink(),
              ]),
            ),
          ]),
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
            child: Center(
              // Bu olmazsa Center tüm ekran yüksekliğini kaplar ve
              // sayfalara (haritaya) hiç yer kalmaz.
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  _surusSeridi(),
                  Container(
                  decoration: BoxDecoration(
                    color: beyaz,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: asfalt, width: 1.8),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x1F171717),
                        offset: Offset(0, 4),
                        blurRadius: 0,
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(22),
                    child: NavigationBar(
                      selectedIndex: secili,
                      onDestinationSelected: (i) {
                        setState(() => secili = i);
                      },
                      destinations: [
                        for (final s in sekmeler)
                          NavigationDestination(
                            icon: KadansasIcon(s.$2, size: 25),
                            selectedIcon: KadansasIcon(s.$2, size: 29),
                            label: s.$1,
                          ),
                      ],
                    ),
                  ),
                ),
                ]),
              ),
            ),
          ),
        ),
      );
}
