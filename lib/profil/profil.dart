import 'dart:io';

import 'package:flutter/material.dart';

import '../core/depo.dart';
import '../core/tema.dart';
import '../data/sunucu.dart';
import '../garage/garaj_3d_gorunum.dart';
import '../garage/garaj_model.dart';
import 'arkadaslar.dart';
import 'ayarlar.dart';
import 'duzenle.dart';
import 'hesap.dart';
import 'profil_tema.dart';
import 'sekmeler.dart';
import 'sosyal.dart';
import 'veri.dart';

export 'ayarlar.dart' show MetinSayfasi, Indirmeler;

const _sekmeler = [
  'Genel Bakış',
  'Sürüşler',
  'Arkadaşlar',
  'Başarılar',
  'Rekorlar'
];

/// Garajda bisiklet yokken vitrinde gösterilen örnek model.
const _ornekBisiklet = GarajBisikleti(
  id: 'vitrin-ornek',
  ad: 'Örnek model',
  tip: 'road_race',
  kadroRengi: '#4D83C5',
  ikincilRenk: '#DCE7F2',
  gidon: 'drop',
  sele: 'race',
  teker: '700c',
  fren: 'disc_mech',
  aksesuarlar: [],
);

class ProfilSekmesi extends StatefulWidget {
  const ProfilSekmesi({super.key});
  @override
  State<ProfilSekmesi> createState() => _ProfilSekmesiState();
}

class _ProfilSekmesiState extends State<ProfilSekmesi> {
  int _sekme = 0;
  List<SurusOzeti>? _surusler;
  String _imza = '';
  String? _guven;

  @override
  void initState() {
    super.initState();
    depo.addListener(_depoDegisti);
    _surusleriYukle();
    Sosyal.yenile();
    _guvenAl();
  }

  @override
  void dispose() {
    depo.removeListener(_depoDegisti);
    super.dispose();
  }

  void _depoDegisti() {
    if (!mounted) return;
    if (ProfilVeri.surusImzasi() != _imza) _surusleriYukle();
    setState(() {});
  }

  Future<void> _surusleriYukle() async {
    _imza = ProfilVeri.surusImzasi();
    var l = <SurusOzeti>[];
    try {
      l = await ProfilVeri.surusler();
    } catch (_) {}
    if (mounted) setState(() => _surusler = l);
  }

  Future<void> _guvenAl() async {
    if (!sunucu.hazir) return;
    try {
      final j = await sunucu.rpc('istatistigim') as Map;
      if (mounted) {
        setState(() => _guven = j['onayli'] == true
            ? 'Onaylı sürücü · ${j['dogru']} doğrulanmış geçit'
            : '${j['dogru']}/5 doğrulanmış geçit bildirimi');
      }
    } catch (_) {}
  }

  void _sekmeSec(int i) => setState(() => _sekme = i);

