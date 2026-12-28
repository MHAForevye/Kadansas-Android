import 'package:flutter/material.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

import '../core/depo.dart';
import '../core/geo.dart';
import '../core/tema.dart';
import '../data/sunucu.dart';
import '../destek/susler.dart';
import '../routing/brouter.dart';
import '../routing/model.dart';

Future<void> _sikayet(BuildContext context, String tur, String id) async {
  final neden = await showDialog<String>(
    context: context,
    builder: (c) => SimpleDialog(title: const Text('Neden?'), children: [
      for (final n in const [
        'Uygunsuz içerik',
        'Kişisel bilgi var',
        'Yanıltıcı veya tehlikeli',
        'Diğer'
      ])
        SimpleDialogOption(
            onPressed: () => Navigator.pop(c, n), child: Text(n)),
    ]),
  );
  if (neden == null) return;
  try {
    await sunucu.rpc('sikayet_et', {'p_tur': tur, 'p_id': id, 'p_neden': neden});
    if (context.mounted) bildir(context, 'Şikayetin alındı.');
  } catch (e) {
    if (context.mounted) bildir(context, hataYazisi(e));
  }
}

/// Sunucudaki bir paylaşım veya rota için yazar satırı ve menü.
Widget _baslik(BuildContext context, Map veri, String tur, String alt,
    VoidCallback degisti) {
  final profil = (veri['profiles'] ?? const {}) as Map;
  final benim = veri['sahip'] == sunucu.kimlik;
  return ListTile(
    title: Row(children: [
      Flexible(child: Text('${profil['ad'] ?? 'Sürücü'}')),
      if (profil['onayli'] == true) ...const [
        SizedBox(width: 4),
        Icon(Icons.verified, color: mavi, size: 18, semanticLabel: 'Onaylı'),
      ],
    ]),
    subtitle: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (veri['sahip'] is String)
        YazarSuslari(kimlik: veri['sahip'] as String, ad: '${profil['ad'] ?? 'Sürücü'}'),
      Text(alt),
    ]),
    trailing: PopupMenuButton<String>(
      onSelected: (s) async {
        try {
          if (s == 'sikayet') {
            await _sikayet(context, tur, veri['id'] as String);
          } else if (s == 'engelle') {
            await sunucu.ekle('blocks', {'engellenen': veri['sahip']});
          } else {
            await sunucu.sil(
                '${tur == 'post' ? 'posts' : 'routes'}?id=eq.${veri['id']}');
            if (tur == 'post' && veri['foto'] != null) {
              await sunucu.fotoSil(veri['foto'] as String);
            }
          }
          degisti();
        } catch (e) {
          if (context.mounted) bildir(context, hataYazisi(e));
        }
      },
      itemBuilder: (_) => [
        if (!benim)
          const PopupMenuItem(value: 'sikayet', child: Text('Şikayet et')),
        if (!benim)
          const PopupMenuItem(value: 'engelle', child: Text('Engelle')),
        if (benim) const PopupMenuItem(value: 'sil', child: Text('Sil')),
      ],
    ),
  );
}

class PostKarti extends StatelessWidget {
  const PostKarti({super.key, required this.veri, required this.degisti});
  final Map veri;
  final VoidCallback degisti;

  @override
  Widget build(BuildContext context) => Card(
        clipBehavior: Clip.antiAlias,
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _baslik(context, veri, 'post', '${veri['yer_ad']}', degisti),
          if (veri['foto'] != null)
            Image.network(sunucu.fotoAdresi(veri['foto'] as String),
                headers: sunucu.basliklar,
                height: 220,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) =>
                    const Icon(Icons.broken_image_outlined)),
          if ('${veri['metin']}'.isNotEmpty)
            Padding(
                padding: const EdgeInsets.all(12),
                child: Text('${veri['metin']}')),
        ]),
      );
}

/// Paylaşılan rotanın en uzun parçası (ev bölgesi kesikleri birleştirilmez).
List<LatLng> _enUzunParca(dynamic cizgi) {
  var en = <LatLng>[];
  var enBoy = 0.0;
  for (final p in cizgi as List) {
    final l = (p as List).map(llOku).toList();
    final boy = cizgiUzunlugu(l);
    if (boy > enBoy) {
      en = l;
      enBoy = boy;
    }
  }
  return en;
}

class AkisSekmesi extends StatefulWidget {
  const AkisSekmesi({super.key});
  @override
  State<AkisSekmesi> createState() => _AkisSekmesiState();
}

class _AkisSekmesiState extends State<AkisSekmesi> {
  List<Map> _akis = [];
  String? _hata;
  bool _yukleniyor = false;

  @override
  void initState() {
    super.initState();
    _yukle();
  }

  Future<void> _yukle() async {
    if (!sunucu.hazir || _yukleniyor) return;
    setState(() => _yukleniyor = true);
    try {
      const ortak = 'select=*,profiles(ad,onayli)&order=olusturma.desc&limit=40';
      final postlar = await sunucu.sec('posts?$ortak');
      final rotalar = await sunucu.sec('routes?$ortak');
      final tum = <Map>[
        for (final p in postlar) p as Map,
        for (final r in rotalar) r as Map,
      ]..sort((a, b) => '${b['olusturma']}'.compareTo('${a['olusturma']}'));
      if (mounted) {
        setState(() {
          _akis = tum;
          _hata = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _hata = hataYazisi(e));
    } finally {
      if (mounted) setState(() => _yukleniyor = false);
    }
  }

  Widget _rotaKarti(Map r) {
    final km = mesafeYazisi((r['mesafe'] as num).toDouble());
    return Card(
      child: Column(children: [
        _baslik(context, r, 'route', 'Rota: ${r['ad']} · $km', _yukle),
        TextButton.icon(
          icon: const Icon(Icons.bookmark_add_outlined),
          label: const Text('Rotalarıma kaydet'),
          onPressed: () async {
            final cizgi = _enUzunParca(r['cizgi']);
            if (cizgi.length < 2) return;
            final rota = cizgidenRota('${r['ad']}', cizgi);
            // Aynı kimlik: herkes bu rotanın ortak albümünü görür.
            await depo.rotaEkle(Rota.fromJson(rota.toJson()..['id'] = r['id']));
            if (mounted) bildir(context, 'Kaydedildi.');
          },
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!sunucu.hazir) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
              'Akış, başkalarının paylaştığı rota ve anıları gösterir.\n'
              'Bunun için sunucunun kurulması gerekiyor (OKU.md).',
              textAlign: TextAlign.center),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _yukle,
      child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(12),
          children: [
            if (_yukleniyor) const LinearProgressIndicator(),
            if (_hata != null) Text(_hata!),
            if (!_yukleniyor && _akis.isEmpty && _hata == null)
              const Text('Henüz paylaşım yok.'),
            for (final v in _akis)
              v.containsKey('cizgi')
                  ? _rotaKarti(v)
                  : PostKarti(veri: v, degisti: _yukle),
          ]),
    );
  }
}
