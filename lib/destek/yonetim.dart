/// Yönetici paneli. Asıl yetki denetimi sunucudadır (RLS); bu ekran yalnızca arayüzdür.
library;

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../core/tema.dart';
import '../data/sunucu.dart';
import 'model.dart';
import 'servis.dart';

enum Tur { metin, uzun, sayi, lira, anahtar, secim, zaman, tarih, gorsel }

class Alan {
  const Alan(this.ad, this.etiket, this.tur, {this.secenekler = const {}, this.kilitli = false, this.bos = false});
  final String ad, etiket;
  final Tur tur;
  final Map<String, String> secenekler; // değer -> görünen
  final bool kilitli; // yalnızca eklerken yazılır
  final bool bos; // boş bırakılabilir
}

class Tablo {
  const Tablo(this.ad, this.baslik, this.alanlar, this.anahtar, this.sira, this.ozet,
      {this.ekle = true, this.sil = false});
  final String ad, baslik, sira;
  final List<Alan> alanlar;
  final List<String> anahtar;
  final String Function(Map) ozet;
  final bool ekle, sil;
}

const _kategoriler = [
  'profile_frame', 'profile_badge', 'profile_title', 'profile_card_theme', 'route_share_template',
  'ride_summary_theme', 'album_cover', 'group_emblem', 'route_stamp', 'profile_banner', 'group_cover',
  'collection_display', 'profile_signature', 'profile_plate',
];

class YonetimEkrani extends StatefulWidget {
  const YonetimEkrani({super.key});
  @override
  State<YonetimEkrani> createState() => _YonetimEkraniState();
}

class _YonetimEkraniState extends State<YonetimEkrani> {
  Map? _ayar;
  List _etkinlikler = [], _ucretsizler = [];
  String? _hata;

  @override
  void initState() {
    super.initState();
    _yukle();
  }

