import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../core/kadansas_ui.dart';
import '../core/tema.dart';
import 'bisiklet_cizimi.dart';
import 'garaj_3d_gorunum.dart';
import 'garaj_3d_sahne.dart';
import 'garaj_model.dart';

const _garajDemoAileleri = <GarajSecenek>[
  GarajSecenek('road', 'Yol / gravel'),
  GarajSecenek('mountain', 'Dağ / arazi'),
  GarajSecenek('city', 'Şehir / günlük'),
  GarajSecenek('electric', 'Elektrikli'),
  GarajSecenek('special', 'Tandem / özel tasarım'),
  GarajSecenek('other', 'Diğer'),
];

const _garajRenkleri = <String>[
  '#4D83C5', '#E56F65', '#315B4B', '#F1CF9B',
  '#252A32', '#F8F4EC', '#8F6BB3', '#E0A04B',
  '#7B9C9B', '#B8B8B8', '#D65E83', '#6F7F36',
];

Color _renk(String hex) {
  final temiz = hex.replaceFirst('#', '');
  return Color(int.parse('FF$temiz', radix: 16));
}

String _secenekAdi(List<GarajSecenek> secenekler, String id) {
  for (final e in secenekler) {
    if (e.id == id) return e.ad;
  }
  return id;
}

class GarajEkrani extends StatefulWidget {
  const GarajEkrani({super.key});

  @override
  State<GarajEkrani> createState() => _GarajEkraniState();
}

class _GarajEkraniState extends State<GarajEkrani> {
  List<GarajBisikleti> _bisikletler = [];

  @override
  void initState() {
    super.initState();
    _yenile();
  }

  void _yenile() {
    if (mounted) setState(() => _bisikletler = GarajVeri.bisikletler);
  }

  Future<void> _editorAc({GarajBisikleti? bisiklet, bool fotografDemo = false, bool yolBisikleti = false}) async {
    final sonuc = await Navigator.push<GarajBisikleti>(
      context,
      MaterialPageRoute(
        builder: (_) => BisikletDuzenleyici(
          mevcut: bisiklet,
          fotografDemo: fotografDemo,
          yolBisikleti: yolBisikleti,
          ilkBisiklet: _bisikletler.isEmpty,
        ),
      ),
    );
    if (sonuc != null) {
      await GarajVeri.ekleVeyaGuncelle(sonuc);
      _yenile();
    }
  }

  Future<void> _anaYap(GarajBisikleti b) async {
    await GarajVeri.anaYap(b.id);
    _yenile();
  }

  Future<void> _kopyala(GarajBisikleti b) async {
    final kopya = b.copyWith(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      ad: '${b.ad} (kopya)',
      ana: false,
      olusturulma: DateTime.now().toIso8601String(),
      guncellenme: DateTime.now().toIso8601String(),
    );
    await GarajVeri.ekleVeyaGuncelle(kopya);
    _yenile();
  }

