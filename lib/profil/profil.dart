import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

import '../core/yerel.dart';
import '../ride/surus_ekrani.dart';
import '../core/depo.dart';
import '../core/kadansas_ui.dart';
import '../core/tema.dart';
import '../data/sunucu.dart';
import '../garage/garaj_ekrani.dart';
import 'anket.dart';
import 'ev_sec.dart';
import 'metinler.dart';
import 'bildirimler.dart';
import 'tanitim.dart';

class ProfilSekmesi extends StatefulWidget {
  const ProfilSekmesi({super.key});
  @override
  State<ProfilSekmesi> createState() => _ProfilSekmesiState();
}

class _ProfilSekmesiState extends State<ProfilSekmesi> {
  late final _ad = TextEditingController(text: depo.ad);
  late final _eposta = TextEditingController(text: sunucu.hesapEpostasi ?? '');
  final _parola = TextEditingController();
  String? _guven, _yedekDurum;
  bool _bulutMesgul = false;
  bool _epostaOnayBekliyor = false;

  @override
  void initState() {
    super.initState();
    _epostaOnayBekliyor = depo.oku('hesap_eposta_bekliyor') != null;
    if (_eposta.text.isEmpty) _eposta.text = depo.oku('hesap_eposta_bekliyor') ?? '';
    _guvenAl();
  }

  @override
  void dispose() {
    _ad.dispose();
    _eposta.dispose();
    _parola.dispose();
    super.dispose();
  }

  Future<void> _guvenAl() async {
    if (!sunucu.hazir) return;
    try {
      final j = await sunucu.rpc('istatistigim') as Map;
      if (mounted) {
        setState(() => _guven = j['onayli'] == true
            ? '✔ Onaylı sürücü · ${j['dogru']} doğrulanmış geçit'
            : '${j['dogru']}/5 doğrulanmış geçit bildirimi');
      }
    } catch (_) {}
  }

  Future<void> _adKaydet() async {
    final ad = _ad.text.trim();
    if (ad.isEmpty) return;
    await depo.yaz('ad', ad);
    try {
      if (sunucu.hazir) await sunucu.rpc('profil_hazirla', {'p_ad': ad});
      if (mounted) bildir(context, 'Kaydedildi.');
    } catch (e) {
      if (mounted) bildir(context, hataYazisi(e));
    }
  }

  Future<void> _googleHesabinaBagla() async {
    setState(() => _bulutMesgul = true);
    try {
      await sunucu.googleKimligiBagla();
      if (mounted) setState(() => _yedekDurum =
          'Google doğrulaması açıldı. Tamamlandığında mevcut Kadansas hesabın korunur.');
    } catch (e) {
      if (mounted) setState(() => _yedekDurum = hataYazisi(e));
    } finally {
      if (mounted) setState(() => _bulutMesgul = false);
    }
  }

  Future<void> _hesabiKaliciYap() async {
    final email = _eposta.text.trim();
    final parola = _parola.text;
    if (!email.contains('@')) {
      bildir(context, 'Geçerli bir e-posta adresi gir.');
      return;
    }
    setState(() => _bulutMesgul = true);
    try {
      final onayGerekli = await sunucu.epostaKimligiEkle(email);
      if (onayGerekli) {
        if (mounted) setState(() {
          _epostaOnayBekliyor = true;
          _yedekDurum = 'Onay bağlantısı e-postana gönderildi. Bağlantıya '
              'tıklayıp bu ekrana döndükten sonra şifreni girerek '
              '“Onayladım, şifreyi kaydet” düğmesine bas.';
        });
      } else {
        if (mounted) setState(() => _epostaOnayBekliyor = true);
        if (parola.length < 8) {
          throw const Hata('E-posta eklendi. Kalıcı hesap için en az 8 karakterli şifre gir ve şifreyi kaydet.');
        }
        await sunucu.bekleyenHesabaSifreBelirle(parola);
        final indirilen = await sunucu.surusYedekleriniEsitle();
        if (mounted) setState(() {
          _epostaOnayBekliyor = false;
          _yedekDurum = 'Hesap kalıcı hale getirildi. $indirilen sürüş geri yüklendi; yerel geçmiş buluta yedeklendi.';
        });
        _parola.clear();
      }
    } catch (e) {
      if (mounted) setState(() => _yedekDurum = hataYazisi(e));
    } finally {
      if (mounted) setState(() => _bulutMesgul = false);
    }
  }

