import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

import '../core/depo.dart';
import '../core/geo.dart';
import '../core/tema.dart';
import '../core/yerel.dart';
import '../crossings/gecit.dart';
import '../data/edge_grup.dart';
import '../data/sunucu.dart';
import '../group/grup.dart';
import '../privacy/gizlilik.dart';
import '../routing/brouter.dart';
import '../routing/model.dart';
import '../routing/planla.dart';
import 'analiz.dart';
import 'konum.dart';
import 'ses.dart';

const _sapmaEsigi = 35.0; // metre
const _varisMetni = {
  'su': 'Su noktasına geldin.',
  'tamir': 'Tamir noktasına geldin.',
  'mola': 'Mola yerine geldin.',
  'manzara': 'Manzara noktasına geldin.',
  'kullanici': 'Noktana geldin.',
};

/// Sürüş sırasında GPS, sesli yönlendirme, sapma ve grup işleri.
class SurusMotoru extends ChangeNotifier {
  SurusMotoru(Rota? ilkRota, {Map<String, dynamic>? devam})
      : baslangic = DateTime.tryParse('${devam?['baslangic'] ?? ''}') ?? DateTime.now(),
        kayitId = (devam?['surus_id'] as String?) ?? yeniKimlik(),
        _devamEdiyor = devam != null {
    if (ilkRota != null) _rotaKoy(ilkRota);
    if (devam != null) {
      gidilen = (devam['mesafe'] as num?)?.toDouble() ?? 0;
      _duraklananMs = (devam['duraklanan_ms'] as num?)?.toInt() ?? 0;
      duraklatildi = devam['duraklatildi'] == true;
      _kapaliMs = (devam['kapali_ms'] as num?)?.toInt() ?? 0;
      _sonKayit = DateTime.tryParse('${devam['son_kayit'] ?? ''}');
      if (duraklatildi) {
        _duraklamaBasladi = DateTime.tryParse('${devam['duraklatma_basladi'] ?? ''}') ?? DateTime.now();
      }
      final points = (devam['iz'] as List? ?? []);
      iz.addAll(points.map((p) => llOku(p)));
      try {
        ornekler.addAll(Ornek.liste(devam['ornekler']));
      } catch (_) {
        ornekler.clear(); // bozuk analiz verisi sürüşü engellemesin
      }
      _kopuk = ornekler.isNotEmpty;
      if (iz.isNotEmpty) _atla = 2;
    }
  }

  Rota? rota;
  int surum = 0; // rota her değiştiğinde artar, harita yeniden çizilir
  Position? konum;
  final List<LatLng> iz = [];
  final List<Ornek> ornekler = [];
  bool _kopuk = false;
  SurusAnalizi? _analiz;
  int _analizBoyu = -1;
  final Ses ses = Ses();
  DateTime baslangic;
  final String kayitId;
  bool duraklatildi = false;
  DateTime? _duraklamaBasladi;
  int _duraklananMs = 0;
  DateTime _sonYedek = DateTime(2000);
  // Uygulamanın kapalı kaldığı süre: ne sürüş süresine ne molaya sayılır.
  int _kapaliMs = 0;
  final bool _devamEdiyor;
  DateTime? _sonKayit; // yarım sürüşün son yedeği; başlayınca sıfırlanır

  Duration get gecenSure {
    final simdi = DateTime.now();
    var ms = simdi.difference(baslangic).inMilliseconds - molaSuresi.inMilliseconds - _kapaliMs;
    if (!duraklatildi && _sonKayit != null) {
      ms -= simdi.difference(_sonKayit!).inMilliseconds;
    }
    return Duration(milliseconds: max(0, ms));
  }

  // Aradan (mola, kapanma) sonraki ilk iki iyi ölçümde mesafe eklenmez.
  // İlki telefonun eski konumu olabildiği için atılır, ikincisi yeni başlangıçtır.
  int _atla = 0;

  /// Yalnızca yaklaşık konum izni varken mesafe ölçülemez.
  bool yaklasik = false;
  /// Ölçümler mesafeye sayılamayacak kadar kaba ise açıklaması.
  String? gpsUyarisi;
  bool _basladi = false, _baslatiliyor = false;
  bool get basladi => _basladi;
  double gidilen = 0, kalan = 0;