  Future<void> _sil(GarajBisikleti b) async {
    final onay = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Bisiklet silinsin mi?'),
        content: Text('“${b.ad}” garajından kaldırılacak.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Sil')),
        ],
      ),
    );
    if (onay == true) {
      await GarajVeri.sil(b.id);
      _yenile();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Bisiklet garajım')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            const KadansasEyebrow('Kendi tasarım alanın'),
            const SizedBox(height: 8),
            KadansasPanel(
              color: maviKoyu,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Bisikletini veya hayalindeki bisikleti oluştur.',
                    style: TextStyle(color: Colors.white, fontSize: 21, height: 1.2, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Bir fotoğrafı örnek olarak ekleyebilir ya da listeden başlayabilirsin. Renkleri ve parçaları sen seçersin. Ana bisikletinin rengi haritadaki bisiklet konum işaretine yansır.',
                    style: TextStyle(color: Colors.white.withOpacity(.9), fontSize: 13, height: 1.35),
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: amber, foregroundColor: asfalt),
                    onPressed: () => _editorAc(yolBisikleti: true),
                    icon: const Icon(Icons.threed_rotation),
                    label: const Text('3B yol bisikleti tasarla'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: asfalt,
                      side: const BorderSide(color: Colors.white, width: 1.2),
                    ),
                    onPressed: () => _editorAc(fotografDemo: true),
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: const Text('Fotoğrafla başla · DEMO'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: asfalt,
                      side: const BorderSide(color: Colors.white, width: 1.2),
                    ),
                    onPressed: () => _editorAc(),
                    icon: const Icon(Icons.build_outlined),
                    label: const Text('Listeden kendim oluştur'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                const Expanded(child: Text('Bisikletlerim', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800))),
                Text('${_bisikletler.length}', style: const TextStyle(color: gri, fontWeight: FontWeight.w800)),
              ],
            ),
            const SizedBox(height: 8),
            if (_bisikletler.isEmpty)
              const KadansasPanel(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 18),
                  child: Column(
                    children: [
                      Icon(Icons.pedal_bike, size: 48, color: maviKoyu),
                      SizedBox(height: 8),
                      Text('Garajın henüz boş.', style: TextStyle(fontWeight: FontWeight.w800)),
                      SizedBox(height: 4),
                      Text('İlk bisikletini ekleyerek başlayabilirsin.', textAlign: TextAlign.center, style: TextStyle(color: gri)),
                    ],
                  ),
                ),
              ),
            for (final b in _bisikletler) _bisikletKarti(b),
            const SizedBox(height: 12),
            const Text(
              'Not: 3B önizleme şimdilik yarış yol bisikletinde var; diğer tipler 2B şema kullanır. Fotoğraf eşleştirme DEMO’dur; fotoğraftan birebir 3B model çıkarılmaz.',
              style: TextStyle(color: gri, fontSize: 12, height: 1.35),
            ),
          ],
        ),
      );

  Widget _bisikletKarti(GarajBisikleti b) => Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 124,
                    height: 108,
                    decoration: BoxDecoration(color: kagit, borderRadius: BorderRadius.circular(14)),
                    padding: const EdgeInsets.all(6),
                    child: BisikletCizimi(
                      kadroRengi: _renk(b.kadroRengi),
                      ikincilRenk: _renk(b.ikincilRenk),
                      jantRengi: _renk(b.jantRengi),
                      yanakRengi: _renk(b.yanakRengi),
                      gidonBandiRengi: _renk(b.gidonBandiRengi),
                      seleRengi: _renk(b.seleRengi),
                      fren: b.fren,
                      jantTipi: b.jantTipi,
                      masaTipi: b.masaTipi,
                      aktarma: b.aktarma,
                      pedal: b.pedal,
                      tip: b.tip,
                      gidon: b.gidon,
                      sele: b.sele,
                      teker: b.teker,
                      aksesuarlar: b.aksesuarlar,
                      compact: true,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(b.ad, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                        const SizedBox(height: 3),
                        Text('${_secenekAdi(garajBisikletTipleri, b.tip)}${garaj3dVar(b.tip) ? ' · 3B' : ''}', style: const TextStyle(color: gri, fontSize: 12)),
                        const SizedBox(height: 3),
                        Text(_kaynakAdi(b.kaynak), style: const TextStyle(color: gri, fontSize: 11)),
                        const SizedBox(height: 8),
                        if (b.ana) const Chip(avatar: Icon(Icons.star, size: 15), label: Text('Haritadaki bisiklet'), visualDensity: VisualDensity.compact),
                        if (!b.ana) TextButton.icon(onPressed: () => _anaYap(b), icon: const Icon(Icons.star_border, size: 17), label: const Text('Ana bisiklet yap')),
                      ],
                    ),
                  ),
                ],
              ),
              const Divider(height: 20),
              Row(
                children: [
                  Expanded(child: Text('${_secenekAdi(garajGidonlar, b.gidon)} · ${_secenekAdi(garajTekerler, b.teker)}', style: const TextStyle(fontSize: 11, color: gri), maxLines: 1, overflow: TextOverflow.ellipsis)),
                  TextButton.icon(onPressed: () => _editorAc(bisiklet: b), icon: const Icon(Icons.tune, size: 18), label: const Text('Düzenle')),
                  PopupMenuButton<String>(
                    tooltip: 'Diğer işlemler',
                    onSelected: (v) { if (v == 'copy') _kopyala(b); if (v == 'delete') _sil(b); },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'copy', child: Text('Kopyasını oluştur')),
                      PopupMenuItem(value: 'delete', child: Text('Sil')),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      );
}