  Future<void> _yukle() async {
    try {
      final a = await sunucu.sec('ds_ayarlar?select=*');
      final e = await sunucu.sec('ds_etkinlikler?select=id,ad&order=baslangic.desc');
      final h = await sunucu.sec('ds_hediyeler?select=id,ad&katman=eq.free&order=sira');
      if (mounted) {
        setState(() {
          _ayar = a.isEmpty ? null : a.first as Map;
          _etkinlikler = e;
          _ucretsizler = h;
          _hata = a.isEmpty ? 'Yönetici yetkin yok.' : null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _hata = hataYazisi(e));
    }
  }

  Future<void> _ayarla(String alan, bool v, String soru) async {
    final evet = await onayla(context, soru, 'Değişiklik bütün kullanıcıları etkiler.', evet: 'Uygula');
    if (!evet) return;
    try {
      await destek.yonetimGuncelle('ds_ayarlar?id=eq.true', {alan: v});
      await _yukle();
      await destek.yukle();
    } catch (e) {
      if (mounted) bildir(context, hataYazisi(e));
    }
  }

  List<Tablo> get _tablolar => [
        Tablo('ds_etkinlikler', 'Etkinlikler', [
          Alan('ad', 'Etkinlik adı', Tur.metin),
          Alan('aciklama', 'Açıklama', Tur.uzun, bos: true),
          Alan('gorsel', 'Görsel adresi', Tur.gorsel, bos: true),
          Alan('baslangic', 'Başlangıç (GG.AA.YYYY SS:DD, İstanbul)', Tur.zaman),
          Alan('bitis', 'Bitiş (GG.AA.YYYY SS:DD, İstanbul)', Tur.zaman),
          Alan('hedef', 'Hedef kitle', Tur.secim, secenekler: {'herkes': 'Tüm kullanıcılar', 'sehir': 'Seçilen şehir'}),
          Alan('sehir', 'Şehir (hedef şehirse)', Tur.secim, bos: true, secenekler: _ilSecenekleri),
          Alan('acik', 'Etkinlik açık', Tur.anahtar),
          Alan('destek_acik', 'Bu etkinlikte destek ekranı açık', Tur.anahtar),
        ], const ['id'], 'baslangic.desc',
            (s) => '${s['ad']}\n${isodanIstanbul(s['baslangic'] as String?)} · ${s['acik'] == true ? 'AÇIK' : 'kapalı'}'),
        const Tablo('ds_paketler', 'Paketler ve fiyatlar', [
          Alan('ad', 'Paket adı', Tur.metin),
          Alan('aciklama', 'Açıklama', Tur.uzun, bos: true),
          Alan('fiyat_kurus', 'Fiyat (TL)', Tur.lira),
          Alan('fiyat_onayli', 'Fiyat onaylandı (onaysız paket satılmaz)', Tur.anahtar),
          Alan('aktif', 'Paket aktif', Tur.anahtar),
        ], ['id'], 'sira', _paketOzeti, ekle: false),
        Tablo('ds_hediyeler', 'Hediyeler', [
          const Alan('id', 'Teknik kimlik (a-z, 0-9, _)', Tur.metin, kilitli: true),
          const Alan('ad', 'Hediye adı', Tur.metin),
          const Alan('aciklama', 'Açıklama', Tur.uzun, bos: true),
          const Alan('gorsel', 'Görsel (asset:… veya https://…)', Tur.gorsel),
          Alan('kategori', 'Kategori', Tur.secim, secenekler: {for (final k in _kategoriler) k: k}),
          const Alan('katman', 'Paket', Tur.secim,
              secenekler: {'starter': 'Başlangıç', 'middle': 'Orta', 'large': 'Büyük', 'free': 'Ücretsiz'}),
          const Alan('ekran', 'Kullanılacağı ekran', Tur.metin, bos: true),
          const Alan('yazi_rengi', 'Üzerindeki yazı rengi (#RRGGBB)', Tur.metin),
          const Alan('aktif', 'Aktif', Tur.anahtar),
        ], const ['id'], 'sira',
            (s) => '${s['ad']}\n${s['katman']} · ${s['kategori']}${s['aktif'] == true ? '' : ' · pasif'}'),
        Tablo('ds_etkinlik_hediyeleri', 'Ücretsiz hediye bağlantıları', [
          Alan('etkinlik_id', 'Etkinlik', Tur.secim,
              secenekler: {for (final e in _etkinlikler) '${e['id']}': '${e['ad']}'}),
          Alan('hediye_id', 'Ücretsiz hediye', Tur.secim,
              secenekler: {for (final h in _ucretsizler) '${h['id']}': '${h['ad']}'}),
          const Alan('baslangic', 'Alınabilir: başlangıç (boşsa etkinlikle)', Tur.zaman, bos: true),
          const Alan('bitis', 'Alınabilir: bitiş (boşsa etkinlikle)', Tur.zaman, bos: true),
        ], const ['etkinlik_id', 'hediye_id'], 'etkinlik_id', (s) {
          final e = _etkinlikler.where((x) => x['id'] == s['etkinlik_id']);
          return '${e.isEmpty ? s['etkinlik_id'] : e.first['ad']}\n${s['hediye_id']}';
        }, sil: true),
        Tablo('ds_kapali_gunler', 'Yas ve kapalı günler', const [
          Alan('ad', 'Ad', Tur.metin),
          Alan('tur', 'Tür', Tur.secim, secenekler: {'yas': 'Yas', 'kapali': 'Kapalı gün'}),
          Alan('baslangic', 'İlk gün (YYYY-AA-GG)', Tur.tarih),
          Alan('bitis', 'Son gün (YYYY-AA-GG)', Tur.tarih),
          Alan('her_yil', 'Her yıl tekrarla', Tur.anahtar),
        ], const ['id'], 'baslangic', (s) => '${s['ad']}\n${s['baslangic']} – ${s['bitis']}', sil: true),
      ];

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Destek yönetimi')),
        body: ListView(padding: const EdgeInsets.all(12), children: [
          if (_hata != null) Text(_hata!, style: const TextStyle(color: kirmizi)),
          if (_ayar != null) ...[
            SwitchListTile(
              title: const Text('ACİL KAPATMA'),
              subtitle: const Text('Destek ekranı, ödeme, duyuru ve banner kapanır. Kazanılmış hediyeler kalır.'),
              value: _ayar!['acil_kapatma'] == true,
              onChanged: (v) => _ayarla('acil_kapatma', v, v ? 'Destek kapatılsın mı?' : 'Acil kapatma kalksın mı?'),
            ),
            SwitchListTile(
              title: const Text('Gerçek ödeme açık'),
              subtitle: const Text('Sağlayıcı bağlanıp onay verilmeden açma.'),
              value: _ayar!['odeme_acik'] == true,
              onChanged: (v) => _ayarla('odeme_acik', v, v ? 'Ödeme açılsın mı?' : 'Ödeme kapatılsın mı?'),
            ),
            const ListTile(
                leading: Icon(Icons.info_outline),
                title: Text('10 Kasım her yıl kendiliğinden kapalıdır.')),
            for (final t in _tablolar)
              ListTile(
                title: Text(t.baslik),
                trailing: const Icon(Icons.chevron_right),
                onTap: () async {
                  await Navigator.push(context, MaterialPageRoute(builder: (_) => TabloEkrani(tablo: t)));
                  await _yukle();
                  await destek.yukle();
                },
              ),
            ListTile(
              title: const Text('Ödeme işlemleri'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(context, MaterialPageRoute(
                  builder: (_) => const KayitEkrani('Ödeme işlemleri',
                      'ds_islemler?select=paket_id,tutar_kurus,durum,olusturma&order=olusturma.desc&limit=200'))),
            ),
            ListTile(
              title: const Text('Yönetici değişiklik kayıtları'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(context, MaterialPageRoute(
                  builder: (_) => const KayitEkrani('Değişiklik kayıtları',
                      'ds_yonetim_kaydi?select=zaman,tablo,islem,yonetici,yeni&order=id.desc&limit=200'))),
            ),
          ],
        ]),
      );
}

final _ilSecenekleri = {for (final il in iller) il: il};

String _paketOzeti(Map s) =>
    '${s['ad']}\n${tlYazisi((s['fiyat_kurus'] as num).toInt())} · '
    '${s['fiyat_onayli'] == true ? 'onaylı' : 'ONAY BEKLİYOR'}${s['aktif'] == true ? '' : ' · pasif'}';

class KayitEkrani extends StatelessWidget {
  const KayitEkrani(this.baslik, this.sorgu, {super.key});
  final String baslik, sorgu;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(baslik)),
        body: FutureBuilder<List>(
          future: sunucu.sec(sorgu),
          builder: (context, s) {
            if (s.hasError) return Center(child: Text(hataYazisi(s.error!)));
            if (!s.hasData) return const Center(child: CircularProgressIndicator());
            return ListView(padding: const EdgeInsets.all(12), children: [
              if (s.data!.isEmpty) const Text('Kayıt yok.'),
              for (final r in s.data!)
                Card(child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Text((r as Map).entries.map((e) => '${e.key}: ${e.value}').join('\n'),
                      style: const TextStyle(fontSize: 12)),
                )),
            ]);
          },
        ),
      );
}