  Duration get molaSuresi => Duration(
      milliseconds: _duraklananMs +
          (duraklatildi && _duraklamaBasladi != null
              ? DateTime.now().difference(_duraklamaBasladi!).inMilliseconds
              : 0));

  /// Yeni ölçüm gelmedikçe yeniden hesaplanmaz.
  SurusAnalizi get analiz {
    if (_analiz == null || _analizBoyu != ornekler.length) {
      _analizBoyu = ornekler.length;
      _analiz = SurusAnalizi.hesapla(ornekler);
    }
    return _analiz!;
  }

  Talimat? siradaki, sonraki;
  double siradakiUzaklik = 0, sonrakiAralik = 0;
  String? durum;
  bool vardi = false;
  bool kopruSorusu = false;

  List<Uye> uyeler = [];
  List<SunucuGecit> gecitler = [];
  SunucuGecit? soru;
  DateTime? evIzniBitis; // ev bölgesinde konum gönderme onayı

  int _parca = 0, _sapma = 0;
  bool _katildi = false, _yenileniyor = false, _kapandi = false;
  bool _kopruOnayi = false, _grupMesgul = false;
  bool _grupAkisiAktif = false;
  String? _grupAktifId;
  StreamSubscription<List<Uye>>? _grupCanliAbone;
  DateTime _sonYenileme = DateTime(2000),
      _sonUyari = DateTime(2000),
      _sonGonderim = DateTime(2000),
      _sonCekim = DateTime(2000);
  List<int> _hedefSirasi = [];
  List<Nokta> _noktalar = [];
  final _uzakSoylendi = <int>{}, _yakinSoylendi = <int>{};
  final _varilan = <String>{}, _sorulanGecit = <String>{};
  final _kopmaBasi = <String, DateTime>{};
  final _kopmaSoylendi = <String>{};
  StreamSubscription<Position>? _abone;
  Timer? _zamanlayici, _yedekZamanlayici;
  Future<void> _yedekZinciri = Future<void>.value();

  @override
  void notifyListeners() {
    if (!_kapandi) super.notifyListeners();
  }

  Future<void> basla() async {
    if (_basladi || _baslatiliyor) return;
    _baslatiliyor = true;
    try {
      await _basla();
    } finally {
      _baslatiliyor = false;
    }
  }

  Future<void> _basla() async {
    await konumIzni();
    if (_kapandi) return;
    yaklasik = await yaklasikKonumMu();
    if (yaklasik) {
      // Android, kesin konuma yükseltme penceresini yeniden gösterebilir.
      try {
        await Geolocator.requestPermission();
      } catch (_) {}
      yaklasik = await yaklasikKonumMu();
    }
    // Yeni bir sürüş, yarım kalmış eskisinin üstüne yazmasın.
    if (!_devamEdiyor) await depo.yarimSurusuArsivle();
    // Android 13+: sürüş bildirimi görünsün.
    await yerel('bildirimIzni')
        .timeout(const Duration(seconds: 60), onTimeout: () => null);
    if (_kapandi) return;
    // Harita önizlemesi açıkken arka plan servisi başlayamaz.
    await onizlemeDurdur();
    if (_kapandi) return;
    if (_sonKayit != null && !duraklatildi) {
      _kapaliMs += max(0, DateTime.now().difference(_sonKayit!).inMilliseconds);
    }
    _sonKayit = null;
    _basladi = true;
    _noktalar = depo.noktalar;
    if (!duraklatildi) _dinle();
    _yedekZamanlayici?.cancel();
    _yedekZamanlayici = Timer.periodic(const Duration(seconds: 10), (_) {
      _grupDurumuBak();
      _yedekle(force: true);
    });
    if (!duraklatildi) _grupZamanlayiciKur();
    if (!duraklatildi) ses.soyle('Sürüş başladı.');
    notifyListeners();
    await _yedekle(force: true);
  }

  void _dinle() {
    _abone = konumAkisi().listen(_yeniKonum, onError: (_) {
      durum = 'Konum alınamıyor';
      notifyListeners();
    });
  }