String _kaynakAdi(String kaynak) => switch (kaynak) {
  'dream' => 'Hayalimdeki bisiklet',
  'concept' => 'Konsept tasarım',
  _ => 'Kendi bisikletim',
};

class BisikletDuzenleyici extends StatefulWidget {
  const BisikletDuzenleyici({super.key, this.mevcut, this.fotografDemo = false, this.ilkBisiklet = false, this.yolBisikleti = false});

  final GarajBisikleti? mevcut;
  final bool fotografDemo;
  final bool ilkBisiklet;
  /// Yeni tasarım 3B modele uyan yol bisikleti parçalarıyla başlar.
  final bool yolBisikleti;

  @override
  State<BisikletDuzenleyici> createState() => _BisikletDuzenleyiciState();
}

class _BisikletDuzenleyiciState extends State<BisikletDuzenleyici> {
  late final TextEditingController _ad;
  late String _tip, _kadroRengi, _ikincilRenk, _jantRengi, _yanakRengi, _gidonBandiRengi, _seleRengi;
  late String _gidon, _sele, _teker, _fren, _jantTipi, _masaTipi, _aktarma, _pedal, _kaynak;
  late bool _fotografDemoKullanildi;
  String _fotoAilesi = 'city';
  late List<String> _aksesuarlar;
  XFile? _fotograf;
  bool _kaydediyor = false;
  late String _yuzey;
  bool _ucBoyut = true;

