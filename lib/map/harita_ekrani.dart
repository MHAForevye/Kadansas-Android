import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

import '../album/album.dart';
import '../core/depo.dart';
import '../core/geo.dart';
import '../core/kadansas_ui.dart';
import '../core/tema.dart';
import '../garage/garaj_model.dart';
import '../crossings/gecit.dart';
import '../data/sunucu.dart';
import '../privacy/gizlilik.dart';
import '../ride/konum.dart';
import '../ride/surus_ekrani.dart';
import '../routing/model.dart';
import '../routing/paylas.dart';
import '../routing/planla.dart';
import 'harita.dart';
import 'indir.dart';
import 'osm.dart';

const _noktaRengi = {
  'su': maviHex,
  'tamir': amberHex,
  'manzara': morHex,
  'kullanici': morHex,
};

class HaritaEkrani extends StatefulWidget {
  const HaritaEkrani({super.key, this.gorunur = true});

  /// Harita sekmesi seçili mi? Değilse GPS kapalı tutulur.
  final bool gorunur;
  @override
  State<HaritaEkrani> createState() => _HaritaEkraniState();
}

class _HaritaEkraniState extends State<HaritaEkrani> {
  MapLibreMapController? _c;
  StreamSubscription<ServiceStatus>? _servisAbone;
  late final AppLifecycleListener _yasam;
  bool _onPlanda = true, _konumAraniyor = false;
  String? _konumSorunu;
  Symbol? _bisikletSembol;
  List<Symbol> _semboller = []; // konum bisikleti dışındaki işaretler
  MapLibreMapController? _resimliHarita; // işaret resimleri yüklenen harita
  bool _bisikletResmiHazir = false, _bisikletGuncelleniyor = false, _bisikletTekrarGuncelle = false;
  double _sonYon = 0;
  String _sonBisikletRengi = '#4D83C5';
  String _sonBisiklet = '';
  bool _stilHazir = false, _mesgul = false;
  Future<void> _cizim = Future.value();
  LatLng? _ben;

  final _arama = TextEditingController();
  final _odak = FocusNode();
  Timer? _bekleme;
  int _aramaNo = 0; // eski cevaplar yenisinin üstüne yazmasın
  List<Yer> _oneriler = [];
  bool _araDurakModu = false, _ortalandi = false;
  List<Nokta> _duraklar = []; // sonuncusu varış
  List<Nokta> _istasyonlar = [];
  List<SunucuGecit> _gecitler = [];
  List<Rota> _secenekler = [];
  int _secili = 0;
  String? _indirme;

  @override
  void initState() {
    super.initState();
    _odak.addListener(_odakDegisti);
    _sonBisikletRengi = GarajVeri.haritaRengi;
    _sonBisiklet = jsonEncode(GarajVeri.anaBisiklet?.toJson());
    depo.addListener(_garajDegisti);
    surusAcik.addListener(_onizlemeyiAyarla);
    _yasam = AppLifecycleListener(onStateChange: _yasamDegisti);
    try {
      _servisAbone = Geolocator.getServiceStatusStream()
          .listen(_servisDegisti, onError: (_) {});
    } catch (_) {}
    _konumBul();
  }

  @override
  void didUpdateWidget(HaritaEkrani eski) {
    super.didUpdateWidget(eski);
    if (eski.gorunur == widget.gorunur) return;
    if (!widget.gorunur) {
      _bekleme?.cancel();
      _aramaNo++;
      _oneriler = [];
      _odak.unfocus();
      _onizlemeyiAyarla();
    } else if (_konumSorunu != null || _ben == null) {
      _sessizDene();
    } else {
      _onizlemeyiAyarla();
    }
  }

  void _yasamDegisti(AppLifecycleState durum) {
    if (durum == AppLifecycleState.resumed) {
      _onPlanda = true;
      if (_konumSorunu != null || _ben == null) {
        _sessizDene();
      } else {
        _onizlemeyiAyarla();
      }
    } else if (durum == AppLifecycleState.hidden ||
        durum == AppLifecycleState.paused) {
      _onPlanda = false;
      onizlemeDurdur();
    }
  }