  void _grupZamanlayiciKur() {
    _zamanlayici?.cancel();
    _zamanlayici = null;
    _grupCanliAbone?.cancel();
    _grupCanliAbone = null;
    _grupAkisiAktif = false;
    final id = depo.oku('grup_id');
    _grupAktifId = id;
    if (id != null && sunucu.hazir) {
      // Cloudflare WebSocket konumları sunucu tarafından yayınlar; böylece
      // her 9,5 saniyede bir Supabase grup üyesi sorgusu gerekmez.
      if (cloudflareGrup.hazir) {
        _grupCanliAbone = grupCanliBaglan(id, durum: (aktif) {
          _grupAkisiAktif = aktif;
          if (!aktif) _sonCekim = DateTime(2000);
        }).listen((yeni) {
          uyeler = yeni;
          final p = konum;
          if (p != null) _kopmaKontrol(konumdan(p), DateTime.now());
          notifyListeners();
        }, onError: (_) {
          _grupAkisiAktif = false;
          _sonCekim = DateTime(2000);
        });
      }
      _zamanlayici = Timer.periodic(const Duration(seconds: 5), (_) => _grupTuru());
    }
  }

  /// Sürüş sırasında gruba katılma ya da gruptan ayrılma da geçerli olsun.
  void _grupDurumuBak() {
    if (_kapandi) return;
    final id = depo.oku('grup_id');
    if (id != null) {
      if (!duraklatildi && (_zamanlayici == null || _grupAktifId != id)) {
        _grupZamanlayiciKur();
      }
    } else if (_zamanlayici != null || _grupCanliAbone != null || uyeler.isNotEmpty) {
      _zamanlayici?.cancel();
      _zamanlayici = null;
      _grupCanliAbone?.cancel();
      _grupCanliAbone = null;
      _grupAktifId = null;
      _grupAkisiAktif = false;
      uyeler = [];
      _kopmaBasi.clear();
      _kopmaSoylendi.clear();
      surum++;
      notifyListeners();
    }
  }

  /// Ayarlardan dönünce: kesin konum izni verildiyse akışı yeniden kur.
  Future<void> dogrulukBak() async {
    if (!_basladi || _kapandi) return;
    final yeni = await yaklasikKonumMu();
    if (yeni == yaklasik) return;
    yaklasik = yeni;
    if (!yeni) {
      gpsUyarisi = null;
      if (!duraklatildi) {
        await _abone?.cancel();
        if (_kapandi || duraklatildi) return;
        _dinle();
      }
    }
    notifyListeners();
  }

  Future<void> duraklat() async {
    if (duraklatildi || _kapandi) return;
    duraklatildi = true; _duraklamaBasladi = DateTime.now();
    await _abone?.cancel(); _abone = null;
    _zamanlayici?.cancel(); _zamanlayici = null;
    await _grupCanliAbone?.cancel();
    _grupCanliAbone = null;
    _grupAkisiAktif = false;
    // Ağ yavaşsa bile mola ekranda hemen görünsün.
    notifyListeners();
    // Molada son GPS noktasını grupta canlıymış gibi göstermeye devam etme.
    final grupId = depo.oku('grup_id');
    if (grupId != null && sunucu.hazir) {
      try {
        await konumSil(grupId);
        await depo.yaz('konum_silinecek', null);
      } catch (_) {
        await depo.yaz('konum_silinecek', grupId);
      }
    }
    ses.sus(); notifyListeners(); await _yedekle(force: true);
  }

  Future<void> devamEt() async {
    if (!duraklatildi || _kapandi) return;
    if (_duraklamaBasladi != null) _duraklananMs += DateTime.now().difference(_duraklamaBasladi!).inMilliseconds;
    _duraklamaBasladi = null; duraklatildi = false;
    _kopuk = true;
    if (iz.isNotEmpty) _atla = 2;
    _dinle();
    _grupZamanlayiciKur();
    notifyListeners(); await _yedekle(force: true);
  }

