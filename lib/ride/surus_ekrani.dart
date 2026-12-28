import 'package:flutter/material.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

import '../core/depo.dart';
import '../core/geo.dart';
import '../core/kadansas_ui.dart';
import '../core/tema.dart';
import '../data/sunucu.dart';
import '../map/harita.dart';
import '../privacy/gizlilik.dart';
import '../profil/anket.dart';
import '../routing/brouter.dart';
import '../routing/model.dart';
import 'analiz.dart';
import 'analiz_paneli.dart';
import 'kayboldum.dart';
import 'konum.dart';
import 'motor.dart';
import 'ses.dart';

IconData _ok(Talimat? t) {
  if (t == null) return Icons.straight;
  if (t.gecit) return Icons.directions_walk;
  if (t.uDonus) return Icons.u_turn_left;
  final m = t.metin;
  if (m.startsWith('Döner')) return Icons.roundabout_right;
  if (m.startsWith('Keskin sola')) return Icons.turn_sharp_left;
  if (m.startsWith('Keskin sağa')) return Icons.turn_sharp_right;
  if (m.startsWith('Sola')) return Icons.turn_left;
  if (m.startsWith('Sağa')) return Icons.turn_right;
  if (m.startsWith('Hafif sola') || m.startsWith('Soldan')) {
    return Icons.turn_slight_left;
  }
  return Icons.turn_slight_right;
}

class SurusEkrani extends StatefulWidget {
  const SurusEkrani({super.key, this.rota, this.devam});
  final Rota? rota;
  final Map<String, dynamic>? devam;
  static bool acik = false;
  @override
  State<SurusEkrani> createState() => _SurusEkraniState();
}

class _SurusEkraniState extends State<SurusEkrani> {
  late final SurusMotoru m = SurusMotoru(widget.rota, devam: widget.devam);
  MapLibreMapController? _c;
  bool _stilHazir = false;
  int _cizilen = -1;
  String _uyeImzasi = '';
  Future<void> _cizim = Future.value();
  SesDurumu _sesDurumu = SesDurumu.hazir;
  bool _sesUyarisiKapali = false;
  late final AppLifecycleListener _yasam;

  @override
  void initState() {
    super.initState();
    SurusEkrani.acik = true;
    m.addListener(_guncelle);
    // Ses ayarlarından dönünce yeniden bak.
    _yasam = AppLifecycleListener(onResume: _sesiKontrolEt);
    _baslat();
  }

  Future<void> _sesiKontrolEt() async {
    final d = await m.ses.turkceDurumu();
    if (mounted) setState(() => _sesDurumu = d);
  }

  Future<void> _baslat() async {
    _sesiKontrolEt();
    try {
      await m.basla();
    } catch (e) {
      if (!mounted) return;
      bildir(context, hataYazisi(e));
      Navigator.pop(context);
    }
  }

  @override
  void dispose() {
    SurusEkrani.acik = false;
    _yasam.dispose();
    m.removeListener(_guncelle);
    m.dispose();
    super.dispose();
  }

  String get _imza =>
      m.uyeler.map((u) => '${u.id}${u.yer}${u.yas > 60}').join();

  void _guncelle() {
    if (!mounted) return;
    setState(() {});
    if (_stilHazir && (m.surum != _cizilen || _imza != _uyeImzasi)) _ciz();
  }

  void _ciz() {
    _cizilen = m.surum;
    _uyeImzasi = _imza;
    _cizim = _cizim.then((_) async {
      final c = _c;
      if (c == null || !mounted) return;
      await c.clearLines();
      await c.clearCircles();
      final r = m.rota;
      if (r != null) {
        await rotaCiz(c, r.cizgi, kalinlik: 8);
        for (final n in r.istasyonlar) {
          await daireCiz(c, n.yer, maviHex);
        }
        await daireCiz(c, r.cizgi.last, kirmiziHex, yaricap: 10);
      }
      for (final g in m.gecitler) {
        if (g.rotadaKullanilir) {
          await daireCiz(c, g.yer, g.renk, yaricap: 5);
        }
      }
      for (final u in m.uyeler) {
        if (!u.benim && u.yer != null) {
          await daireCiz(c, u.yer!, u.yas > 60 ? griHex : morHex, yaricap: 9);
        }
      }
    }).catchError((_) {});
  }

