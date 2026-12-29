import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:path_provider/path_provider.dart';

import '../core/depo.dart';
import '../core/geo.dart';
import '../core/kadansas_ui.dart';
import '../core/tema.dart';
import '../data/sunucu.dart';
import '../privacy/gizlilik.dart';
import '../ride/konum.dart';
import '../routing/model.dart';
import 'akis.dart';

const gorunurlukAdlari = {
  'ben': 'Sadece ben',
  'grup': 'Grubum',
  'herkes': 'Herkes',
};

class AlbumSekmesi extends StatelessWidget {
  const AlbumSekmesi({super.key});

  Future<void> _ekle(BuildContext context) async {
    final secim = await showModalBottomSheet<List<String>>(
      context: context,
      builder: (s) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          ListTile(
              leading: const KadansasIcon('gps', size: 28),
              title: const Text('Bulunduğum yer'),
              onTap: () => Navigator.pop(s, ['nokta', '', 'Yol üstü'])),
          for (final r in depo.rotalar)
            ListTile(
                leading: const KadansasIcon('route', size: 28),
                title: Text(r.ad),
                onTap: () => Navigator.pop(s, ['rota', r.id, r.ad])),
          for (final n in depo.noktalar)
            ListTile(
                leading: const KadansasIcon('location', size: 28),
                title: Text(n.ad),
                onTap: () => Navigator.pop(s, ['istasyon', n.id, n.ad])),
        ]),
      ),
    );
    if (secim == null || !context.mounted) return;
    var id = secim[1];
    LatLng? konum;
    if (secim[0] == 'nokta') {
      try {
        konum = konumdan(await simdikiKonum());
      } catch (e) {
        if (context.mounted) bildir(context, hataYazisi(e));
        return;
      }
      id = 'g${konum.latitude.toStringAsFixed(3)}'
          '_${konum.longitude.toStringAsFixed(3)}';
    } else if (secim[0] == 'istasyon') {
      for (final n in depo.noktalar) {
        if (n.id == id) konum = n.yer;
      }
    }
    if (!context.mounted) return;
    await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => PaylasimEkle(
                tur: secim[0], id: id, ad: secim[2], konum: konum)));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: depo,
        builder: (context, _) {
          final yerler = <String, List<Map<String, dynamic>>>{};
          for (final p in depo.paylasimlar) {
            yerler.putIfAbsent(p['yer_id'] as String, () => []).add(p);
          }
          return ListView(padding: const EdgeInsets.all(12), children: [
            const KadansasEyebrow('Kadansas · Albüm'),
            const SizedBox(height: 8),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(56)),
              icon: const KadansasIcon('album', size: 28),
              label: const Text('Fotoğraf / not ekle'),
              onPressed: () => _ekle(context),
            ),
            const SizedBox(height: 12),
            if (yerler.isEmpty) const Text('İlk anını ekle.'),
            for (final l in yerler.values)
              Card(
                child: ListTile(
                  leading: _kucukResim(l),
                  title: Text(l.first['yer_ad'] as String),
                  subtitle: Text('${l.length} paylaşım'),
                  onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => YerAlbumu(
                              tur: l.first['tur'] as String,
                              id: l.first['yer_id'] as String,
                              ad: l.first['yer_ad'] as String,
                              konum: l.first['konum'] == null
                                  ? null
                                  : llOku(l.first['konum'])))),
                ),
              ),
          ]);
        },
      );

  Widget _kucukResim(List<Map<String, dynamic>> l) {
    for (final p in l) {
      if (p['dosya'] != null) {
        return Image.file(File(p['dosya'] as String),
            width: 56,
            height: 56,
            fit: BoxFit.cover,
            cacheWidth: 160,
            errorBuilder: (_, __, ___) => const KadansasIcon('album', size: 28));
      }
    }
    return const KadansasIcon('album', size: 32);
  }
}

/// Bir istasyonun ya da rotanın albümü.
class YerAlbumu extends StatefulWidget {
  const YerAlbumu(
      {super.key,
      required this.tur,
      required this.id,
      required this.ad,
      this.konum});
  final String tur, id, ad;
  final LatLng? konum;
  @override
  State<YerAlbumu> createState() => _YerAlbumuState();
}

class _YerAlbumuState extends State<YerAlbumu> {
  List _digerleri = [];
  String? _hata;

  @override
  void initState() {
    super.initState();
    _yukle();
  }