  Widget _ustBaslik(BuildContext context) => Row(children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Image.asset('assets/ikon.png', width: 30, height: 30),
        ),
        const SizedBox(width: 8),
        const Expanded(
          child: Text('Kadansas',
              style: TextStyle(
                  color: pAna, fontSize: 22, fontWeight: FontWeight.w800)),
        ),
        IconButton(
          tooltip: 'Kişi ara',
          icon: const Icon(Icons.search),
          onPressed: () => profilAc(context, const KisiAramaEkrani()),
        ),
        ValueListenableBuilder<SosyalDurum?>(
          valueListenable: Sosyal.durum,
          builder: (_, d, __) => IconButton(
            tooltip: 'Bildirimler',
            icon: Badge(
              isLabelVisible: d != null && d.gelen.isNotEmpty,
              label: Text('${d?.gelen.length ?? 0}'),
              child: const Icon(Icons.notifications_outlined),
            ),
            onPressed: () => profilAc(context, const BildirimMerkezi()),
          ),
        ),
        IconButton(
          tooltip: 'Ayarlar',
          icon: const Icon(Icons.settings_outlined),
          onPressed: () => profilAc(context, const AyarlarEkrani()),
        ),
      ]);

  Widget _fotografDosyasi(String anahtar, Widget yedek) => FutureBuilder<File?>(
        key: ValueKey('$anahtar:${depo.oku(anahtar)}'),
        future: ProfilVeri.foto(anahtar),
        builder: (_, s) => s.data == null
            ? yedek
            : Image.file(s.data!,
                fit: BoxFit.cover,
                cacheWidth: 1280,
                errorBuilder: (_, __, ___) => yedek),
      );

  Widget _vitrin(BuildContext context) {
    final kendi = ProfilVeri.vitrinBisikleti;
    final bisiklet = kendi ?? _ornekBisiklet;
    final kapak = ProfilVeri.kapak;
    final cizim = CustomPaint(painter: KapakRessami(kapak));
    final Widget model = Padding(
      padding: const EdgeInsets.only(top: 28),
      child: Garaj3dGorunum(
          key: ValueKey(bisiklet.id),
          bisiklet: bisiklet,
          yaziRengi: Colors.white70),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: SizedBox(
        height: 260,
        child: Stack(fit: StackFit.expand, children: [
          kapak == 'foto'
              ? _fotografDosyasi('profil_kapak_foto',
                  const CustomPaint(painter: KapakRessami('dag')))
              : cizim,
          if (ProfilVeri.bisikletFotosuSecili)
            _fotografDosyasi('profil_bisiklet_foto', model)
          else
            model,
          Positioned(
            left: 12,
            top: 12,
            right: 120,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                    color: const Color(0x99203D58),
                    borderRadius: BorderRadius.circular(8)),
                child: Text(kendi?.ad ?? 'Örnek model · kendi bisikletini ekle',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 12)),
              ),
            ),
          ),
          Positioned(
            right: 10,
            top: 8,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: pKoyu,
                  minimumSize: const Size(64, 38)),
              onPressed: () => vitrinDuzenle(context),
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: const Text('Düzenle'),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _kimlik(BuildContext context) {
    final kadi = ProfilVeri.kullaniciAdi;
    final bio = ProfilVeri.biyografi;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        InkWell(
          customBorder: const CircleBorder(),
          onTap: () => avatarSec(context),
          child: Semantics(
            label: 'Profil fotoğrafını değiştir',
            child: Stack(children: [
              ProfilFoto(
                  ad: depo.ad,
                  foto: ProfilVeri.avatar,
                  cerceve: ProfilVeri.cerceve,
                  boyut: 100),
              const Positioned(
                right: 0,
                bottom: 0,
                child: CircleAvatar(
                  radius: 14,
                  backgroundColor: pAna,
                  child: Icon(Icons.edit, size: 15, color: Colors.white),
                ),
              ),
            ]),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(depo.ad,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style:
                    const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
            Text(kadi.isEmpty ? 'Kullanıcı adı seçilmedi' : '@$kadi',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: pIkincil)),
            if (bio.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(bio, maxLines: 4, overflow: TextOverflow.ellipsis),
              ),
            if (_guven != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(_guven!,
                    style: const TextStyle(color: pAna, fontSize: 12)),
              ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => profilAc(context, const ProfilDuzenle()),
              child: const Text('Profili düzenle'),
            ),
          ]),
        ),
      ]),
    );
  }

  Widget _istatistik(IconData ikon, String deger, String ad, int sekme) =>
      Expanded(
        child: Card(
          margin: const EdgeInsets.all(3),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => _sekmeSec(sekme),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(ikon, color: pAna, size: 22),
                    const SizedBox(height: 6),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(deger,
                          style: const TextStyle(
                              fontSize: 22, fontWeight: FontWeight.w800)),
                    ),
                    Text(ad,
                        style:
                            const TextStyle(color: pIkincil, fontSize: 12)),
                  ]),
            ),
          ),
        ),
      );

  Widget _istatistikler(List<SurusOzeti> l) {
    final t = Toplam.hesapla(l);
    final kartlar = [
      _istatistik(Icons.route_outlined,
          l.isEmpty ? '0 km' : mesafeYazisi(t.mesafe), 'Toplam mesafe', 1),
      _istatistik(Icons.speed, hizYazisi(t.maxHiz), 'En yüksek hız', 4),
      _istatistik(Icons.terrain_outlined, '${t.tirmanis.round()} m',
          'Toplam tırmanış', 4),
      _istatistik(Icons.flag_outlined, '${t.sayi}', 'Tamamlanan sürüş', 1),
    ];
    return Column(children: [
      Row(children: kartlar.sublist(0, 2)),
      Row(children: kartlar.sublist(2)),
    ]);
  }

  Widget _sekmeSeridi() => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          for (var i = 0; i < _sekmeler.length; i++)
            Semantics(
              selected: i == _sekme,
              button: true,
              child: InkWell(
                onTap: () => _sekmeSec(i),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                          width: 2.5,
                          color: i == _sekme ? pAna : Colors.transparent),
                    ),
                  ),
                  child: Text(_sekmeler[i],
                      style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: i == _sekme ? pAna : pIkincil)),
                ),
              ),
            ),
        ]),
      );

  @override
  Widget build(BuildContext context) => Theme(
        data: profilTemasi(Theme.of(context)),
        child: Builder(builder: (context) {
          final l = _surusler;
          return Material(
            color: pZemin,
            child: DefaultTextStyle.merge(
              style: const TextStyle(color: pMetin),
              child: ListView(
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 20),
                  children: [
                    _ustBaslik(context),
                    const SizedBox(height: 6),
                    _vitrin(context),
                    _kimlik(context),
                    if (l == null)
                      const Padding(
                        padding: EdgeInsets.all(30),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else ...[
                      _istatistikler(l),
                      const SizedBox(height: 6),
                      _sekmeSeridi(),
                      const Divider(height: 1, color: pCizgi),
                      const SizedBox(height: 6),
                      switch (_sekme) {
                        1 => SuruslerSekmesi(l),
                        2 => const ArkadaslarSekmesi(),
                        3 => BasarilarSekmesi(l),
                        4 => RekorlarSekmesi(l),
                        _ => GenelBakis(surusler: l, sekmeyeGit: _sekmeSec),
                      },
                    ],
                  ]),
            ),
          );
        }),
      );
}