class TabloEkrani extends StatefulWidget {
  const TabloEkrani({super.key, required this.tablo});
  final Tablo tablo;
  @override
  State<TabloEkrani> createState() => _TabloEkraniState();
}

class _TabloEkraniState extends State<TabloEkrani> {
  List? _satirlar;
  Tablo get t => widget.tablo;

  @override
  void initState() {
    super.initState();
    _yukle();
  }

  Future<void> _yukle() async {
    try {
      final l = await sunucu.sec('${t.ad}?select=*&order=${t.sira}');
      if (mounted) setState(() => _satirlar = l);
    } catch (e) {
      if (mounted) bildir(context, hataYazisi(e));
    }
  }

  String _filtre(Map s) =>
      t.anahtar.map((a) => '$a=eq.${Uri.encodeQueryComponent('${s[a]}')}').join('&');

  Future<void> _duzenle([Map? satir]) async {
    final kaydedildi = await Navigator.push<bool>(context,
        MaterialPageRoute(builder: (_) => SatirEkrani(tablo: t, satir: satir, filtre: satir == null ? null : _filtre(satir))));
    if (kaydedildi == true) await _yukle();
  }

  Future<void> _sil(Map s) async {
    if (!await onayla(context, 'Silinsin mi?', t.ozet(s), evet: 'Sil')) return;
    try {
      await sunucu.sil('${t.ad}?${_filtre(s)}');
      await _yukle();
    } catch (e) {
      if (mounted) bildir(context, hataYazisi(e));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(t.baslik)),
        floatingActionButton: t.ekle
            ? FloatingActionButton(onPressed: () => _duzenle(), child: const Icon(Icons.add))
            : null,
        body: _satirlar == null
            ? const Center(child: CircularProgressIndicator())
            : ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 90), children: [
                for (final s in _satirlar!)
                  Card(
                    child: ListTile(
                      title: Text(t.ozet(s as Map)),
                      onTap: () => _duzenle(s),
                      trailing: t.sil
                          ? IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => _sil(s))
                          : null,
                    ),
                  ),
              ]),
      );
}

class SatirEkrani extends StatefulWidget {
  const SatirEkrani({super.key, required this.tablo, this.satir, this.filtre});
  final Tablo tablo;
  final Map? satir;
  final String? filtre;
  @override
  State<SatirEkrani> createState() => _SatirEkraniState();
}

class _SatirEkraniState extends State<SatirEkrani> {
  final _yazi = <String, TextEditingController>{};
  final _deger = <String, Object?>{};
  bool _mesgul = false;