  Future<void> _yedekle({bool force = false}) async {
    if (_kapandi) return;
    final simdi = DateTime.now();
    if (!force && simdi.difference(_sonYedek).inSeconds < 10) return;
    _sonYedek = simdi;
    final snapshot = <String, dynamic>{
      'surum': 1, 'surus_id': kayitId, 'baslangic': baslangic.toIso8601String(),
      'mesafe': gidilen, 'iz': iz.map(llJson).toList(),
      'ornekler': [for (final o in ornekler) o.toJson()],
      'rota': rota?.toJson(), 'duraklatildi': duraklatildi,
      'duraklanan_ms': _duraklananMs,
      'kapali_ms': _kapaliMs,
      'son_kayit': simdi.toIso8601String(),
      'duraklatma_basladi': _duraklamaBasladi?.toIso8601String(),
    };
    // Aynı geçici dosyaya çakışan yazımları sıraya al.
    _yedekZinciri = _yedekZinciri.then((_) async {
      try { await depo.aktifSurusYaz(snapshot); }
      catch (_) { durum = 'Sürüş yedeği yazılamadı'; }
    });
    await _yedekZinciri;
  }

  void _rotaKoy(Rota r) {
    rota = r;
    surum++;
    _parca = 0;
    _sapma = 0;
    vardi = false;
    durum = null;
    siradaki = null;
    sonraki = null;
    kalan = r.uzunluk;
    _uzakSoylendi.clear();
    _yakinSoylendi.clear();
    _hedefSirasi = [for (final h in r.hedefler) enYakin(h, r.cizgi).parca];
  }

  void _yeniKonum(Position p) {
    if (duraklatildi || _kapandi) return;
    final ilk = konum == null;
    konum = p;
    final ben = konumdan(p);
    final iyi = p.accuracy <= 25;
    gpsUyarisi = iyi
        ? null
        : yaklasik
            ? 'Yalnızca yaklaşık konum izni var: mesafe kaydedilmiyor'
            : 'GPS zayıf: mesafe şu an sayılmıyor';
    var say = iyi;
    if (iyi && _atla > 0) {
      _atla--;
      say = _atla == 0;
      if (say) iz.add(ben); // yeni başlangıç, aradaki mesafe eklenmez
    } else if (say && (iz.isEmpty || mesafe(iz.last, ben) >= 5)) {
      if (iz.isNotEmpty) gidilen += mesafe(iz.last, ben);
      iz.add(ben);
    }
    if (say) _ornekAl(p);
    if (ilk) _gecitleriYukle(ben);
    _istasyonKontrol(ben);
    _gecitSorusu(p, ben);
    if (rota != null && p.accuracy <= 25) _rotaKontrol(p, ben);
    _yedekle();
    notifyListeners();
  }

  Future<void> _gecitleriYukle(LatLng ben) async {
    try {
      gecitler = await gecitleriGetir(rota == null
          ? sinirlar([ben], pay: 0.02)
          : sinirlar(rota!.cizgi));
      surum++;
      notifyListeners();
    } catch (_) {}
  }

  void _ornekAl(Position p) {
    final t = gecenSure.inMilliseconds / 1000;
    if (!_kopuk && ornekler.isNotEmpty && t - ornekler.last.t < 1.5) return;
    // Yükseklik bildirilmiyorsa ya da hata payı büyükse kullanılmaz.
    final yukseklikYok = p.altitudeAccuracy > 25 ||
        (p.altitude == 0 && p.altitudeAccuracy == 0);
    ornekler.add(Ornek(
      t,
      gidilen,
      p.speed.isFinite ? max(0.0, p.speed) : 0,
      yukseklikYok || !p.altitude.isFinite ? null : p.altitude,
      kopuk: _kopuk,
    ));
    _kopuk = false;
  }

  void _rotaKontrol(Position p, LatLng ben) {
    final c = rota!.cizgi;
    var yakin = enYakin(ben, c, bas: _parca - 2, son: _parca + 80);
    if (yakin.uzaklik > _sapmaEsigi) {
      final tum = enYakin(ben, c);
      if (tum.uzaklik <= _sapmaEsigi) yakin = tum;
    }
    if (yakin.uzaklik <= _sapmaEsigi) {
      if (!_katildi) depo.ziyaretEkle(rota!.id);
      _katildi = true;
      _sapma = 0;
      durum = null;
      _parca = yakin.parca;
      kalan = mesafe(yakin.nokta, c[_parca + 1]) +
          cizgiUzunlugu(c, _parca + 1);
      _talimatlar(p, yakin);
      if (!vardi && kalan < 25) {
        vardi = true;
        ses.soyle('Hedefe vardın.');
      }
    } else if (!evde(ben)) {
      _sapma++;
      if (_sapma >= 3 &&
          DateTime.now().difference(_sonYenileme).inSeconds >= 10) {
        _yenile(p, ben, yakin);
      }
    }
  }