  Future<void> _yukle() async {
    if (!sunucu.hazir) return;
    try {
      final l = await sunucu.sec('posts?select=*,profiles(ad,onayli)'
          '&yer_id=eq.${Uri.encodeQueryComponent(widget.id)}'
          '&order=olusturma.desc&limit=60');
      if (mounted) {
        setState(() => _digerleri =
            l.where((p) => p['sahip'] != sunucu.kimlik).toList());
      }
    } catch (e) {
      if (mounted) setState(() => _hata = hataYazisi(e));
    }
  }

  Future<void> _sil(Map<String, dynamic> p) async {
    final evet = await onayla(context, 'Silinsin mi?',
        'Fotoğraf ve not kalıcı olarak silinir.',
        evet: 'Sil');
    if (!evet) return;
    try {
      if (p['gorunurluk'] != 'ben') {
        await sunucu.sil('posts?id=eq.${p['id']}');
        if (p['uzak_foto'] != null) {
          await sunucu.fotoSil(p['uzak_foto'] as String);
        }
      }
      if (p['dosya'] != null) {
        final f = File(p['dosya'] as String);
        if (await f.exists()) await f.delete();
      }
      await depo.paylasimSil(p['id'] as String);
    } catch (e) {
      if (mounted) bildir(context, hataYazisi(e));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.ad)),
        body: ListenableBuilder(
          listenable: depo,
          builder: (context, _) {
            final benim = depo.paylasimlar
                .where((p) => p['yer_id'] == widget.id)
                .toList();
            final kisiler = <dynamic>{
              if (benim.isNotEmpty) sunucu.kimlik ?? 'ben',
              for (final p in _digerleri) p['sahip'],
            }.length;
            final foto = benim.where((p) => p['dosya'] != null).length +
                _digerleri.where((p) => p['foto'] != null).length;
            return ListView(padding: const EdgeInsets.all(12), children: [
              Text('$kisiler sürücü · $foto foto'),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: () async {
                  await Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => PaylasimEkle(
                              tur: widget.tur,
                              id: widget.id,
                              ad: widget.ad,
                              konum: widget.konum)));
                },
                child: const Text('Foto / not ekle'),
              ),
              for (final p in benim)
                Card(
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (p['dosya'] != null)
                          Image.file(File(p['dosya'] as String),
                              height: 220,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) =>
                                  const Icon(Icons.broken_image_outlined)),
                        ListTile(
                          title: Text(p['metin'] as String),
                          subtitle: Text(gorunurlukAdlari[p['gorunurluk']]!),
                          trailing: IconButton(
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () => _sil(p)),
                        ),
                      ]),
                ),
              if (_hata != null) Text(_hata!),
              for (final p in _digerleri)
                PostKarti(veri: p as Map, degisti: _yukle),
            ]);
          },
        ),
      );
}

class PaylasimEkle extends StatefulWidget {
  const PaylasimEkle(
      {super.key,
      required this.tur,
      required this.id,
      required this.ad,
      this.konum});
  final String tur, id, ad;
  final LatLng? konum;
  @override
  State<PaylasimEkle> createState() => _PaylasimEkleState();
}

class _PaylasimEkleState extends State<PaylasimEkle> {
  final _not = TextEditingController();
  Uint8List? _foto;
  String _gorunurluk = 'ben';
  bool _mesgul = false;

  @override
  void dispose() {
    _not.dispose();
    super.dispose();
  }

  Future<void> _sec(ImageSource kaynak) async {
    try {
      final x = await ImagePicker()
          .pickImage(source: kaynak, maxWidth: 2000, imageQuality: 90);
      if (x == null) return;
      setState(() => _mesgul = true);
      // Konum bilgisi (EXIF) burada silinir.
      final temiz = await compute(temizFoto, await x.readAsBytes());
      if (mounted) setState(() => _foto = temiz);
    } catch (e) {
      if (mounted) bildir(context, hataYazisi(e));
    } finally {
      if (mounted) setState(() => _mesgul = false);
    }
  }

