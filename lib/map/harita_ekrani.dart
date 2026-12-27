import 'package:flutter/material.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

import '../album/album.dart';
import '../core/depo.dart';
import '../core/kadansas_ui.dart';
import '../core/tema.dart';
import '../crossings/gecit.dart';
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
  'mola': morHex,
  'manzara': morHex,
  'kullanici': morHex,
};

class HaritaEkrani extends StatefulWidget {
  const HaritaEkrani({super.key});
  @override
  State<HaritaEkrani> createState() => _HaritaEkraniState();
}

class _HaritaEkraniState extends State<HaritaEkrani> {
  MapLibreMapController? _c;
  bool _stilHazir = false, _konumVar = false, _mesgul = false;
  Future<void> _cizim = Future.value();
  LatLng? _ben;

  final _arama = TextEditingController();
  List<Nokta> _duraklar = []; // sonuncusu varış
  List<Nokta> _istasyonlar = [];
  List<SunucuGecit> _gecitler = [];
  List<Rota> _secenekler = [];
  int _secili = 0;
  String? _indirme;

  @override
  void initState() {
    super.initState();
    _konumBul();
  }

  @override
  void dispose() {
    _arama.dispose();
    super.dispose();
  }

  Future<void> _konumBul() async {
    try {
      final p = await simdikiKonum();
      if (!mounted) return;
      setState(() {
        _ben = konumdan(p);
        _konumVar = true;
      });
      _c?.animateCamera(CameraUpdate.newLatLngZoom(_ben!, 15));
    } catch (e) {
      if (mounted) bildir(context, hataYazisi(e));
    }
  }

  void _ciz() {
    _cizim = _cizim.then((_) async {
      final c = _c;
      if (c == null || !_stilHazir || !mounted) return;
      await c.clearLines();
      await c.clearCircles();
      for (var i = 0; i < _secenekler.length; i++) {
        if (i != _secili) {
          await rotaCiz(c, _secenekler[i].cizgi, renk: griHex, kalinlik: 4);
        }
      }
      if (_secili < _secenekler.length) {
        await rotaCiz(c, _secenekler[_secili].cizgi);
      }
      for (final n in [..._istasyonlar, ...depo.noktalar]) {
        await daireCiz(c, n.yer, _noktaRengi[n.tur] ?? morHex,
            veri: {'tur': 'nokta', 'id': n.id});
      }
      for (final g in _gecitler) {
        await daireCiz(c, g.yer, g.renk,
            yaricap: 6, veri: {'tur': 'gecit', 'id': g.id});
      }
      for (var i = 0; i < _duraklar.length; i++) {
        await daireCiz(c, _duraklar[i].yer,
            i == _duraklar.length - 1 ? kirmiziHex : yesilHex,
            yaricap: 10);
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

  void _durakEkle(Nokta n, {bool varis = false}) {
    setState(() {
      if (varis || _duraklar.isEmpty) {
        _duraklar = [..._duraklar, n];
      } else {
        // Ara durak, varıştan önce gelir.
        _duraklar = [..._duraklar]..insert(_duraklar.length - 1, n);
      }
      _secenekler = [];
    });
    _ciz();
  }

  void _temizle() {
    setState(() {
      _duraklar = [];
      _secenekler = [];
      _secili = 0;
    });
    _ciz();
  }

  Future<void> _ara(String metin) => _calistir(() async {
        if (metin.trim().isEmpty) return;
        final sonuc = await yerAra(metin.trim(), _ben);
        if (!mounted) return;
        if (sonuc.isEmpty) {
          bildir(context, 'Sonuç bulunamadı.');
          return;
        }
        final secilen = await showModalBottomSheet<Yer>(
          context: context,
          builder: (s) => ListView(children: [
            for (final y in sonuc)
              ListTile(
                leading: const KadansasIcon('location', size: 30),
                title: Text(y.ad, maxLines: 2, overflow: TextOverflow.ellipsis),
                onTap: () => Navigator.pop(s, y),
              )
          ]),
        );
        if (secilen == null) return;
        _durakEkle(
            Nokta(yeniKimlik(), 'hedef', secilen.ad.split(',').first,
                secilen.konum),
            varis: true);
        _c?.animateCamera(CameraUpdate.newLatLngZoom(secilen.konum, 15));
      });

  Future<void> _uzunBasma(LatLng p) async {
    final secim = await showModalBottomSheet<String>(
      context: context,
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
                leading: const Icon(Icons.bookmark_add_outlined),
                title: Text('Kaydet: ${t.value}'),
                onTap: () => Navigator.pop(s, t.key)),
        ]),
      ),
    );
    if (secim == null) return;
    if (secim == 'git') {
      _durakEkle(Nokta(yeniKimlik(), 'hedef', 'Haritada seçilen yer', p),
          varis: true);
    } else if (secim == 'durak') {
      _durakEkle(Nokta(yeniKimlik(), 'hedef', 'Ara durak', p));
    } else {
      await depo.noktaEkle(Nokta('${depo.cihaz.substring(0, 6)}${yeniKimlik()}',
          secim, noktaAdlari[secim]!, p));
      _ciz();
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
        if (depo.evMerkezi == null) {
          throw const Hata('Önce Profil\'den ev bölgeni ayarla.');
        }
        final p = await simdikiKonum();
        if (!mounted) return;
        final emin = await onayla(context, 'Yaya geçidi bildir',
            'Şu an bulunduğun yerde bir yaya geçidi mi var?');
        if (!emin || !mounted) return;
        await gecitBildir(context, p);
        if (mounted) bildir(context, 'Bildirimin kaydedildi, teşekkürler.');
      });