  Future<void> _onaySonrasiSifreKaydet() async {
    final parola = _parola.text;
    if (parola.length < 8) {
      bildir(context, 'En az 8 karakterli bir şifre gir.');
      return;
    }
    setState(() => _bulutMesgul = true);
    try {
      await sunucu.bekleyenHesabaSifreBelirle(parola);
      final indirilen = await sunucu.surusYedekleriniEsitle();
      if (mounted) setState(() {
        _epostaOnayBekliyor = false;
        _yedekDurum = 'E-posta onaylandı ve hesap kalıcı hale getirildi. '
            '$indirilen sürüş geri yüklendi; yerel geçmiş yedeklendi.';
      });
      _parola.clear();
    } catch (e) {
      if (mounted) setState(() => _yedekDurum = hataYazisi(e));
    } finally {
      if (mounted) setState(() => _bulutMesgul = false);
    }
  }

  Future<void> _hesabaGiris() async {
    final email = _eposta.text.trim();
    final parola = _parola.text;
    if (!email.contains('@') || parola.isEmpty) {
      bildir(context, 'E-posta ve şifreni gir.');
      return;
    }
    setState(() => _bulutMesgul = true);
    try {
      await sunucu.epostaIleGiris(email, parola);
      final indirilen = await sunucu.surusYedekleriniEsitle();
      if (mounted) setState(() => _epostaOnayBekliyor = false);
      if (mounted) setState(() => _yedekDurum =
          'Hesaba giriş yapıldı. $indirilen sürüş buluttan geri yüklendi; bu telefondaki kayıtlar da yedeklendi.');
      _parola.clear();
    } catch (e) {
      if (mounted) setState(() => _yedekDurum = hataYazisi(e));
    } finally {
      if (mounted) setState(() => _bulutMesgul = false);
    }
  }

  Future<void> _yedekleriEsitle() async {
    setState(() => _bulutMesgul = true);
    try {
      final indirilen = await sunucu.surusYedekleriniEsitle();
      if (mounted) setState(() => _yedekDurum =
          '$indirilen yeni sürüş buluttan geri yüklendi; yerel geçmiş buluta eşitlendi.');
    } catch (e) {
      if (mounted) setState(() => _yedekDurum = hataYazisi(e));
    } finally {
      if (mounted) setState(() => _bulutMesgul = false);
    }
  }

