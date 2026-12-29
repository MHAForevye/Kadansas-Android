import 'package:flutter/material.dart';

import '../album/album.dart';
import '../core/depo.dart';
import '../core/kadansas_ui.dart';
import '../core/tema.dart';
import '../data/sunucu.dart';
import '../group/grup.dart';
import '../map/indir.dart';
import '../routing/model.dart';
import '../routing/paylas.dart';
import 'surus_ekrani.dart';
import 'surus_detay.dart';

class SurSekmesi extends StatefulWidget {
  const SurSekmesi({super.key});
  @override
  State<SurSekmesi> createState() => _SurSekmesiState();
}

class _SurSekmesiState extends State<SurSekmesi> {
  bool _mesgul = false;
  String? _uyeHatasi;
  List<Uye> _uyeler = [];
  List<Map<String, dynamic>> _istekler = [];

  @override
  void initState() {
    super.initState();
    _uyeleriAl();
  }

  Future<void> _uyeleriAl() async {
    final id = depo.oku('grup_id');
    if (id == null || !sunucu.hazir) return;
    if (mounted) setState(() => _uyeHatasi = null);
    try {
      final u = await grupUyeleri(id);
      // Üye olan en azından kendini görür; boş liste grubun bittiğini gösterir.
      if (u.isEmpty) {
        await grupUnut();
        if (mounted) {
          setState(() => _uyeler = []);
          bildir(context, 'Grup sona ermiş.');
        }
        return;
      }
      if (mounted) setState(() => _uyeler = u);
      try {
        final raw = await sunucu.rpc('grup_istekleri', {'p_id': id}) as List;
        if (mounted) setState(() => _istekler = raw.map((x) => Map<String, dynamic>.from(x as Map)).toList());
      } catch (_) { if (mounted) setState(() => _istekler = []); }
    } catch (e) {
      if (mounted) setState(() => _uyeHatasi = hataYazisi(e));
    }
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

  /// Bu hafta ve bu ayın toplamları.
  Widget _ozet() {
    final n = DateTime.now();
    String satir(String ad, DateTime bas) {
      final l = depo.surusler.where((h) {
        final t = DateTime.tryParse('${h['baslangic']}')?.toLocal();
        return t != null && !t.isBefore(bas);
      }).toList();
      double top(String k) =>
          l.fold(0.0, (t, h) => t + (h[k] as num? ?? 0).toDouble());
      return '$ad: ${mesafeYazisi(top('mesafe'))} · ${sureYazisi(top('sure_s'))} · ${l.length} sürüş';
    }

    return Card(
      child: ListTile(
        leading: const Icon(Icons.bar_chart),
        title: Text(satir('Bu hafta', DateTime(n.year, n.month, n.day - n.weekday + 1))),
        subtitle: Text(satir('Bu ay', DateTime(n.year, n.month))),
      ),
    );
  }

  void _sur([Rota? r]) => Navigator.push(
      context, MaterialPageRoute(builder: (_) => SurusEkrani(rota: r)));

  Future<void> _kodlaKatil() async {
    final alan = TextEditingController();
    String? hata;
    final kod = await showDialog<String>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, yenile) {
          void katil() {
            final k = grupKoduDuzelt(alan.text);
            if (k == null) {
              yenile(() => hata = 'Kod eksik veya hatalı (8 karakter).');
            } else {
              Navigator.pop(c, k);
            }
          }

          return AlertDialog(
            title: const Text('Grup kodu'),
            content: TextField(
                controller: alan,
                autofocus: true,
                keyboardType: TextInputType.text,
                textCapitalization: TextCapitalization.characters,
                maxLength: 8,
                decoration: InputDecoration(errorText: hata),
                onSubmitted: (_) => katil()),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(c),
                  child: const Text('Vazgeç')),
              FilledButton(onPressed: katil, child: const Text('Katıl')),
            ],
          );
        },
      ),
    );
    if (kod == null) return;
    await _calistir(() async {
      final katildi = await grubaKatil(kod);
      if (mounted && !katildi) bildir(context, 'Katılım isteğin gönderildi. Grup sahibi onayladığında aynı kodu yeniden gir.');
      await _uyeleriAl();
    });
  }

  Widget _grupKarti() {
    if (!sunucu.hazir) {
      return const Card(
        child: ListTile(
          leading: Icon(Icons.group_outlined),
          title: Text('Grup sürüşü'),
          subtitle: Text('Sunucu henüz kurulmadı (OKU.md).'),
        ),
      );
    }
    final kod = depo.oku('grup_kod');
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: kod == null
            ? Row(children: [
                Expanded(
                    child: FilledButton(
                        onPressed: () => _calistir(() async {
                              await grupKur();
                              await _uyeleriAl();
                            }),
                        child: const Text('Grup kur'))),
                const SizedBox(width: 8),
                Expanded(
                    child: OutlinedButton(
                        onPressed: _kodlaKatil,
                        child: const Text('Koda katıl'))),
              ])
            : Column(children: [
                Text('Grup kodu: $kod',
                    style: const TextStyle(
                        fontSize: 24, fontWeight: FontWeight.w700)),
                Text(_uyeler.isEmpty
                    ? (_uyeHatasi ?? 'Üyeler yükleniyor…')
                    : _uyeler.map((u) => u.ad).join(', ')),
                for (final istek in _istekler)
                  Card(child: ListTile(
                    title: Text('${istek['ad'] ?? 'Sürücü'} katılmak istiyor'),
                    subtitle: const Text('Grup sahibinin onayı gerekiyor.'),
                    trailing: Wrap(children: [
                      IconButton(icon: const Icon(Icons.check_circle_outline), tooltip: 'Onayla', onPressed: () => _calistir(() async { await sunucu.rpc('grup_istegi_yanitla', {'p_id': depo.oku('grup_id'), 'p_kullanici': istek['user_id'], 'p_kabul': true}); await _uyeleriAl(); })),
                      IconButton(icon: const Icon(Icons.cancel_outlined), tooltip: 'Reddet', onPressed: () => _calistir(() async { await sunucu.rpc('grup_istegi_yanitla', {'p_id': depo.oku('grup_id'), 'p_kullanici': istek['user_id'], 'p_kabul': false}); await _uyeleriAl(); })),
                    ]),
                  )),
                const Text(
                    'Konumun yalnızca sürüş sırasında ve yalnızca gruba görünür.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12)),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  TextButton(
                      onPressed: _uyeleriAl, child: const Text('Yenile')),
                  TextButton(
                      onPressed: () => _calistir(gruptanAyril),
                      child: const Text('Gruptan ayrıl')),
                ]),
              ]),
      ),
    );
  }

  Future<void> _secim(String s, Rota r) async {
    if (s == 'sil') {
      final evet =
          await onayla(context, 'Rota silinsin mi?', r.ad, evet: 'Sil');
      if (evet) await depo.rotaSil(r.id);
    } else if (s == 'paylas') {
      final gizli = await varisSor(context, evVar: depo.evMerkezi != null);
      if (gizli != null) {
        await _calistir(() => rotaPaylas(r, varisGizli: gizli));
      }
    } else if (s == 'indir') {
      await _calistir(() async {
        bildir(context, 'İndiriliyor…');
        await bolgeIndir(r, (_) {});
        if (mounted) bildir(context, 'Harita indirildi.');
      });
    } else if (s == 'album') {
      await Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => YerAlbumu(tur: 'rota', id: r.id, ad: r.ad)));
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: depo,
        builder: (context, _) {
          final rotalar = depo.rotalar;
          return ListView(padding: const EdgeInsets.all(12), children: [
            const Padding(padding: EdgeInsets.fromLTRB(3, 2, 3, 8), child: KadansasEyebrow('Kadansas · Sürüş alanı')),
            if (_mesgul) const LinearProgressIndicator(),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(72)),
              onPressed: _sur,
              icon: const KadansasIcon('bicycle', size: 34),
              label: const Text('Serbest sürüş başlat',
                  style: TextStyle(fontSize: 20)),
            ),
            const SizedBox(height: 12),
            _grupKarti(),
            const Padding(
              padding: EdgeInsets.fromLTRB(4, 16, 4, 8),
              child: Text('Rotalarım',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            ),
            if (rotalar.isEmpty)
              const Text('Henüz kayıtlı rota yok. Harita sekmesinden oluştur.'),
            for (final r in rotalar)
              Card(
                child: ListTile(
                  title: Text(r.ad),
                  subtitle: Text(
                      '${mesafeYazisi(r.uzunluk)} · ${sureYazisi(r.sure)}'),
                  onTap: () => _sur(r),
                  trailing: PopupMenuButton<String>(
                    onSelected: (s) => _secim(s, r),
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'paylas', child: Text('Paylaş')),
                      PopupMenuItem(
                          value: 'indir', child: Text('Çevrimdışı indir')),
                      PopupMenuItem(value: 'album', child: Text('Albüm')),
                      PopupMenuItem(value: 'sil', child: Text('Sil')),
                    ],
                  ),
                ),
              ),
            _ozet(),
            const Padding(
              padding: EdgeInsets.fromLTRB(4, 18, 4, 8),
              child: Text('Sürüş geçmişim', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            ),
            if (depo.surusler.isEmpty) const Text('Henüz tamamlanmış sürüş yok.'),
            for (final h in depo.surusler)
              Card(child: ListTile(
                leading: const KadansasIcon('time', size: 28),
                title: Text('${h['rota_adi'] ?? 'Serbest sürüş'}'),
                subtitle: Text('${mesafeYazisi((h['mesafe'] as num? ?? 0).toDouble())} · ${sureYazisi((h['sure_s'] as num? ?? 0).toDouble())} · ${DateTime.tryParse('${h['baslangic']}')?.toLocal().toString().substring(0, 16) ?? ''}'),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SurusDetay(id: h['id'] as String))),
                trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed: () async {
                  final ok = await onayla(context, 'Sürüş kaydı silinsin mi?', 'Bu işlem geri alınamaz.', evet: 'Sil');
                  if (ok) {
                    final id = h['id'] as String;
                    await depo.surusSil(id);
                    try {
                      await sunucu.surusYedeginiSil(id);
                    } catch (_) {
                      if (mounted && sunucu.hesapEpostasi != null) {
                        bildir(context, 'Sürüş telefondan silindi. Bulut kopyası sonraki eşitlemede silinecek.');
                      }
                    }
                    if (mounted) setState(() {});
                  }
                }),
              )),
          ]);
        },
      );
}