  String _kucuk(String s) =>
      s.isEmpty ? s : s[0].toLowerCase() + s.substring(1);

  void _talimatlar(Position p, Izdusum yakin) {
    final c = rota!.cizgi;
    final onde = [
      for (final t in rota!.talimatlar)
        if (t.sira > _parca) t
    ];
    if (onde.isEmpty) {
      siradaki = null;
      sonraki = null;
      return;
    }
    final t = onde.first;
    final d = mesafe(yakin.nokta, c[_parca + 1]) +
        cizgiUzunlugu(c, _parca + 1, t.sira);
    siradaki = t;
    siradakiUzaklik = d;
    sonraki = onde.length > 1 ? onde[1] : null;
    if (sonraki != null) {
      sonrakiAralik = cizgiUzunlugu(c, t.sira, sonraki!.sira);
    }
    // Hız arttıkça anons erken gelir.
    final hiz = max(0.0, p.speed);
    final uzak = max(150.0, hiz * 20);
    final dip = max(30.0, hiz * 6);
    if (d <= dip) {
      if (_yakinSoylendi.add(t.sira)) {
        _uzakSoylendi.add(t.sira);
        ses.soyle(t.gecit ? '${t.metin}.' : 'Şimdi ${_kucuk(t.metin)}.');
      }
    } else if (d <= uzak && d > dip + 20) {
      if (_uzakSoylendi.add(t.sira)) {
        final m = (d / 10).round() * 10;
        ses.soyle(t.gecit
            ? '$m metre sonra yaya geçidinde ineceksin.'
            : '$m metre sonra ${_kucuk(t.metin)}.');
      }
    }
  }

  String _taraf(Position p, LatLng ben, LatLng hedef) {
    if (p.speed > 1.5) {
      final f = aciFarki(p.heading, yon(ben, hedef));
      if (f.abs() <= 45) return 'önünde';
      if (f.abs() >= 135) return 'arkanda';
      return f < 0 ? 'solunda' : 'sağında';
    }
    const yonler = [
      'kuzey',
      'kuzeydoğu',
      'doğu',
      'güneydoğu',
      'güney',
      'güneybatı',
      'batı',
      'kuzeybatı'
    ];
    return '${yonler[((yon(ben, hedef) + 22.5) ~/ 45) % 8]} tarafında';
  }

  List<LatLng> _kalanHedefler() {
    final h = rota!.hedefler;
    return [
      for (var i = 0; i < h.length - 1; i++)
        if (i < _hedefSirasi.length && _hedefSirasi[i] > _parca) h[i],
      h.last,
    ];
  }

  Future<Rota> _planla(LatLng ben, List<LatLng> hedefler, double? yonu) async {
    final r = await planla(
      ben,
      hedefler,
      basYonu: yonu,
      secenekSayisi: 1,
      istasyonlar: rota?.istasyonlar ?? const [],
      hizli: true,
      kopruluSor: () async {
        if (_kopruOnayi) return true;
        if (!kopruSorusu) {
          kopruSorusu = true;
          ses.soyle('Köprüsüz yol bulamadım. Durunca ekrandan onaylayabilirsin.');
        }
        return false;
      },
    );
    return r.first;
  }