  void _servisDegisti(ServiceStatus s) {
    if (!mounted) return;
    if (s == ServiceStatus.enabled) {
      _sessizDene();
    } else {
      onizlemeDurdur();
      setState(() => _konumSorunu = 'Telefonun konum özelliği kapalı.');
    }
  }

  /// Konum sonradan açıldıysa, pencere göstermeden yeniden dener.
  Future<void> _sessizDene() async {
    if (!widget.gorunur || !_onPlanda) return;
    if (await konumHazirMi() && mounted) await _konumBul(sessiz: true);
  }

  bool get _onizlemeGerek =>
      mounted && widget.gorunur && _onPlanda && !surusAcik.value;

  Future<void> _onizlemeyiAyarla() async {
    if (!_onizlemeGerek) return onizlemeDurdur();
    if (await konumHazirMi() && _onizlemeGerek) onizlemeBaslat(_yeniKonum);
  }

  void _odakDegisti() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _bekleme?.cancel();
    onizlemeDurdur();
    _servisAbone?.cancel();
    _yasam.dispose();
    surusAcik.removeListener(_onizlemeyiAyarla);
    depo.removeListener(_garajDegisti);
    _odak.removeListener(_odakDegisti);
    _odak.dispose();
    _arama.dispose();
    super.dispose();
  }

  Future<void> _konumBul({bool sessiz = false}) async {
    if (_konumAraniyor) return;
    _konumAraniyor = true;
    try {
      final k = await rotaKonumu();
      final kapali = k.eski != null && !await konumHazirMi();
      if (!mounted) return;
      setState(() {
        _ben = konumdan(k.konum);
        _konumSorunu =
            kapali ? 'Konum kapalı: son bilinen yerin gösteriliyor.' : null;
        if (k.konum.speed > .6 && k.konum.heading.isFinite &&
            k.konum.heading >= 0 && k.konum.heading <= 360) {
          _sonYon = k.konum.heading;
        }
      });
      _c?.animateCamera(CameraUpdate.newLatLngZoom(_ben!, 15));
      _bisikletKonumunuGuncelle();
      if (!sessiz) _eskiKonumUyar(k.eski);
    } catch (e) {
      if (mounted) setState(() => _konumSorunu = hataYazisi(e));
    } finally {
      _konumAraniyor = false;
      if (mounted) _onizlemeyiAyarla();
    }
  }

  void _yeniKonum(Position p) {
    if (!mounted) return;
    final ilk = _ben == null;
    setState(() {
      _ben = konumdan(p);
      _konumSorunu = null;
      // Sabitken GPS yönü sıçrayabildiği için son hareket yönünü koru.
      if (p.speed > .8 && p.heading.isFinite && p.heading >= 0 && p.heading <= 360) {
        _sonYon = p.heading;
      }
    });
    if (ilk) _c?.animateCamera(CameraUpdate.newLatLngZoom(_ben!, 15));
    _bisikletKonumunuGuncelle();
  }

  void _garajDegisti() {
    // Ana bisikletin herhangi bir parçası değişince nokta ikonu yeniden üretilir.
    final bisiklet = jsonEncode(GarajVeri.anaBisiklet?.toJson());
    if (bisiklet != _sonBisiklet) {
      _sonBisiklet = bisiklet;
      _resimliHarita = null;
      _ciz();
    }
    final renk = GarajVeri.haritaRengi;
    if (renk == _sonBisikletRengi) return;
    _sonBisikletRengi = renk;
    _bisikletKonumunuGuncelle();
  }

  Future<void> _bisikletKonumunuGuncelle() async {
    final c = _c;
    final konum = _ben;
    if (c == null || !_stilHazir || konum == null) return;
    if (_bisikletGuncelleniyor) {
      _bisikletTekrarGuncelle = true;
      return;
    }
    _bisikletGuncelleniyor = true;
    try {
      if (!_bisikletResmiHazir) {
        final data = await rootBundle.load('assets/icons/bisiklet_konum.png');
        await c.addImage(
          'kadansas-bike-location',
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
          true,
        );
        _bisikletResmiHazir = true;
      }
      final secenek = SymbolOptions(
        geometry: konum,
        iconImage: 'kadansas-bike-location',
        iconSize: .42,
        // Varlık sağa bakar; GPS yönü kuzeyden saat yönünde ölçülür.
        iconRotate: _sonYon - 90,
        iconAnchor: 'center',
        iconColor: _sonBisikletRengi,
        iconHaloColor: '#FFFFFF',
        iconHaloWidth: 2.5,
        iconOpacity: 1,
        zIndex: 10, // konum her işaretin üstünde
      );
      if (_bisikletSembol == null) {
        _bisikletSembol = await c.addSymbol(secenek);
      } else {
        await c.updateSymbol(_bisikletSembol!, secenek);
      }
    } catch (_) {
      // Harita stili yeniden yüklenmişse bir sonraki GPS/tema olayında denenir.
    } finally {
      _bisikletGuncelleniyor = false;
      if (_bisikletTekrarGuncelle && mounted) {
        _bisikletTekrarGuncelle = false;
        _bisikletKonumunuGuncelle();
      }
    }
  }

  void _haritaStiliHazir() {
    _stilHazir = true;
    _bisikletSembol = null;
    _bisikletResmiHazir = false;
    _resimliHarita = null;
    if (!_ortalandi && _ben != null) {
      _c?.moveCamera(CameraUpdate.newLatLngZoom(_ben!, 15));
    }
    _ortalandi = true;
    _bisikletKonumunuGuncelle();
    _ciz();
  }

  void _eskiKonumUyar(Duration? eski) {
    if (eski == null || !mounted) return;
    bildir(context,
        'Güncel konum alınamadı: ${yasYazisi(eski.inSeconds)} alınan son konum kullanıldı.');
  }

  void _ciz() {
    _cizim = _cizim.then((_) async {
      final c = _c;
      if (c == null || !_stilHazir || !mounted) return;
      await c.clearLines();
      await c.clearCircles();
      if (!identical(_resimliHarita, c)) {
        try {
          await isaretleriHazirla(c);
          _resimliHarita = c;
        } catch (_) {
          // Resim yüklenemese de rota çizilsin; sonraki çizimde yeniden denenir.
        }
      }
      // clearSymbols konum bisikletini de silerdi.
      try {
        if (_semboller.isNotEmpty) await c.removeSymbols(_semboller);
      } catch (_) {} // stil yenilendiyse eski işaretler zaten yoktur
      _semboller = [];
      for (var i = 0; i < _secenekler.length; i++) {
        if (i != _secili) {
          await rotaCiz(c, _secenekler[i].cizgi, renk: griHex, kalinlik: 4);
        }
      }
      if (_secili < _secenekler.length) {
        final r = _secenekler[_secili];
        await rotaCiz(c, r.cizgi);
        for (final t in r.talimatlar) {
          if (t.gecit) {
            _semboller.add(await isaretKoy(c, r.cizgi[t.sira], 'gecit'));
          }
        }
      }
      for (final n in [..._istasyonlar, ...depo.noktalar]) {
        final veri = {'tur': 'nokta', 'id': n.id};
        final ikon = noktaIsareti(c, n.tur);
        if (ikon != null) {
          _semboller.add(await isaretKoy(c, n.yer, ikon, veri: veri));
        } else {
          await daireCiz(c, n.yer, _noktaRengi[n.tur] ?? morHex, veri: veri);
        }
      }
      for (final g in _gecitler) {
        _semboller.add(await isaretKoy(c, g.yer, g.resim,
            veri: {'tur': 'gecit', 'id': g.id}));
      }
      for (var i = 0; i < _duraklar.length; i++) {
        if (i < _duraklar.length - 1) {
          _semboller.add(await isaretKoy(c, _duraklar[i].yer, 'durak'));
        } else {
          await daireCiz(c, _duraklar[i].yer, kirmiziHex, yaricap: 10);
        }
      }
    }).catchError((_) {});
  }

  Future<void> _calistir(Future<void> Function() is_) async {
    if (_mesgul) return;
    setState(() => _mesgul = true);
    try {
      await is_();
    } catch (e) {
      if (mounted) bildir(context, hataYazisi(e));
    } finally {
      if (mounted) setState(() => _mesgul = false);
    }
  }

  /// Yeni hedef eskisinin yerine geçer; ara duraklar korunur.
  void _hedefSec(Nokta n) {
    setState(() {
      _duraklar = [
        if (_duraklar.isNotEmpty)
          ..._duraklar.sublist(0, _duraklar.length - 1),
        n,
      ];
      _secenekler = [];
      _secili = 0;
    });
    _ciz();
  }

  /// Ara durak varıştan önce gelir. Henüz hedef yoksa hedef olur.
  void _araDurakEkle(Nokta n) {
    if (_duraklar.isEmpty) {
      _hedefSec(n);
      return;
    }
    setState(() {
      _duraklar = [..._duraklar]..insert(_duraklar.length - 1, n);
      _secenekler = [];
      _secili = 0;
    });
    _ciz();
  }

  void _araDurakAramasi() {
    setState(() => _araDurakModu = true);
    _odak.requestFocus();
  }

  void _temizle() {
    setState(() {
      _duraklar = [];
      _secenekler = [];
      _secili = 0;
    });
    _ciz();
  }

  /// Arama sonuçları buraya göre sıralanır.
  Future<LatLng?> _aramaMerkezi() async {
    try {
      final p = await Geolocator.getLastKnownPosition();
      if (p != null) return konumdan(p);
    } catch (_) {}
    if (_ben != null) return _ben;
    // Konum yoksa haritada bakılan yer (yeterince yakınlaşılmışsa).
    final k = _c?.cameraPosition;
    return k != null && k.zoom >= 10 ? k.target : null;
  }

  void _onerileriKapat() {
    _bekleme?.cancel();
    _aramaNo++;
    if (mounted) setState(() => _oneriler = []);
  }

  void _aramaKapat() {
    _onerileriKapat();
    _arama.clear();
    _odak.unfocus();
    setState(() => _araDurakModu = false);
  }

  /// Yazdıkça: kayıtlı noktalar hemen, internet önerileri kısa beklemeyle.
  void _yaziDegisti(String metin) {
    _bekleme?.cancel();
    final no = ++_aramaNo;
    final q = metin.trim();
    setState(() => _oneriler = kayitliYerler(q, depo.noktalar, _ben));
    if (q.length < 3) return;
    _bekleme = Timer(const Duration(milliseconds: 400), () async {
      final ben = await _aramaMerkezi();
      try {
        final internet = await oneriGetir(q, ben);
        if (!mounted || no != _aramaNo) return;
        setState(() => _oneriler = kayitlilarOnce(
            kayitliYerler(q, depo.noktalar, ben), internet));
      } catch (_) {
        // Öneri alınamazsa "ara" tuşuyla tam arama yine yapılabilir.
      }
    });
  }

  void _yerSecildi(Yer y) {
    final araDurak = _araDurakModu;
    _aramaKapat();
    final n = y.kayit ?? Nokta(yeniKimlik(), 'hedef', y.ad, y.konum);
    if (araDurak) {
      _araDurakEkle(n);
    } else {
      _hedefSec(n);
    }
    _c?.animateCamera(CameraUpdate.newLatLngZoom(y.konum, 15));
  }

  Widget _yerSatiri(Yer y, LatLng? ben, VoidCallback sec) => ListTile(
        leading: y.kayit != null
            ? const Icon(Icons.bookmark, color: maviKoyu, size: 30)
            : const KadansasIcon('location', size: 30),
        title: Text(y.ad, maxLines: 2, overflow: TextOverflow.ellipsis),
        subtitle: Text(
            [
              if (ben != null) mesafeYazisi(mesafe(ben, y.konum)),
              if (y.adres.isNotEmpty) y.adres,
            ].join(' · '),
            maxLines: 2,
            overflow: TextOverflow.ellipsis),
        onTap: sec,
      );

  Future<void> _ara(String metin) => _calistir(() async {
        final q = metin.trim();
        if (q.isEmpty) return;
        _onerileriKapat();
        final ben = await _aramaMerkezi();
        final kayitli = kayitliYerler(q, depo.noktalar, ben);
        var internet = <Yer>[];
        try {
          internet = await yerAra(q, ben);
        } catch (_) {
          // İnternet yoksa kayıtlı noktalar yine seçilebilsin.
          if (kayitli.isEmpty) rethrow;
        }
        final sonuc = kayitlilarOnce(kayitli, internet);
        if (!mounted) return;
        if (sonuc.isEmpty) {
          bildir(context, 'Sonuç bulunamadı.');
          return;
        }
        final secilen = await showModalBottomSheet<Yer>(
          context: context,
          builder: (s) => SafeArea(
            child: ListView(children: [
              for (final y in sonuc)
                _yerSatiri(y, ben, () => Navigator.pop(s, y))
            ]),
          ),
        );
        if (secilen != null && mounted) _yerSecildi(secilen);
      });

  /// Nokta adı sorar. null = vazgeçildi.
  Future<String?> _adSor(String baslik, String ilk) {
    var ad = ilk;
    return showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(baslik),
        content: TextFormField(
          initialValue: ilk,
          autofocus: true,
          maxLength: 40,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Ad'),
          onChanged: (v) => ad = v,
          onFieldSubmitted: (v) => Navigator.pop(c, v.trim()),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c), child: const Text('Vazgeç')),
          FilledButton(
              onPressed: () => Navigator.pop(c, ad.trim()),
              child: const Text('Kaydet')),
        ],
      ),
    );
  }

  Future<void> _uzunBasma(LatLng p) async {
    _odak.unfocus();
    final secim = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (s) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          ListTile(
              leading: const KadansasIcon('goal', size: 28),
              title: const Text('Buraya git'),
              onTap: () => Navigator.pop(s, 'git')),
          ListTile(
              leading: const KadansasIcon('location', size: 28),
              title: const Text('Ara durak ekle'),
              onTap: () => Navigator.pop(s, 'durak')),
          for (final t in noktaAdlari.entries)
            ListTile(
                dense: true,
                leading: t.key == 'mola'
                    ? const KadansasIcon('mola', size: 28)
                    : const Icon(Icons.bookmark_add_outlined),
                title: Text('Kaydet: ${t.value}'),
                onTap: () => Navigator.pop(s, t.key)),
        ]),
      ),
    );
    if (secim == null || !mounted) return;
    if (secim == 'git') {
      _hedefSec(Nokta(yeniKimlik(), 'hedef', 'Haritada seçilen yer', p));
    } else if (secim == 'durak') {
      _araDurakEkle(Nokta(yeniKimlik(), 'hedef', 'Ara durak', p));
    } else {
      final ad = await _adSor('${noktaAdlari[secim]} adı', '');
      if (ad == null || !mounted) return;
      await depo.noktaEkle(Nokta('${depo.cihaz.substring(0, 6)}${yeniKimlik()}',
          secim, ad.isEmpty ? noktaAdlari[secim]! : ad, p));
      _ciz();
      if (mounted) bildir(context, 'Nokta kaydedildi; aramada en üstte çıkar.');
    }
  }

  Future<void> _noktalariGoster() => _calistir(() async {
        final c = _c;
        if (c == null) return;
        final alan = await c.getVisibleRegion();
        final dEnlem = alan.northeast.latitude - alan.southwest.latitude;
        if (dEnlem > 0.25) throw const Hata('Biraz daha yakınlaş.');
        final ist = await istasyonlariGetir(alan);
        var gec = <SunucuGecit>[];
        try {
          gec = await gecitleriGetir(alan);
        } catch (_) {}
        if (!mounted) return;
        setState(() {
          _istasyonlar = ist;
          _gecitler = gec;
        });
        _ciz();
        bildir(context, '${ist.length} su/tamir noktası, ${gec.length} geçit.');
      });

  Future<void> _gecitBildir() => _calistir(() async {
        if (!sunucu.hazir) {
          throw const Hata('Geçit bildirmek için sunucu kurulmalı (OKU.md).');
        }
        if (depo.evMerkezi == null) {
          throw const Hata('Önce Profil\'den ev bölgeni ayarla.');
        }
        final p = await simdikiKonum();
        if (!mounted) return;
        final emin = await onayla(context, 'Yaya geçidi bildir',
            'Şu an bulunduğun yerde bir yaya geçidi mi var?');
        if (!emin || !mounted) return;
        if (!await gecitBildir(context, p)) return;
        if (mounted) bildir(context, 'Bildirimin kaydedildi, teşekkürler.');
      });

  Future<void> _isaretDokunuldu(Map? veri) async {
    if (veri == null) return;
    if (veri['tur'] == 'gecit') {
      final g = _gecitler.where((x) => x.id == veri['id']);
      if (g.isNotEmpty) await _gecitKarti(g.first);
      return;
    }
    final liste = [..._istasyonlar, ...depo.noktalar]
        .where((x) => x.id == veri['id']);
    if (liste.isNotEmpty) await _noktaKarti(liste.first);
  }

  Future<void> _noktaKarti(Nokta n) async {
    final kendi = depo.noktalar.any((x) => x.id == n.id);
    final secim = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (s) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(title: Text(n.ad), subtitle: Text(noktaAdlari[n.tur] ?? '')),
          ListTile(
              leading: const KadansasIcon('goal', size: 28),
              title: const Text('Buraya git'),
              onTap: () => Navigator.pop(s, 'git')),
          ListTile(
              leading: const KadansasIcon('location', size: 28),
              title: const Text('Rotaya durak ekle'),
              onTap: () => Navigator.pop(s, 'durak')),
          ListTile(
              leading: const KadansasIcon('album', size: 28),
              title: const Text('Albümü aç'),
              onTap: () => Navigator.pop(s, 'album')),
          if (kendi)
            ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: const Text('Adını değiştir'),
                onTap: () => Navigator.pop(s, 'ad')),
          if (kendi)
            ListTile(
                leading: const Icon(Icons.delete_outline),
                title: const Text('Noktayı sil'),
                onTap: () => Navigator.pop(s, 'sil')),
        ]),
      ),
    );
    if (!mounted) return;
    if (secim == 'git') {
      _hedefSec(n);
    } else if (secim == 'durak') {
      _araDurakEkle(n);
    } else if (secim == 'ad') {
      final ad = await _adSor('Nokta adı', n.ad);
      if (ad == null || ad.isEmpty) return;
      await depo.noktaAdDegistir(n.id, ad);
    } else if (secim == 'album') {
      await Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => YerAlbumu(
                  tur: 'istasyon', id: n.id, ad: n.ad, konum: n.yer)));
    } else if (secim == 'sil') {
      await depo.noktaSil(n.id);
      _ciz();
    }
  }

  Future<void> _gecitKarti(SunucuGecit g) async {
    final evet = await showModalBottomSheet<bool>(
      context: context,
      builder: (s) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(g.durumYazisi,
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
            if (g.eski) const Text('6 aydır teyit edilmedi.'),
            const Text('Geçmeden önce her zaman kendin de kontrol et.'),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                  child: FilledButton(
                      onPressed: () => Navigator.pop(s, true),
                      child: const Text('Burada geçit var'))),
              const SizedBox(width: 12),
              Expanded(
                  child: OutlinedButton(
                      onPressed: () => Navigator.pop(s, false),
                      child: const Text('Yok'))),
            ]),
          ]),
        ),
      ),
    );
    if (evet == null) return;
    await _calistir(() async {
      await gecitOyla(g, evet, await simdikiKonum());
      if (mounted) bildir(context, 'Oyun kaydedildi.');
    });
  }

  Future<void> _planla() => _calistir(() async {
        final duraklar = _duraklar;
        final son = await rotaKonumu();
        final p = son.konum;
        if (!mounted) return;
        _eskiKonumUyar(son.eski);
        setState(() => _ben = konumdan(p));
        final r = await planla(
          konumdan(p),
          [for (final d in duraklar) d.yer],
          istasyonlar: [
            for (final d in duraklar)
              if (noktaAdlari.containsKey(d.tur)) d
          ],
          kopruluSor: () async {
            if (!mounted) return false;
            return onayla(context, 'Köprüsüz yol yok',
                'Köprülü rotayı göstereyim mi?',
                evet: 'Göster');
          },
        );
        // Hesap sürerken hedef değiştiyse eski sonucu gösterme.
        if (!mounted || !identical(duraklar, _duraklar)) return;
        setState(() {
          _secenekler = [for (final x in r) x.kopya(ad: duraklar.last.ad)];
          _secili = 0;
        });
        _ciz();
        final s = _secenekler.first.cizgi;
        var g = s.first.latitude, k = g, b = s.first.longitude, d = b;
        for (final n in s) {
          if (n.latitude < g) g = n.latitude;
          if (n.latitude > k) k = n.latitude;
          if (n.longitude < b) b = n.longitude;
          if (n.longitude > d) d = n.longitude;
        }
        _c?.animateCamera(CameraUpdate.newLatLngBounds(
            LatLngBounds(southwest: LatLng(g, b), northeast: LatLng(k, d)),
            left: 40,
            top: 100,
            right: 40,
            bottom: 40));
      });

  Future<void> _paylas(Rota r) => _calistir(() async {
        final gizli =
            await varisSor(context, evVar: depo.evMerkezi != null);
        if (gizli == null) return;
        await rotaPaylas(r, varisGizli: gizli);
      });

  Future<void> _indir(Rota r) => _calistir(() async {
        try {
          await bolgeIndir(r, (y) {
            if (mounted) setState(() => _indirme = '%$y');
          });
          if (mounted) bildir(context, 'Harita indirildi.');
        } finally {
          if (mounted) setState(() => _indirme = null);
        }
      });

  Widget _altPanel() {
    if (_secenekler.isNotEmpty) {
      final r = _secenekler[_secili];
      return Column(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(
          height: 48,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            for (var i = 0; i < _secenekler.length; i++)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  selected: i == _secili,
                  label: Text(
                      '${_secenekler[i].etiket.isEmpty ? 'Rota ${i + 1}' : _secenekler[i].etiket}'
                      ' · ${mesafeYazisi(_secenekler[i].uzunluk)}'
                      ' · ${sureYazisi(_secenekler[i].sure)}'),
                  onSelected: (_) {
                    setState(() => _secili = i);
                    _ciz();
                  },
                ),
              ),
          ]),
        ),
        if (r.tirmanis > 0) Text('Toplam tırmanış ${r.tirmanis.round()} m'),
        for (final u in r.uyarilar)
          Text(u, style: const TextStyle(color: kirmizi)),
        if (evde(_ben ?? r.cizgi.first))
          const Text('Gizlilik: rota ev bölgenin kenarından başlar.',
              style: TextStyle(fontSize: 12)),
        TextButton.icon(
          icon: const Icon(Icons.add_location_alt_outlined),
          label: const Text('Ara durak ekle'),
          onPressed: _araDurakAramasi,
        ),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(58)),
            icon: const KadansasIcon('start', size: 28),
            label: const Text('Sürüşe Başla'),
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => SurusEkrani(rota: r))),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(58),
              backgroundColor: amber,
              foregroundColor: asfalt,
              side: const BorderSide(color: asfalt, width: 1.5),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
            ),
            icon: const KadansasIcon('share', size: 27),
            label: const Text('Rotayı Paylaş'),
            onPressed: () => _paylas(r),
          ),
        ),
        Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          IconButton(
              tooltip: 'Kaydet',
              icon: const KadansasIcon('route', size: 25),
              onPressed: () async {
                await depo.rotaEkle(r);
                if (mounted) bildir(context, 'Rotalarına kaydedildi.');
              }),
          IconButton(
              tooltip: 'Çevrimdışı indir',
              icon: const KadansasIcon('map', size: 25),
              onPressed: () => _indir(r)),
          IconButton(
              tooltip: 'Kapat',
              icon: const Icon(Icons.close),
              onPressed: _temizle),
        ]),
        if (_indirme != null) Text('İndiriliyor $_indirme'),
      ]);
    }
    if (_duraklar.isNotEmpty) {
      return Column(mainAxisSize: MainAxisSize.min, children: [
        Wrap(spacing: 8, children: [
          for (final d in _duraklar)
            InputChip(
              label: Text(
                  '${identical(d, _duraklar.last) ? 'Hedef' : 'Ara'}: ${d.ad}',
                  overflow: TextOverflow.ellipsis),
              onDeleted: () {
                setState(() => _duraklar =
                    _duraklar.where((x) => !identical(x, d)).toList());
                _ciz();
              },
            ),
        ]),
        TextButton.icon(
          icon: const Icon(Icons.add_location_alt_outlined),
          label: const Text('Ara durak ekle'),
          onPressed: _araDurakAramasi,
        ),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
          onPressed: _planla,
          child: const Text('Rota oluştur'),
        ),
      ]);
    }
    return Column(mainAxisSize: MainAxisSize.min, children: [
      const Text('Hedef için ara ya da haritaya uzun bas.'),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(
            child: OutlinedButton.icon(
                icon: const KadansasIcon('nearby', size: 24),
                label: const Text('Su / tamir'),
                onPressed: _noktalariGoster)),
        const SizedBox(width: 8),
        Expanded(
            child: OutlinedButton.icon(
                icon: const KadansasIcon('nearby', size: 25),
                label: const Text('Geçit bildir'),
                onPressed: _gecitBildir)),
      ]),
    ]);
  }

  Widget _konumUyarisi() => Positioned(
        left: 8,
        right: 8,
        top: 8,
        child: Card(
          color: amber,
          child: ListTile(
            leading: const Icon(Icons.location_off),
            title: Text(_konumSorunu!, style: const TextStyle(fontSize: 13)),
            trailing: const TextButton(
                onPressed: konumAyariniAc, child: Text('Aç')),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => PopScope(
        // Arama açıkken geri tuşu uygulamadan çıkmasın, aramayı kapatsın.
        canPop: !widget.gorunur || (_oneriler.isEmpty && !_odak.hasFocus),
        onPopInvokedWithResult: (cikti, _) {
          if (!cikti) _aramaKapat();
        },
        child: LayoutBuilder(
          builder: (context, alan) => _icerik(alan.maxHeight),
        ),
      );

  Widget _icerik(double yukseklik) => Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: TextField(
            controller: _arama,
            focusNode: _odak,
            textInputAction: TextInputAction.search,
            onChanged: _yaziDegisti,
            onSubmitted: _ara,
            decoration: InputDecoration(
              hintText: _araDurakModu ? 'Ara durak nerede?' : 'Nereye?',
              prefixIcon: const Padding(
                  padding: EdgeInsets.all(10),
                  child: KadansasIcon('location', size: 24)),
              suffixIcon: _odak.hasFocus || _arama.text.isNotEmpty
                  ? IconButton(
                      tooltip: 'Aramayı kapat',
                      icon: const Icon(Icons.close),
                      onPressed: _aramaKapat)
                  : null,
              border: const OutlineInputBorder(
                  borderRadius: BorderRadius.all(Radius.circular(16))),
              isDense: true,
            ),
          ),
        ),
        if (_mesgul) const LinearProgressIndicator(),
        Expanded(
          child: Stack(children: [
            Harita(
              merkez: _ben ?? const LatLng(39.9334, 32.8597),
              zoom: _ben == null ? 5 : 15,
              // Yerleşik ok gizli; yerine bisiklet biçimli GPS sembolü çizilir.
              konumGoster: false,
              uzunBasma: _uzunBasma,
              olustu: (c) {
                _c = c;
                _stilHazir = false;
                _bisikletSembol = null;
                _bisikletResmiHazir = false;
                c.onCircleTapped.add((d) => _isaretDokunuldu(d.data));
                c.onSymbolTapped.add((s) => _isaretDokunuldu(s.data));
              },
              stilHazir: _haritaStiliHazir,
            ),
            Positioned(
              right: 12,
              bottom: 36,
              child: FloatingActionButton.small(
                heroTag: 'konumum',
                onPressed: _konumBul,
                child: const KadansasIcon('gps', size: 28),
              ),
            ),
            if (_konumSorunu != null) _konumUyarisi(),
            if (_oneriler.isNotEmpty)
              Positioned.fill(
                child: Material(
                  color: kagit,
                  child: ListView(padding: EdgeInsets.zero, children: [
                    for (final y in _oneriler)
                      _yerSatiri(y, _ben, () => _yerSecildi(y))
                  ]),
                ),
              ),
          ]),
        ),
        // Klavye açıkken haritaya ve önerilere yer kalsın.
        if (!_odak.hasFocus)
          // Küçük ve yatay ekranda panel taşmasın, kendi içinde kaysın.
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: yukseklik * .55),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(12),
              child: _altPanel(),
            ),
          ),
      ]);
}