  Future<void> _bitir() async {
    final evet = await onayla(context, 'Sürüş bitsin mi?',
        'Konum paylaşımı da kapanır.', evet: 'Bitir', hayir: 'Devam et');
    if (!evet || !mounted) return;
    final baslangic = m.baslangic;
    final sure = m.gecenSure;
    final kayit = <String, dynamic>{
      'id': m.kayitId, 'baslangic': baslangic.toIso8601String(),
      'sure_s': sure.inSeconds, 'mesafe': m.gidilen,
      'rota_adi': m.rota?.ad ?? 'Serbest sürüş',
      'iz': m.iz.map(llJson).toList(), 'rota': m.rota?.toJson(),
      'ornekler': [for (final o in m.ornekler) o.toJson()],
      'mola_s': m.molaSuresi.inSeconds,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
    final molaSn = m.molaSuresi.inSeconds.toDouble();
    await depo.surusKaydet(kayit);
    await m.bitir();
    String? yedekUyarisi;
    if (sunucu.hazir && sunucu.hesapEpostasi != null) {
      try {
        await sunucu.surusYedekle(kayit);
      } catch (_) {
        yedekUyarisi = 'Bulut yedeği gönderilemedi. Sürüş telefonda kayıtlı; '
            'Profil bölümünden yeniden deneyebilirsin.';
      }
    } else if (sunucu.hazir) {
      yedekUyarisi = 'Sürüş telefonda kayıtlı. Kalıcı bulut yedeği için Profil '
          'bölümünden hesabını e-posta/şifre ile koru.';
    } else {
      yedekUyarisi = 'Bulut yedeği için Supabase kurulumu ve kalıcı hesap gerekli.';
    }
    if (!mounted) return;
    Navigator.pushReplacement(
        context,
        MaterialPageRoute(
            builder: (_) => OzetEkrani(
                iz: m.iz,
                gidilen: m.gidilen,
                sure: sure,
                ornekler: List.of(m.ornekler),
                molaSn: molaSn,
                yedekUyarisi: yedekUyarisi)));
  }

  Future<void> _tercihler() async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => const SafeArea(
          child: SingleChildScrollView(
              padding: EdgeInsets.all(16), child: Anket())),
    );
    await m.tercihDegisti();
  }

  Widget _ustKart() {
    final t = m.siradaki;
    final hiz = ((m.konum?.speed ?? 0) * 3.6).clamp(0, 99).round();
    final String baslik;
    if (m.duraklatildi) {
      baslik = 'Mola verildi · sürüş duraklatıldı';
    } else if (m.vardi) {
      baslik = 'Hedefe vardın';
    } else if (m.rota == null) {
      baslik = 'Serbest sürüş · $hiz km/sa';
    } else if (t == null) {
      baslik = 'Rotayı takip et';
    } else {
      baslik = '${mesafeYazisi(m.siradakiUzaklik)} sonra';
    }
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
      decoration: BoxDecoration(
        color: m.durum != null ? maviKoyu : mavi,
        border: Border.all(color: asfalt, width: 1.7),
        borderRadius: BorderRadius.circular(19),
        boxShadow: [
          BoxShadow(color: asfalt.withOpacity(.12), offset: const Offset(0, 4), blurRadius: 0),
        ],
      ),
      child: Row(children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: beyaz,
            shape: BoxShape.circle,
            border: Border.all(color: asfalt, width: 1.5),
          ),
          alignment: Alignment.center,
          child: Icon(_ok(t), color: maviKoyu, size: 30),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(baslik,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    height: 1.1)),
            if (t != null && !m.vardi)
              Text(t.metin,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Color(0xFFFFE2B5), fontSize: 14, fontWeight: FontWeight.w600)),
            if (m.sonraki != null)
              Text('Sonra: ${m.sonraki!.metin}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white70, fontSize: 12)),
            if (m.durum != null)
              Text(m.durum!, style: const TextStyle(color: Color(0xFFFFE2B5), fontSize: 12, fontWeight: FontWeight.w700)),
          ]),
        ),
        // Ayar yalnızca dururken değiştirilebilir.
        if ((m.konum?.speed ?? 0) < 0.8)
          IconButton(
              tooltip: 'Sürüş tercihleri',
              icon: const Icon(Icons.tune, color: Colors.white),
              onPressed: _tercihler),
      ]),
    );
  }

  Widget _seritler() {
    final p = m.konum;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      if (_sesDurumu != SesDurumu.hazir &&
          !_sesUyarisiKapali &&
          !depo.sessiz)
        Card(
          color: amber,
          margin: const EdgeInsets.fromLTRB(8, 4, 8, 0),
          child: ListTile(
            leading: const Icon(Icons.volume_off),
            title: Text(_sesDurumu == SesDurumu.yok
                ? 'Telefonda Türkçe ses yok: yönlendirme sesi duyulmayabilir.'
                : 'Türkçe ses indirilmemiş olabilir: internet yokken sessiz kalabilir.'),
            subtitle: const Text(
                'Telefon ayarlarında "metin okuma" (text-to-speech) bölümünden Türkçe sesi indir.'),
            trailing: IconButton(
                tooltip: 'Kapat',
                icon: const Icon(Icons.close),
                onPressed: () => setState(() => _sesUyarisiKapali = true)),
          ),
        ),
      for (final u in m.uyeler)
        if (!u.benim && u.yer != null)
          Card(
            margin: const EdgeInsets.fromLTRB(8, 4, 8, 0),
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Text(
                  '● ${u.ad}'
                  '${p == null ? '' : ' · ${mesafeYazisi(mesafe(konumdan(p), u.yer!))}'}'
                  ' · ${u.yas > 60 ? 'son görülme ' : ''}${yasYazisi(u.yas)}'),
            ),
          ),
      if (m.soru != null)
        Card(
          color: lavanta,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Column(children: [
              const Text('Burada yaya geçidi var mı?'),
              Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                for (final evet in [true, false])
                  FilledButton(
                    style: FilledButton.styleFrom(
                        minimumSize: const Size(96, 64)),
                    onPressed: () async {
                      try {
                        await m.cevapla(evet);
                      } catch (e) {
                        if (mounted) bildir(context, hataYazisi(e));
                      }
                    },
                    child: Text(evet ? 'Var' : 'Yok'),
                  ),
              ]),
            ]),
          ),
        ),
      if (m.kopruSorusu)
        Card(
          child: ListTile(
            title: const Text('Köprüsüz yol yok'),
            trailing: FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                onPressed: m.kopruluKabul,
                child: const Text('Köprülü göster')),
          ),
        ),
    ]);
  }

  Widget _altBar() {
    final r = m.rota;
    final kalanSure =
        r == null || r.uzunluk == 0 ? 0.0 : r.sure * m.kalan / r.uzunluk;
    final speed = ((m.konum?.speed ?? 0) * 3.6).clamp(0, 99).round();
    final mesafeMetre = r == null ? m.gidilen : m.kalan;
    final mesafeDeger = mesafeMetre >= 1000
        ? (mesafeMetre / 1000).toStringAsFixed(1).replaceAll('.', ',')
        : mesafeMetre.round().toString();
    final mesafeBirim = mesafeMetre >= 1000 ? 'km' : 'm';
    final gecenSure = m.gecenSure.inSeconds;
    final saat = gecenSure ~/ 3600;
    final dakika = (gecenSure % 3600) ~/ 60;
    final saniye = gecenSure % 60;
    final sureDegeri = saat > 0
        ? '$saat:${dakika.toString().padLeft(2, '0')}:${saniye.toString().padLeft(2, '0')}'
        : '${gecenSure ~/ 60}:${saniye.toString().padLeft(2, '0')}';
    final kare = FilledButton.styleFrom(
      minimumSize: const Size(62, 62),
      padding: EdgeInsets.zero,
      backgroundColor: amber,
      foregroundColor: asfalt,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: asfalt, width: 1.5),
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        KadansasPanel(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 10),
          child: Row(children: [
            Expanded(
              child: KadansasMetric(
                icon: 'speed', label: 'Hız', value: '$speed', unit: 'km/sa'),
            ),
            Container(width: 1, height: 58, color: asfalt.withOpacity(.14)),
            Expanded(
              child: KadansasMetric(
                icon: 'distance',
                label: r == null ? 'Gidilen' : 'Kalan',
                value: mesafeDeger,
                unit: mesafeBirim,
              ),
            ),
            Container(width: 1, height: 58, color: asfalt.withOpacity(.14)),
            Expanded(
              child: KadansasMetric(
                icon: 'time',
                label: 'Süre',
                value: sureDegeri,
                unit: '',
              ),
            ),
          ]),
        ),
        const SizedBox(height: 10),
        if (r != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              '${mesafeYazisi(m.kalan)} kaldı · ${sureYazisi(kalanSure)}',
              style: const TextStyle(fontSize: 13, color: maviKoyu, fontWeight: FontWeight.w800),
            ),
          ),
        InkWell(
          onTap: _analizAc,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 2, 4, 9),
            child: Text(
              'Eğim %${m.analiz.guncelEgim.round()} · '
              'Tırmanış ${m.analiz.toplamTirmanis.round()} m · '
              'Duruş ${sureKisa(m.analiz.durusSn)}  ›',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
          ),
        ),
        Row(children: [
          FilledButton(
            style: kare,
            onPressed: () async {
              await depo.yaz('sessiz', depo.sessiz ? '0' : '1');
              if (depo.sessiz) {
                m.ses.sus();
              } else {
                _sesUyarisiKapali = false;
                _sesiKontrolEt();
              }
              if (mounted) setState(() {});
            },
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              KadansasIcon(depo.sessiz ? 'audio' : 'audio', size: 24),
              Text(depo.sessiz ? 'Sessiz' : 'Sesli', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800)),
            ]),
          ),
          const SizedBox(width: 6),
          FilledButton(
            style: kare,
            onPressed: () => m.duraklatildi ? m.devamEt() : m.duraklat(),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(m.duraklatildi ? Icons.play_arrow_rounded : Icons.pause_rounded, size: 26),
              Text(m.duraklatildi ? 'Devam' : 'Mola', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800)),
            ]),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: kirmizi,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(62),
              ),
              onPressed: () => kayboldumAc(context, m),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  KadansasIcon('warning', size: 24),
                  SizedBox(width: 8),
                  Text('KAYBOLDUM', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            style: kare,
            onPressed: _bitir,
            child: const KadansasIcon('stop', size: 30),
          ),
        ]),
      ]),
    );
  }

  void _analizAc() => Navigator.push(context,
      MaterialPageRoute(builder: (_) => CanliAnaliz(motor: m)));

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (cikti, _) {
          if (!cikti) _bitir();
        },
        child: Scaffold(
          body: SafeArea(
            child: Column(children: [
              _ustKart(),
              Expanded(
                child: Stack(children: [
                  Harita(
                    merkez: widget.rota?.cizgi.first ??
                        const LatLng(39.9334, 32.8597),
                    zoom: 17,
                    konumGoster: true,
                    takip: true,
                    olustu: (c) {
                      _c = c;
                      _stilHazir = false;
                    },
                    stilHazir: () {
                      _stilHazir = true;
                      _ciz();
                    },
                  ),
                  Positioned(left: 0, right: 0, top: 0, child: _seritler()),
                  Positioned(
                    left: 12,
                    bottom: 24,
                    child: FloatingActionButton.extended(
                      heroTag: 'analiz',
                      onPressed: _analizAc,
                      icon: const Icon(Icons.insights),
                      label: const Text('Analiz'),
                    ),
                  ),
                  Positioned(
                    right: 12,
                    bottom: 24,
                    child: FloatingActionButton(
                      heroTag: 'takip',
                      onPressed: () => _c?.updateMyLocationTrackingMode(
                          MyLocationTrackingMode.trackingGps),
                      child: const Icon(Icons.my_location),
                    ),
                  ),
                ]),
              ),
              _altBar(),
            ]),
          ),
        ),
      );
}