  /// Dönüş kaçınca bulunulan yerden ve gidiş yönünden yeniden hesaplar.
  Future<void> _yenile(Position p, LatLng ben, Izdusum? yakin) async {
    if (_yenileniyor || rota == null || _kapandi) return;
    _yenileniyor = true;
    _sonYenileme = DateTime.now();
    durum = 'Rota yenileniyor…';
    notifyListeners();
    final yonu = p.speed > 1.5 ? p.heading : null;
    try {
      final asil = rota!;
      final m = depo.evMerkezi;
      final evdenBasliyor =
          m != null && mesafe(asil.cizgi.first, m) < evYaricapi + 80;
      final Rota yeni;
      if (_katildi || evdenBasliyor) {
        yeni = await _planla(ben, _kalanHedefler(), yonu);
      } else {
        // Rotaya henüz girilmedi: çizgiyi bozmadan başlangıcına götür.
        yeni = rotayaEkle(await _planla(ben, [asil.cizgi.first], yonu), asil);
      }
      if (_kapandi) return;
      final geri = yonu != null && ilkYonFarki(yeni, yonu) > 135;
      _rotaKoy(yeni);
      _katildi = true;
      ses.soyle(
          geri ? 'Rota yenilendi. Uygun yerde geri dön.' : 'Rota yenilendi.');
    } catch (_) {
      if (_kapandi) return;
      if (yakin == null) {
        durum = 'Rota yenilenemedi';
        return;
      }
      final taraf = _taraf(p, ben, yakin.nokta);
      durum = 'Rotadan çıktın: rota ${mesafeYazisi(yakin.uzaklik)} $taraf';
      if (DateTime.now().difference(_sonUyari).inSeconds >= 30) {
        _sonUyari = DateTime.now();
        ses.soyle(
            'Rotadan çıktın. Rota ${yakin.uzaklik.round()} metre $taraf.');
      }
    } finally {
      _yenileniyor = false;
      _sapma = 0;
      notifyListeners();
    }
  }

  Future<void> kopruluKabul() async {
    _kopruOnayi = true;
    kopruSorusu = false;
    await tercihDegisti();
  }

  Future<void> tercihDegisti() async {
    final p = konum;
    if (p == null || rota == null) return;
    await _yenile(p, konumdan(p), null);
  }

  LatLng? get baslangicNoktasi =>
      iz.isNotEmpty ? iz.first : rota?.cizgi.first;

  /// "Kayboldum" seçenekleri için yeni hedef.
  Future<void> hedefeGit(Nokta hedef, {bool izdenDon = false}) async {
    final p = konum;
    if (p == null) throw const Hata('Konum henüz alınmadı.');
    final ben = konumdan(p);
    try {
      final r = await _planla(ben, [hedef.yer], p.speed > 1.5 ? p.heading : null);
      _rotaKoy(r.kopya(
          ad: hedef.ad,
          istasyonlar: [if (noktaAdlari.containsKey(hedef.tur)) hedef]));
      _katildi = true;
      ses.soyle('${hedef.ad} için rota hazır.');
      notifyListeners();
    } catch (_) {
      if (izdenDon && iz.length > 1) {
        _rotaKoy(cizgidenRota('Başlangıca dönüş', [ben, ...iz.reversed]));
        _katildi = true;
        ses.soyle('Rota hesaplayamadım. Geldiğin yoldan geri götürüyorum. '
            'Tek yönlü sokaklara dikkat et.');
        notifyListeners();
        return;
      }
      throw Hata('Rota çıkarılamadı. ${hedef.ad}: '
          '${mesafeYazisi(mesafe(ben, hedef.yer))}, ${_taraf(p, ben, hedef.yer)}.');
    }
  }

  void _istasyonKontrol(LatLng ben) {
    final duraklar = rota?.istasyonlar ?? const <Nokta>[];
    for (final n in [...duraklar, ..._noktalar]) {
      final d = mesafe(ben, n.yer);
      if (d <= 50) depo.ziyaretEkle(n.id);
      if (d <= 30 && duraklar.any((x) => x.id == n.id) && _varilan.add(n.id)) {
        ses.soyle(_varisMetni[n.tur] ?? 'Durağa geldin.');
      }
    }
  }

  // Yalnızca durmuşken sorulur.
  void _gecitSorusu(Position p, LatLng ben) {
    if (p.speed > 1.5) {
      soru = null;
      return;
    }
    if (p.speed * 3.6 >= 3 || p.accuracy > 25) return;
    for (final g in gecitler) {
      if (g.sorulmali &&
          mesafe(ben, g.yer) <= 30 &&
          _sorulanGecit.add(g.id)) {
        soru = g;
        ses.soyle('Yakında bir yaya geçidi kaydı var. Durmuşken onaylayabilirsin.');
        break;
      }
    }
  }