  Future<void> _widgetEkle() => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (c) => SafeArea(
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              for (final (i, ad) in const [
                'Hızlı sürüş', 'Canlı sürüş', 'İstatistik', 'Haftalık hedef'
              ].indexed)
                ListTile(
                  leading: const Icon(Icons.add_to_home_screen),
                  title: Text(ad),
                  onTap: () async {
                    final sonuc = await yerel('widget$i');
                    if (c.mounted) Navigator.pop(c);
                    if (sonuc != '1' && mounted) {
                      bildir(context, 'Telefonun otomatik eklemeye izin vermiyor.');
                    }
                  },
                ),
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                    'Bir şey olmazsa: ana ekranda boş yere uzun bas → Widget’lar → Kadansas. '
                    'Xiaomi/Redmi’de uygulama izinlerinden “Ana ekran kısayolları”nı aç.'),
              ),
            ]),
          ),
        ),
      );

  Future<void> _hesabiSil() async {
    if (aktifSurus.value != null) {
      bildir(context, 'Önce devam eden sürüşü bitir.');
      return;
    }
    // Sunucuda hesap hiç açılmadıysa (ya da sunucu yoksa) yalnızca telefon silinir.
    final sunucuda = sunucu.hazir && depo.oku('yenileme') != null;
    final evet = await onayla(
        context,
        'Her şey silinsin mi?',
        sunucuda
            ? 'Supabase hesabın, bulut sürüş yedeklerin, paylaşımların ve telefondaki ayarların kalıcı olarak silinir. Bu işlem geri alınamaz.'
            : 'Telefondaki sürüşlerin, rotaların, fotoğrafların ve ayarların kalıcı olarak silinir. Bu işlem geri alınamaz.',
        evet: sunucuda ? 'Hesabımı sil' : 'Verilerimi sil');
    if (!evet || !mounted) return;
    try {
      if (sunucuda) {
        try {
          await sunucu.oturum(yeniAcabilir: false);
          // Önce cihazdaki çevrimdışı haritaları sil. Eklenti hatası olursa
          // sunucu hesabı henüz kalıcı olarak silinmemiş olsun.
          await _haritalariSil();
          // Kullanıcı klasöründeki Storage nesneleri SQL değil Storage API ile silinir.
          await sunucu.fotoKlasoruSil();
          await sunucu.rpc('hesabimi_sil');
        } on OturumHatasi {
          if (!mounted) return;
          final yerel = await onayla(
              context,
              'Sunucudaki hesaba ulaşılamıyor',
              'Oturum geçersiz olduğu için sunucudaki veriler silinemiyor; orada kalır. '
                  'Yalnızca telefondaki veriler silinsin mi?',
              evet: 'Telefondan sil');
          if (!yerel) return;
          await _haritalariSil();
        }
      } else {
        try {
          await _haritalariSil();
        } catch (_) {} // harita eklentisi hatası veri silmeyi engellemesin
      }
      // Auth kaydı silindi; silinmiş JWT bellekte tutulmamalı.
      sunucu.oturumBilgisiniTemizle();
      // Yerel fotoğraflar, sürüş izleri ve ayarlar tek işlemde temizlenir.
      await depo.herSeyiSil();
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(context,
          MaterialPageRoute(builder: (_) => const Tanitim()), (_) => false);
    } catch (e) {
      if (mounted) bildir(context, hataYazisi(e));
    }
  }

  Future<void> _haritalariSil() async {
    for (final bolge in await getListOfRegions()) {
      await deleteOfflineRegion(bolge.id);
    }
  }

  void _sayfa(Widget w) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => w));

  /// Sunucu ayarları eksikse butonu gri ve tepkisiz bırakmak yerine,
  /// kullanıcıya bu APK'nın yapılandırmasız üretildiğini açıkça bildir.
  VoidCallback? _sunucuButonu(
    Future<void> Function() islem, {
    bool ekDevreDisi = false,
  }) {
    if (_bulutMesgul || ekDevreDisi) return null;
    return () {
      if (!sunucu.hazir) {
        setState(() => _yedekDurum =
            'Bu APK Supabase bağlantı bilgileri olmadan derlenmiş. GitHub Actions '
            'içinde SUPABASE_URL ve SUPABASE_ANON_KEY değerlerini Variables '
            'veya Secrets bölümüne ekleyip yeni APK üret.');
        return;
      }
      islem();
    };
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: depo,
        builder: (context, _) =>
            ListView(padding: const EdgeInsets.all(16), children: [
          const KadansasEyebrow('Kadansas · Profil ve ayarlar'),
          const SizedBox(height: 8),
          KadansasPanel(
            color: maviKoyu,
            child: Row(children: [
              Container(
                width: 62, height: 62,
                decoration: BoxDecoration(color: beyaz, shape: BoxShape.circle, border: Border.all(color: asfalt, width: 1.5)),
                alignment: Alignment.center,
                child: const KadansasIcon('settings', size: 46),
              ),
              const SizedBox(width: 13),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Kadansas', style: TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w800)),
                Text('Sürüş tercihlerin ve gizlilik ayarların', style: TextStyle(color: Colors.white.withOpacity(.88), fontSize: 12)),
              ])),
            ]),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.pedal_bike, size: 32, color: maviKoyu),
              title: const Text('Bisiklet garajım', style: TextStyle(fontWeight: FontWeight.w800)),
              subtitle: const Text('Kendi bisikletini veya hayalindeki tasarımı oluştur.'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _sayfa(const GarajEkrani()),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.widgets_outlined, size: 32, color: maviKoyu),
              title: const Text('Ana ekran widget’ları', style: TextStyle(fontWeight: FontWeight.w800)),
              subtitle: const Text('Sürüş, istatistik ve hedefi ana ekrana ekle.'),
              trailing: const Icon(Icons.chevron_right),
              onTap: _widgetEkle,
            ),
          ),
          TextField(
            controller: _ad,
            maxLength: 30,
            decoration: InputDecoration(
              labelText: 'Takma adın',
              suffixIcon: IconButton(
                  icon: const Icon(Icons.check), onPressed: _adKaydet),
            ),
            onSubmitted: (_) => _adKaydet(),
          ),
          if (_guven != null) Text(_guven!),
          const Anket(),
          const SizedBox(height: 16),
          Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Sürüş yedeği ve hesap', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text(sunucu.hesapEpostasi != null
                  ? 'Kalıcı hesap: ${sunucu.hesapEpostasi}. Sürüşler bu hesaba otomatik yedeklenir.'
                  : _epostaOnayBekliyor
                      ? "E-posta onayı bekleniyor: ${depo.oku('hesap_eposta_bekliyor') ?? _eposta.text}. Onaylandıktan sonra şifre belirle."
                      : 'Mevcut anonim hesabını e-posta ile koru. Yeni telefonda aynı e-posta ve şifreyle giriş yaparak sürüşlerini geri alabilirsin.'),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _sunucuButonu(_googleHesabinaBagla),
                icon: const Icon(Icons.account_circle_outlined),
                label: const Text('Google hesabımı bağla'),
              ),
              const SizedBox(height: 8),
              const Text(
                'Google hesabı mevcut Kadansas oturumuna bağlanır; yeni hesap açılmaz. '
                'Supabase panelinde Manual Linking etkin olmalıdır.',
                style: TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 6),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(
                  sunucu.hazir ? Icons.cloud_done_outlined : Icons.cloud_off_outlined,
                  size: 17,
                  color: sunucu.hazir ? Colors.green.shade700 : Colors.red.shade700,
                ),
                const SizedBox(width: 6),
                Expanded(child: Text(
                  !sunucu.hazir
                      ? 'Bu APK içinde Supabase yapılandırması bulunamadı. Aşağıdaki butonlara basınca eksik ayar bilgisi gösterilir.'
                      : !sunucu.googleAuthHazir
                          ? 'Supabase adresi ve anahtarı var; ancak Google bağlantı bileşeni başlatılamadı. Google butonuna basınca hata ayrıntısı gösterilir.'
                          : 'Supabase yapılandırması ve Google bağlantı bileşeni bu APK içinde hazır.',
                  style: const TextStyle(fontSize: 12),
                )),
              ]),
              const SizedBox(height: 12),
              TextField(controller: _eposta, keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email], decoration: const InputDecoration(labelText: 'E-posta')),
              TextField(controller: _parola, obscureText: true,
                autofillHints: const [AutofillHints.password], decoration: const InputDecoration(labelText: 'Şifre (en az 8 karakter)')),
              const SizedBox(height: 10),
              if (_bulutMesgul) const LinearProgressIndicator(),
              FilledButton.tonalIcon(
                onPressed: _sunucuButonu(
                  _hesabiKaliciYap,
                  ekDevreDisi: _epostaOnayBekliyor || sunucu.hesapEpostasi != null,
                ),
                icon: const Icon(Icons.verified_user_outlined),
                label: const Text('Bu cihazdaki hesabı e-posta ile koru')),
              if (_epostaOnayBekliyor) FilledButton.icon(
                onPressed: _sunucuButonu(_onaySonrasiSifreKaydet),
                icon: const Icon(Icons.lock_outline),
                label: const Text('Onayladım, şifreyi kaydet')),
              OutlinedButton.icon(
                onPressed: _sunucuButonu(_hesabaGiris),
                icon: const Icon(Icons.login),
                label: const Text('Mevcut hesabıma giriş yap')),
              TextButton.icon(
                onPressed: _sunucuButonu(_yedekleriEsitle),
                icon: const Icon(Icons.cloud_sync_outlined),
                label: const Text('Sürüşleri şimdi yedekle / geri yükle')),
              if (_yedekDurum != null) Padding(
                padding: const EdgeInsets.only(top: 8), child: Text(_yedekDurum!),
              ),
              if (sunucu.hesapEpostasi == null) const Text(
                'Sürüşler şu anda yalnızca bu telefonda saklanır. E-posta hesabı oluşturup yedeklemeyi açmadan uygulamayı silersen veya telefon değiştirirsen bu kayıtları geri alamazsın.',
                style: TextStyle(fontSize: 12, color: gri)),
              const Text('Google kimliği aynı Android hesabına bağlanabilir. Başka bir Supabase UID’sine bağlı Google hesabı otomatik birleştirilmez.',
                style: TextStyle(fontSize: 12, color: gri)),
            ],
          ))),
          const Divider(height: 32),
          ListTile(
            leading: const KadansasIcon('privacy', size: 30),
            title: const Text('Ev bölgesi'),
            subtitle: Text(depo.evMerkezi == null
                ? 'Ayarlanmadı: paylaşımda evin görünebilir'
                : 'Ayarlı, paylaşımlardan gizleniyor'),
            onTap: () => _sayfa(const EvSec()),
          ),
          ListTile(
            leading: const Icon(Icons.notifications_outlined),
            title: const Text('Bildirimler ve haftalık hedef'),
            onTap: () => _sayfa(const Bildirimler()),
          ),
          SwitchListTile(
            secondary: const KadansasIcon('audio', size: 28),
            title: const Text('Sesli yönlendirme'),
            subtitle: const Text('Trafiği duymak için tek kulaklık kullan'),
            value: !depo.sessiz,
            onChanged: (v) => depo.yaz('sessiz', v ? '0' : '1'),
          ),
          ListTile(
            leading: const KadansasIcon('map', size: 29),
            title: const Text('Çevrimdışı haritalar'),
            onTap: () => _sayfa(const Indirmeler()),
          ),
          ListTile(
            leading: const KadansasIcon('battery', size: 29),
            title: const Text('Ekran kapalıyken çalışma'),
            onTap: () async {
              final ac = await onayla(context, 'Pil ayarı', pilRehberi,
                  evet: 'Ayarları aç');
              if (ac) await Geolocator.openAppSettings();
            },
          ),
          ListTile(
            leading: const KadansasIcon('privacy', size: 29),
            title: const Text('Gizlilik ve kullanım şartları'),
            onTap: () => _sayfa(const MetinSayfasi()),
          ),
          ListTile(
            leading: const KadansasIcon('warning', size: 29),
            title: const Text('Hesabımı ve verilerimi sil'),
            onTap: _hesabiSil,
          ),
        ]),
      );
}

class MetinSayfasi extends StatelessWidget {
  const MetinSayfasi({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Gizlilik')),
        body: const SingleChildScrollView(
            padding: EdgeInsets.all(16), child: Text(gizlilikMetni)),
      );
}

class Indirmeler extends StatefulWidget {
  const Indirmeler({super.key});
  @override
  State<Indirmeler> createState() => _IndirmelerState();
}

class _IndirmelerState extends State<Indirmeler> {
  List<OfflineRegion> _liste = [];

  @override
  void initState() {
    super.initState();
    _yukle();
  }

  Future<void> _yukle() async {
    final l = await getListOfRegions();
    if (mounted) setState(() => _liste = l);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Çevrimdışı haritalar')),
        body: ListView(children: [
          if (_liste.isEmpty)
            const ListTile(
                title: Text('İndirilmiş harita yok.'),
                subtitle: Text('Bir rotayı "Çevrimdışı indir" ile ekle.')),
          for (final r in _liste)
            ListTile(
              title: Text('${r.metadata['ad'] ?? 'Bölge ${r.id}'}'),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  await deleteOfflineRegion(r.id);
                  await _yukle();
                },
              ),
            ),
        ]),
      );
}