  Future<void> _kaydet() async {
    final metin = _not.text.trim();
    if (_foto == null && metin.isEmpty) {
      bildir(context, 'Bir fotoğraf ya da not ekle.');
      return;
    }
    setState(() => _mesgul = true);
    try {
      var gorunurluk = _gorunurluk;
      LatLng? burada;
      if (gorunurluk != 'ben') {
        try {
          burada = konumdan(await simdikiKonum());
        } catch (_) {}
        final yer = widget.konum;
        final ugradi = widget.tur == 'nokta' ||
            depo.ziyaretler.contains(widget.id) ||
            (burada != null && yer != null && mesafe(burada, yer) <= 50);
        if (!ugradi) {
          throw const Hata(
              'Ortak albüme eklemek için oradan en az 50 m yakından geçmiş olmalısın.');
        }
        final evYakini = (burada != null && evde(burada)) ||
            (yer != null && evde(yer));
        if (evYakini) {
          if (widget.tur == 'nokta') {
            throw const Hata(
                'Ev bölgesindeki bir an paylaşılamaz. "Sadece ben" olarak kaydedebilirsin.');
          }
          if (!mounted) return;
          final devam = await onayla(context, 'Ev bölgene yakın',
              'Fotoğraf veya not evinin çevresini belli edebilir. Paylaşılsın mı?',
              evet: 'Paylaş');
          if (!devam) {
            setState(() => _mesgul = false);
            return;
          }
        }
      }

      final id = '${depo.cihaz.substring(0, 6)}${yeniKimlik()}';
      String? dosya, uzakFoto, uyari;
      final foto = _foto;
      if (foto != null) {
        final klasor = await getApplicationDocumentsDirectory();
        dosya = '${klasor.path}/foto_$id.jpg';
        await File(dosya).writeAsBytes(foto);
      }
      final yer = widget.konum;
      if (gorunurluk != 'ben') {
        try {
          if (foto != null) {
            uzakFoto = await sunucu.fotoYukle('$id.jpg', foto);
          }
          final gizliYer = yer == null || evde(yer);
          await sunucu.ekle('posts', {
            'id': id,
            'yer_turu': widget.tur,
            'yer_id': widget.id,
            'yer_ad': widget.ad,
            'lat': gizliYer ? null : yer?.latitude,
            'lon': gizliYer ? null : yer?.longitude,
            'foto': uzakFoto,
            'metin': metin,
            'gorunurluk': gorunurluk,
          });
        } catch (e) {
          if (uzakFoto != null) {
            try {
              await sunucu.fotoSil(uzakFoto);
              uzakFoto = null;
            } catch (_) {}
          }
          gorunurluk = 'ben';
          uyari = 'Telefona kaydedildi ama paylaşılamadı: ${hataYazisi(e)}';
        }
      }
      await depo.paylasimEkle({
        'id': id,
        'tur': widget.tur,
        'yer_id': widget.id,
        'yer_ad': widget.ad,
        'konum': yer == null ? null : llJson(yer),
        'dosya': dosya,
        'uzak_foto': uzakFoto,
        'metin': metin,
        'gorunurluk': gorunurluk,
      });
      if (!mounted) return;
      if (uyari != null) bildir(context, uyari);
      Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        bildir(context, hataYazisi(e));
        setState(() => _mesgul = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.ad)),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          if (_mesgul) const LinearProgressIndicator(),
          if (_foto != null) Image.memory(_foto!, height: 240),
          Row(children: [
            Expanded(
                child: OutlinedButton.icon(
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: const Text('Kamera'),
                    onPressed: () => _sec(ImageSource.camera))),
            const SizedBox(width: 8),
            Expanded(
                child: OutlinedButton.icon(
                    icon: const KadansasIcon('album', size: 26),
                    label: const Text('Galeri'),
                    onPressed: () => _sec(ImageSource.gallery))),
          ]),
          TextField(
              controller: _not,
              maxLength: 280,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Not')),
          const Text('Kim görsün?'),
          Wrap(spacing: 8, children: [
            for (final g in gorunurlukAdlari.entries)
              ChoiceChip(
                label: Text(g.value),
                selected: _gorunurluk == g.key,
                onSelected: g.key != 'ben' && !sunucu.hazir
                    ? null
                    : (_) => setState(() => _gorunurluk = g.key),
              ),
          ]),
          if (_gorunurluk != 'ben')
            const Text(
                'Fotoğrafın konum bilgisi silinir. Arka plandaki ev, plaka ve yüzlere dikkat et.',
                style: TextStyle(fontSize: 12)),
          const SizedBox(height: 16),
          FilledButton(
              onPressed: _mesgul ? null : _kaydet,
              child: const Text('Kaydet')),
        ]),
      );
}