  Future<void> cevapla(bool evet) async {
    final g = soru, p = konum;
    soru = null;
    notifyListeners();
    if (g != null && p != null) await gecitOyla(g, evet, p);
  }

  Future<void> _grupTuru() async {
    final p = konum, id = depo.oku('grup_id');
    if (p == null || id == null || _grupMesgul) return;
    _grupMesgul = true;
    final ben = konumdan(p);
    final simdi = DateTime.now();
    final donusYakin = siradaki != null && siradakiUzaklik < 100;
    // Ücretsiz sunucu kotasını korumak için: dururken 60, dönüş/kopmada 5, normal sürüşte 15 sn.
    final aralik = p.speed < 0.8
        ? 60
        : (donusYakin || _kopmaSoylendi.isNotEmpty)
            ? 5
            : 15;
    try {
      if (simdi.difference(_sonGonderim).inMilliseconds >= aralik * 1000 - 500) {
        _sonGonderim = simdi;
        final izinli = evIzniBitis?.isAfter(simdi) ?? false;
        if (evde(ben) && !izinli) {
          await konumSil(id);
        } else {
          await konumGonder(id, ben);
        }
      }
      if (!_grupAkisiAktif && simdi.difference(_sonCekim).inMilliseconds >= 9500) {
        _sonCekim = simdi;
        final yeni = await grupUyeleri(id);
        // Üye olan en azından kendini görür; boş liste grubun bittiğini gösterir.
        if (yeni.isEmpty) {
          await _grupBitti();
          return;
        }
        uyeler = yeni;
        _kopmaKontrol(ben, simdi);
        notifyListeners();
      }
    } on Hata catch (e) {
      if (e.yazi == 'Grup sona ermiş') await _grupBitti();
    } catch (_) {
      // Bağlantı yoksa son bilinen konumlar ekranda kalır.
    } finally {
      _grupMesgul = false;
    }
  }

  Future<void> _grupBitti() async {
    _zamanlayici?.cancel();
    _zamanlayici = null;
    _grupCanliAbone?.cancel();
    _grupCanliAbone = null;
    _grupAktifId = null;
    _grupAkisiAktif = false;
    uyeler = [];
    _kopmaBasi.clear();
    _kopmaSoylendi.clear();
    await grupUnut();
    surum++;
    ses.soyle('Grup sona erdi.');
    notifyListeners();
  }

  // 300 m'den uzak ve 1 dakikadan uzun ayrılan üye için uyarı.
  void _kopmaKontrol(LatLng ben, DateTime simdi) {
    for (final u in uyeler) {
      final yer = u.yer;
      if (u.benim || yer == null || u.yas > 120) continue;
      if (mesafe(ben, yer) > 300) {
        final ilk = _kopmaBasi.putIfAbsent(u.id, () => simdi);
        if (simdi.difference(ilk).inSeconds >= 60 &&
            _kopmaSoylendi.add(u.id)) {
          ses.soyle('${u.ad} ile aran açıldı.');
        }
      } else {
        _kopmaBasi.remove(u.id);
        _kopmaSoylendi.remove(u.id);
      }
    }
  }

  void _durdur() {
    _abone?.cancel();
    _grupCanliAbone?.cancel();
    _grupCanliAbone = null;
    _grupAkisiAktif = false;
    _zamanlayici?.cancel();
    _yedekZamanlayici?.cancel();
    ses.sus();
  }

  /// Tur bitince konum paylaşımı kendiliğinden kapanır.
  Future<void> bitir() async {
    _durdur();
    _kapandi = true;
    await _yedekZinciri;
    await depo.aktifSurusSil();
    final id = depo.oku('grup_id');
    if (id != null && sunucu.hazir) {
      try {
        await konumSil(id);
      } catch (_) {
        await depo.yaz('konum_silinecek', id);
      }
    }
  }

  @override
  void dispose() {
    _durdur();
    _kapandi = true;
    super.dispose();
  }
}