  @override
  void initState() {
    super.initState();
    for (final a in widget.tablo.alanlar) {
      final v = widget.satir?[a.ad];
      if (a.tur == Tur.anahtar) {
        _deger[a.ad] = v ?? (a.ad == 'aktif' || a.ad == 'destek_acik');
      } else if (a.tur == Tur.secim) {
        _deger[a.ad] = v ?? (a.bos || a.secenekler.isEmpty ? null : a.secenekler.keys.first);
      } else {
        final metin = v == null
            ? (a.ad == 'yazi_rengi' ? '#171717' : '')
            : a.tur == Tur.zaman
                ? isodanIstanbul('$v')
                : a.tur == Tur.lira
                    ? '${(v as num) / 100}'.replaceAll(RegExp(r'\.0$'), '')
                    : '$v';
        _yazi[a.ad] = TextEditingController(text: metin);
      }
    }
  }

  @override
  void dispose() {
    for (final c in _yazi.values) {
      c.dispose();
    }
    super.dispose();
  }

  Object? _oku(Alan a) {
    if (a.tur == Tur.anahtar || a.tur == Tur.secim) {
      final v = _deger[a.ad];
      if (v == null && !a.bos) throw Hata('${a.etiket} seçilmeli.');
      return v;
    }
    final s = _yazi[a.ad]!.text.trim();
    if (s.isEmpty) {
      if (!a.bos) throw Hata('${a.etiket} boş olamaz.');
      // Metin sütunları boş yazı, diğerleri null kabul eder.
      return a.tur == Tur.metin || a.tur == Tur.uzun ? '' : null;
    }
    switch (a.tur) {
      case Tur.zaman:
        return istanbuldanIso(s) ?? (throw Hata('${a.etiket}: tarih anlaşılamadı.'));
      case Tur.tarih:
        if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(s)) throw Hata('${a.etiket}: YYYY-AA-GG yaz.');
        return s;
      case Tur.sayi:
        return int.tryParse(s) ?? (throw Hata('${a.etiket}: sayı yaz.'));
      case Tur.lira:
        final n = double.tryParse(s.replaceAll(',', '.'));
        if (n == null || n <= 0) throw Hata('${a.etiket}: geçerli bir tutar yaz.');
        return (n * 100).round();
      default:
        return s;
    }
  }

  Future<void> _kaydet() async {
    setState(() => _mesgul = true);
    try {
      final veri = <String, dynamic>{
        for (final a in widget.tablo.alanlar)
          if (widget.satir == null || !a.kilitli) a.ad: _oku(a),
      };
      if (widget.satir == null) {
        await sunucu.ekle(widget.tablo.ad, veri);
      } else {
        await destek.yonetimGuncelle('${widget.tablo.ad}?${widget.filtre}', veri);
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        bildir(context, hataYazisi(e));
        setState(() => _mesgul = false);
      }
    }
  }

  Future<void> _gorselSec(String alan) async {
    try {
      final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1600);
      if (x == null) return;
      setState(() => _mesgul = true);
      final adres = await destek.gorselYukle(await x.readAsBytes());
      _yazi[alan]!.text = adres;
    } catch (e) {
      if (mounted) bildir(context, hataYazisi(e));
    } finally {
      if (mounted) setState(() => _mesgul = false);
    }
  }

  Widget _alan(Alan a) {
    if (a.tur == Tur.anahtar) {
      return SwitchListTile(
          title: Text(a.etiket),
          value: _deger[a.ad] == true,
          onChanged: (v) => setState(() => _deger[a.ad] = v));
    }
    if (a.tur == Tur.secim) {
      final v = _deger[a.ad] as String?;
      return ListTile(
        title: Text(a.etiket),
        subtitle: DropdownButton<String>(
          isExpanded: true,
          value: a.secenekler.containsKey(v) ? v : null,
          items: [for (final s in a.secenekler.entries) DropdownMenuItem(value: s.key, child: Text(s.value))],
          onChanged: a.kilitli && widget.satir != null ? null : (x) => setState(() => _deger[a.ad] = x),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: TextField(
        controller: _yazi[a.ad],
        enabled: !(a.kilitli && widget.satir != null),
        maxLines: a.tur == Tur.uzun ? 3 : 1,
        keyboardType: a.tur == Tur.lira || a.tur == Tur.sayi ? TextInputType.number : null,
        decoration: InputDecoration(
          labelText: a.etiket,
          suffixIcon: a.tur == Tur.gorsel
              ? IconButton(icon: const Icon(Icons.upload), tooltip: 'Görsel yükle', onPressed: () => _gorselSec(a.ad))
              : null,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.satir == null ? 'Yeni kayıt' : 'Düzenle')),
        body: ListView(padding: const EdgeInsets.all(14), children: [
          if (_mesgul) const LinearProgressIndicator(),
          for (final a in widget.tablo.alanlar) _alan(a),
          const SizedBox(height: 10),
          FilledButton(onPressed: _mesgul ? null : _kaydet, child: const Text('Kaydet')),
        ]),
      );
}