  @override
  void initState() {
    super.initState();
    final b = widget.mevcut;
    final yol = widget.yolBisikleti && b == null;
    _ad = TextEditingController(text: b?.ad ?? 'Yeni bisiklet');
    _tip = b?.tip ?? (yol ? 'road_race' : 'city_hybrid');
    _kadroRengi = b?.kadroRengi ?? '#4D83C5';
    _ikincilRenk = b?.ikincilRenk ?? '#F1CF9B';
    _jantRengi = b?.jantRengi ?? '#D4D8DE';
    _yanakRengi = b?.yanakRengi ?? '#252A32';
    _gidonBandiRengi = b?.gidonBandiRengi ?? '#252A32';
    _seleRengi = b?.seleRengi ?? '#252A32';
    _gidon = b?.gidon ?? (yol ? 'drop' : 'flat');
    _sele = b?.sele ?? (yol ? 'race' : 'comfort');
    _teker = b?.teker ?? '700c';
    _fren = b?.fren ?? 'disc_mech';
    _jantTipi = b?.jantTipi ?? 'spoked';
    _masaTipi = b?.masaTipi ?? 'rigid';
    _aktarma = b?.aktarma ?? 'road';
    _pedal = b?.pedal ?? 'flat';
    _kaynak = b?.kaynak ?? 'dream';
    _fotografDemoKullanildi = b?.fotografDemoKullanildi ?? false;
    _aksesuarlar = [...?b?.aksesuarlar];
    if (yol) _aksesuarlar.add('bottle');
    _yuzey = b?.yuzey ?? 'gloss';
    if (widget.fotografDemo && b == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _fotografMenu();
      });
    }
  }

  @override
  void dispose() {
    _ad.dispose();
    super.dispose();
  }

  Future<void> _fotografMenu() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (c) => SafeArea(
        child: Wrap(children: [
          ListTile(leading: const Icon(Icons.camera_alt_outlined), title: const Text('Fotoğraf çek'), onTap: () => Navigator.pop(c, ImageSource.camera)),
          ListTile(leading: const Icon(Icons.photo_library_outlined), title: const Text('Galeriden seç'), onTap: () => Navigator.pop(c, ImageSource.gallery)),
        ]),
      ),
    );
    if (source == null) return;
    try {
      final file = await ImagePicker().pickImage(source: source, imageQuality: 82, maxWidth: 1800);
      if (file != null && mounted) setState(() { _fotograf = file; _fotografDemoKullanildi = true; });
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Fotoğraf açılamadı. Tekrar deneyebilirsin.')));
    }
  }

  void _renkSec(bool ikincil, String renk) => setState(() {
        if (ikincil) {
          _ikincilRenk = renk;
        } else {
          _kadroRengi = renk;
        }
      });

  List<GarajSecenek> get _fotoDemoOnerileri {
    final ids = switch (_fotoAilesi) {
      'road' => const ['road_race', 'gravel', 'touring'],
      'mountain' => const ['mtb_hardtail', 'fatbike', 'custom'],
      'city' => const ['city_hybrid', 'step_through', 'folding'],
      'electric' => const ['e_city', 'city_hybrid', 'mtb_hardtail'],
      'special' => const ['tandem_road', 'rear_seat', 'trike'],
      _ => const ['custom', 'cruiser', 'bmx'],
    };
    return [
      for (final id in ids)
        for (final option in garajBisikletTipleri)
          if (option.id == id) option,
    ];
  }

  /// Ekrandaki seçimlerin anlık hali; önizleme ve kayıt aynı veriyi kullanır.
  GarajBisikleti get _taslak => GarajBisikleti(
        id: widget.mevcut?.id ?? 'taslak',
        ad: _ad.text,
        tip: _tip,
        kadroRengi: _kadroRengi,
        ikincilRenk: _ikincilRenk,
        jantRengi: _jantRengi,
        yanakRengi: _yanakRengi,
        gidonBandiRengi: _gidonBandiRengi,
        seleRengi: _seleRengi,
        jantTipi: _jantTipi,
        masaTipi: _masaTipi,
        aktarma: _aktarma,
        pedal: _pedal,
        gidon: _gidon,
        sele: _sele,
        teker: _teker,
        fren: _fren,
        aksesuarlar: List.of(_aksesuarlar),
        ana: widget.mevcut?.ana ?? widget.ilkBisiklet,
        kaynak: _kaynak,
        fotografDemoKullanildi: _fotografDemoKullanildi,
        yuzey: _yuzey,
      );

  Future<void> _kaydet() async {
    final isim = _ad.text.trim();
    if (isim.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Bisikletine bir isim ver.')));
      return;
    }
    setState(() => _kaydediyor = true);
    final onceki = widget.mevcut;
    final simdi = DateTime.now().toIso8601String();
    final bike = _taslak.copyWith(
      id: onceki?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
      ad: isim,
      olusturulma: onceki?.olusturulma.isNotEmpty == true ? onceki!.olusturulma : simdi,
      guncellenme: simdi,
    );
    if (mounted) Navigator.pop(context, bike);
  }

  Widget _onizleme(double yukseklik) {
    final taslak = _taslak;
    final ucBoyutVar = garaj3dVar(_tip);
    final ucBoyut = ucBoyutVar && _ucBoyut;
    final saydamVar = ucBoyut && garaj3dSaydamlar(taslak).isNotEmpty;
    return Container(
      height: yukseklik,
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 6),
      decoration: BoxDecoration(
        color: kagit,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: asfalt, width: 1.6),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 8, 0),
            child: Row(children: [
              Expanded(
                child: Text(
                  saydamVar ? 'Saydam parçanın 3B modeli henüz yok' : (ucBoyut ? '3B önizleme' : '2B şema'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                ),
              ),
              if (ucBoyutVar) ...[
                ChoiceChip(
                  label: const Text('3B'),
                  selected: _ucBoyut,
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) => setState(() => _ucBoyut = true),
                ),
                const SizedBox(width: 6),
                ChoiceChip(
                  label: const Text('2B'),
                  selected: !_ucBoyut,
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) => setState(() => _ucBoyut = false),
                ),
              ] else
                TextButton(
                  onPressed: () => setState(() {
                    _tip = 'road_race';
                    _ucBoyut = true;
                  }),
                  child: const Text('Yol bisikletine geç (3B)'),
                ),
            ]),
          ),
          Expanded(
            child: ucBoyut
                ? Garaj3dGorunum(bisiklet: taslak)
                : Padding(
                    padding: const EdgeInsets.all(8),
                    child: FittedBox(
                      child: SizedBox(
                        width: 340,
                        child: BisikletCizimi(
                          kadroRengi: _renk(_kadroRengi),
                          ikincilRenk: _renk(_ikincilRenk),
                          jantRengi: _renk(_jantRengi),
                          yanakRengi: _renk(_yanakRengi),
                          gidonBandiRengi: _renk(_gidonBandiRengi),
                          seleRengi: _renk(_seleRengi),
                          fren: _fren,
                          jantTipi: _jantTipi,
                          masaTipi: _masaTipi,
                          aktarma: _aktarma,
                          pedal: _pedal,
                          tip: _tip,
                          gidon: _gidon,
                          sele: _sele,
                          teker: _teker,
                          aksesuarlar: List.of(_aksesuarlar),
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _eksikBilgisi() {
    final taslak = _taslak;
    final saydam = garaj3dSaydamlar(taslak);
    final yok = garaj3dGorunmeyenler(taslak);
    if (!garaj3dVar(_tip) || !_ucBoyut || (saydam.isEmpty && yok.isEmpty)) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        [
          if (saydam.isNotEmpty) '3B modeli henüz olmayanlar (standart parça saydam gösterilir): ${saydam.join(', ')}.',
          if (yok.isNotEmpty) '3B’de gösterilmeyenler: ${yok.join(', ')}.',
          'Seçimlerin yine kaydedilir.',
        ].join('\n'),
        style: const TextStyle(color: gri, fontSize: 12, height: 1.35),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.mevcut == null ? 'Bisiklet oluştur' : 'Bisikleti düzenle')),
        body: LayoutBuilder(
          builder: (context, alan) {
            // Klavye açıkken veya çok kısa ekranda önizleme gizlenir.
            final goster = alan.maxHeight >= 420;
            final yukseklik = (alan.maxHeight * 0.44).clamp(210.0, 380.0).toDouble();
            return Column(
              children: [
                Visibility(
                  visible: goster,
                  maintainState: true,
                  child: _onizleme(yukseklik),
                ),
                Expanded(child: _secenekListesi()),
              ],
            );
          },
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
            child: Row(children: [
              OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('Vazgeç')),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: _kaydediyor ? null : _kaydet,
                  icon: const Icon(Icons.save_outlined),
                  label: Text(_kaydediyor ? 'Kaydediliyor…' : 'Garaja kaydet'),
                ),
              ),
            ]),
          ),
        ),
      );

  Widget _secenekListesi() => ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            _eksikBilgisi(),
            const Text('Bu tasarım neyi temsil ediyor?', style: TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 7),
            Wrap(spacing: 7, runSpacing: 4, children: [
              for (final sec in const [('owned', 'Kendi bisikletim'), ('dream', 'Hayalimdeki bisiklet'), ('concept', 'Konsept tasarım')])
                ChoiceChip(
                  label: Text(sec.$2),
                  selected: _kaynak == sec.$1,
                  onSelected: (_) => setState(() => _kaynak = sec.$1),
                ),
            ]),
            const SizedBox(height: 12),
            TextField(
              controller: _ad,
              maxLength: 30,
              decoration: const InputDecoration(labelText: 'Bisikletin adı', hintText: 'Örn. Sahil turu'),
            ),
            const SizedBox(height: 8),
            _secimAlani('Bisiklet tipi', _tip, garajBisikletTipleri, (v) => setState(() => _tip = v)),
            const SizedBox(height: 14),
            Row(children: [
              const Expanded(child: Text('Fotoğraf referansı', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
              const Chip(label: Text('DEMO'), visualDensity: VisualDensity.compact),
            ]),
            const SizedBox(height: 4),
            const Text(
              'Fotoğrafın, sana yakın bir başlangıç seçmene yardımcı olur. Birebir 3B kopya oluşturmaz. Önerilen modeli ve bütün parçaları değiştirebilir, hatta hayalindeki bisikleti tasarlayabilirsin.',
              style: TextStyle(color: gri, fontSize: 12, height: 1.35),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _fotografMenu,
              icon: const Icon(Icons.add_photo_alternate_outlined),
              label: Text(_fotograf == null ? 'Fotoğraf seç veya çek' : 'Fotoğrafı değiştir'),
            ),
            if (_fotograf != null) ...[
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.file(File(_fotograf!.path), height: 180, width: double.infinity, fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const SizedBox(height: 72, child: Center(child: Text('Fotoğraf önizlemesi açılamadı.')))),
              ),
              Align(alignment: Alignment.centerRight, child: TextButton.icon(onPressed: () => setState(() => _fotograf = null), icon: const Icon(Icons.close, size: 16), label: const Text('Fotoğrafı kaldır'))),
            ],
            if (_fotograf != null) ...[
              const SizedBox(height: 12),
              const Text('Fotoğraftan sonra bisiklet ailesini sen seç', style: TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              const Text('Fotoğraf otomatik analiz edilmez. Seçtiğin aileden en fazla üç örnek gösterilir; bunlar yalnızca başlangıç önerisidir.', style: TextStyle(color: gri, fontSize: 12, height: 1.35)),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: _fotoAilesi,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Bisiklet ailesi'),
                items: [for (final e in _garajDemoAileleri) DropdownMenuItem(value: e.id, child: Text(e.ad))],
                onChanged: (v) { if (v != null) setState(() => _fotoAilesi = v); },
              ),
              const SizedBox(height: 8),
              for (final option in _fotoDemoOnerileri)
                Card(
                  margin: const EdgeInsets.only(bottom: 5),
                  child: ListTile(
                    dense: true,
                    title: Text(option.ad, style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: const Text('Örnek başlangıç modeli'),
                    trailing: Icon(_tip == option.id ? Icons.check_circle : Icons.chevron_right, color: _tip == option.id ? mavi : gri),
                    onTap: () => setState(() => _tip = option.id),
                  ),
                ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => setState(() => _tip = 'custom'),
                  child: const Text('Hiçbiri değil — listeden kendim seçeceğim'),
                ),
              ),
            ],
            const Divider(height: 28),
            const Text('Renkler', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
            const SizedBox(height: 8),
            const Text('Kadro rengi', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            _renkPaleti(_kadroRengi, (c) => _renkSec(false, c)),
            const SizedBox(height: 12),
            const Text('Boya yüzeyi (3B önizlemede görünür)', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Wrap(spacing: 7, children: [
              for (final y in const [('gloss', 'Parlak'), ('satin', 'Saten'), ('matte', 'Mat')])
                ChoiceChip(
                  label: Text(y.$2),
                  selected: _yuzey == y.$1,
                  onSelected: (_) => setState(() => _yuzey = y.$1),
                ),
            ]),
            const SizedBox(height: 12),
            const Text('Maşa / detay rengi', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            _renkPaleti(_ikincilRenk, (c) => _renkSec(true, c)),
            const SizedBox(height: 12),
            const Text('Jant rengi', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            _renkPaleti(_jantRengi, (c) => setState(() => _jantRengi = c)),
            const SizedBox(height: 12),
            const Text('Lastik yanağı rengi', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            _renkPaleti(_yanakRengi, (c) => setState(() => _yanakRengi = c)),
            const SizedBox(height: 12),
            const Text('Gidon bandı / elcik rengi', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            _renkPaleti(_gidonBandiRengi, (c) => setState(() => _gidonBandiRengi = c)),
            const SizedBox(height: 12),
            const Text('Sele rengi', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            _renkPaleti(_seleRengi, (c) => setState(() => _seleRengi = c)),
            const Divider(height: 28),
            const Text('Parçalar', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
            const SizedBox(height: 10),
            _secimAlani('Gidon', _gidon, garajGidonlar, (v) => setState(() => _gidon = v)),
            const SizedBox(height: 12),
            _secimAlani('Sele / koltuk', _sele, garajSeleler, (v) => setState(() => _sele = v)),
            const SizedBox(height: 12),
            _secimAlani('Tekerlek ölçüsü', _teker, garajTekerler, (v) => setState(() => _teker = v)),
            const SizedBox(height: 12),
            _secimAlani('Jant türü', _jantTipi, garajJantTipleri, (v) => setState(() => _jantTipi = v)),
            const SizedBox(height: 12),
            _secimAlani('Ön maşa', _masaTipi, garajMasalar, (v) => setState(() => _masaTipi = v)),
            const SizedBox(height: 12),
            _secimAlani('Vites / aktarma', _aktarma, garajAktarmalar, (v) => setState(() => _aktarma = v)),
            const SizedBox(height: 12),
            _secimAlani('Pedal', _pedal, garajPedallar, (v) => setState(() => _pedal = v)),
            const SizedBox(height: 12),
            _secimAlani('Fren görünümü', _fren, garajFrenler, (v) => setState(() => _fren = v)),
            const SizedBox(height: 18),
            const Text('Aksesuarlar', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
            const SizedBox(height: 4),
            const Text('İstediğin parçaları seç. Seçimler görsel tasarım içindir; mekanik uyumluluk denetimi yapmaz.', style: TextStyle(color: gri, fontSize: 12, height: 1.35)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 2,
              children: [
                for (final a in garajAksesuarlar)
                  FilterChip(
                    label: Text(a.ad),
                    selected: _aksesuarlar.contains(a.id),
                    onSelected: (selected) => setState(() {
                      if (selected) {
                        _aksesuarlar.add(a.id);
                      } else {
                        _aksesuarlar.remove(a.id);
                      }
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            const Text('Fotoğraf sunucuya gönderilmez ve Garaj kaydına eklenmez; yalnızca bu düzenleme ekranında geçici referans olarak görünür. Garajda seçtiğin parçalar, renkler ve fotoğraf DEMO kullanım bilgisi tutulur.', textAlign: TextAlign.center, style: TextStyle(color: gri, fontSize: 11, height: 1.35)),
          ],
        );

  Widget _secimAlani(String baslik, String secili, List<GarajSecenek> secenekler, ValueChanged<String> onChanged) =>
      DropdownButtonFormField<String>(
        value: secili,
        isExpanded: true,
        decoration: InputDecoration(labelText: baslik),
        items: [
          for (final e in secenekler)
            DropdownMenuItem(value: e.id, child: Text(e.ad, overflow: TextOverflow.ellipsis)),
        ],
        onChanged: (v) { if (v != null) onChanged(v); },
      );

  Widget _renkPaleti(String secili, ValueChanged<String> onChanged) => Wrap(
        spacing: 9,
        runSpacing: 9,
        children: [
          for (final c in _garajRenkleri)
            GestureDetector(
              onTap: () => onChanged(c),
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: _renk(c),
                  shape: BoxShape.circle,
                  border: Border.all(color: secili == c ? asfalt : const Color(0xFFB9B9B9), width: secili == c ? 3 : 1),
                ),
                child: secili == c ? const Icon(Icons.check, size: 18, color: Colors.white) : null,
              ),
            ),
        ],
      );
}