class OzetEkrani extends StatefulWidget {
  const OzetEkrani(
      {super.key,
      required this.iz,
      required this.gidilen,
      required this.sure,
      required this.ornekler,
      this.molaSn = 0,
      this.yedekUyarisi});
  final List<LatLng> iz;
  final double gidilen;
  final Duration sure;
  final List<Ornek> ornekler;
  final double molaSn;
  final String? yedekUyarisi;
  @override
  State<OzetEkrani> createState() => _OzetEkraniState();
}

class _OzetEkraniState extends State<OzetEkrani> {
  late final _analiz = SurusAnalizi.hesapla(widget.ornekler);
  late final _ad = TextEditingController(
      text: 'Sürüş ${DateTime.now().day}.${DateTime.now().month}');
  String _gorunurluk = 'ben';
  bool _varisGizli = true, _mesgul = false;

  @override
  void dispose() {
    _ad.dispose();
    super.dispose();
  }

  Future<void> _kaydet() async {
    setState(() => _mesgul = true);
    try {
      final rota =
          cizgidenRota(_ad.text.trim().isEmpty ? 'Sürüş' : _ad.text.trim(),
              widget.iz);
      await depo.rotaEkle(rota);
      await depo.ziyaretEkle(rota.id);
      if (_gorunurluk != 'ben') {
        final merkez =
            _varisGizli ? await depo.gizliVaris(widget.iz.last) : null;
        final parcalar = kirp(widget.iz, varisMerkezi: merkez);
        if (parcalar.isEmpty) {
          throw const Hata(
              'Gizlenen bölümler çıkınca paylaşılacak yol kalmadı.');
        }
        var uzunluk = 0.0;
        for (final p in parcalar) {
          uzunluk += cizgiUzunlugu(p);
        }
        await sunucu.ekle('routes', {
          'id': rota.id,
          'ad': rota.ad,
          'cizgi': [
            for (final p in parcalar) [for (final n in p) llJson(n)]
          ],
          'mesafe': uzunluk.round(),
          'gorunurluk': _gorunurluk,
        });
      }
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        bildir(context, 'Rota telefona kaydedildi ama paylaşılamadı: '
            '${hataYazisi(e)}');
        setState(() => _mesgul = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final saat = widget.sure.inSeconds / 3600;
    final ortalama = saat > 0 ? widget.gidilen / 1000 / saat : 0.0;
    return Scaffold(
      appBar: AppBar(title: const Text('Sürüş özeti')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text(
            '${mesafeYazisi(widget.gidilen)} · '
            '${sureYazisi(widget.sure.inSeconds.toDouble())} · '
            'ortalama ${ortalama.toStringAsFixed(1)} km/sa',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
        if (widget.yedekUyarisi != null) ...[
          const SizedBox(height: 10),
          Text(widget.yedekUyarisi!, style: const TextStyle(color: kirmizi)),
        ],
        const SizedBox(height: 16),
        if (widget.iz.length > 1) ...[
          TextField(
              controller: _ad,
              decoration: const InputDecoration(labelText: 'Rotanın adı')),
          const SizedBox(height: 16),
          const Text('Kim görsün?'),
          Wrap(spacing: 8, children: [
            for (final g in const [
              ('ben', 'Sadece ben'),
              ('grup', 'Grubum'),
              ('herkes', 'Herkes')
            ])
              ChoiceChip(
                label: Text(g.$2),
                selected: _gorunurluk == g.$1,
                onSelected: g.$1 != 'ben' && !sunucu.hazir
                    ? null
                    : (_) => setState(() => _gorunurluk = g.$1),
              ),
          ]),
          if (_gorunurluk != 'ben') ...[
            SwitchListTile(
              title: const Text('Varış noktasını gizle'),
              value: _varisGizli,
              onChanged: (v) => setState(() => _varisGizli = v),
            ),
            if (depo.evMerkezi == null)
              const Text(
                  'Ev bölgen ayarlı değil; evinden başladıysan evin görünür.',
                  style: TextStyle(color: kirmizi)),
          ],
          const SizedBox(height: 16),
          FilledButton(
              onPressed: _mesgul ? null : _kaydet,
              child: const Text('Kaydet')),
        ] else
          const Text('Kaydedilecek kadar yol gidilmedi.'),
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Kapat')),
        const SizedBox(height: 8),
        AnalizPaneli(
            analiz: _analiz, ornekler: widget.ornekler, molaSn: widget.molaSn),
      ]),
    );
  }
}