  Future<void> _daireDokunuldu(Circle daire) async {
    final veri = daire.data;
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
      builder: (s) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(title: Text(n.ad), subtitle: Text(noktaAdlari[n.tur] ?? '')),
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
                leading: const Icon(Icons.delete_outline),
                title: const Text('Noktayı sil'),
                onTap: () => Navigator.pop(s, 'sil')),
        ]),
      ),
    );
    if (!mounted) return;
    if (secim == 'durak') {
      _durakEkle(n);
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
        final p = await simdikiKonum();
        if (!mounted) return;
        setState(() {
          _ben = konumdan(p);
          _konumVar = true;
        });
        final r = await planla(
          konumdan(p),
          [for (final d in _duraklar) d.yer],
          istasyonlar: [
            for (final d in _duraklar)
              if (noktaAdlari.containsKey(d.tur)) d
          ],
          kopruluSor: () async {
            if (!mounted) return false;
            return onayla(context, 'Köprüsüz yol yok',
                'Köprülü rotayı göstereyim mi?',
                evet: 'Göster');
          },
        );
        if (!mounted) return;
        setState(() {
          _secenekler = [for (final x in r) x.kopya(ad: _duraklar.last.ad)];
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
        const SizedBox(height: 8),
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
              label: Text(d.ad, overflow: TextOverflow.ellipsis),
              onDeleted: () {
                setState(() => _duraklar =
                    _duraklar.where((x) => !identical(x, d)).toList());
                _ciz();
              },
            ),
        ]),
        const SizedBox(height: 8),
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

  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: TextField(
            controller: _arama,
            textInputAction: TextInputAction.search,
            onSubmitted: _ara,
            decoration: const InputDecoration(
              hintText: 'Nereye?',
              prefixIcon: Padding(padding: const EdgeInsets.all(10), child: KadansasIcon('location', size: 24)),
              border: OutlineInputBorder(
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
              konumGoster: _konumVar,
              uzunBasma: _uzunBasma,
              olustu: (c) {
                _c = c;
                c.onCircleTapped.add(_daireDokunuldu);
              },
              stilHazir: () {
                _stilHazir = true;
                if (_ben != null) {
                  _c?.moveCamera(CameraUpdate.newLatLngZoom(_ben!, 15));
                }
                _ciz();
              },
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
          ]),
        ),
        Padding(padding: const EdgeInsets.all(12), child: _altPanel()),
      ]);
}
