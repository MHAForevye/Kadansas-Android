# Kadansas android uygulaması

Kadansas, bisiklet sürüşü için GPS takibi, rota oluşturma, sesli yönlendirme, çevrimdışı harita, sürüş albümü ve isteğe bağlı grup sürüşü özellikleri sunan Flutter uygulamasıdır.

## Uygulama kimliği

Android paket adı CI'da `ANDROID_PACKAGE_NAME` deposu değişkeninden alınır; varsayılan `io.github.kadansas.app` değeridir. Paket adı değişince eski paket kimliğiyle kurulu uygulamanın üzerine güncellenemez; sürüş/rota dosyalarını önce yedekle. Telefonda görünen ad Kadansas'tır...
.............
## APK indirme

Her `push` işleminde GitHub Actions içinde **Kadansas APK** iş akışı çalışır.

1. GitHub deposunda **Actions → Kadansas APK** bölümünü aç.
2. En son başarılı çalışmayı seç.
3. Sayfanın altındaki **Artifacts → Kadansas-Android-APK** dosyasını indir.
4. ZIP içindeki `Kadansas.apk` dosyasını Android telefona kur.

Kalıcı sürüm indirme bağlantısı oluşturmak için `v1.0.0`, `v1.0.1` gibi bir Git etiketi gönder. Etiketli derleme tamamlanınca APK, deponun **Releases** bölümüne eklenir.

## GitHub Actions değişkenleri

Supabase özelliklerini etkinleştirmek için **Settings → Secrets and variables → Actions** altında `Variables` veya `Secrets` bölümüne şu iki değeri aynı adlarla tanımla. APK iş akışı ikisini de okuyabilir:

- `SUPABASE_URL`
- `SUPABASE_ANON_KEY`
- `ANDROID_PACKAGE_NAME` (isteğe bağlı; varsayılan `io.github.kadansas.app`)

Kalıcı release imzası için önce `keytool -genkeypair -v -keystore kadansas-release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias kadansas` komutuyla JKS üret. Ardından `base64 -w 0 kadansas-release.jks` çıktısını `ANDROID_KEYSTORE_BASE64` secret'ına; `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD` ve `ANDROID_STORE_PASSWORD` değerlerini de ayrı secret'lara ekle. Anahtarın çevrimdışı, şifreli bir yedeğini de sakla. Dört secret'ın tamamı zorunludur: `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD` ve `ANDROID_STORE_PASSWORD`. İş akışı eksik, hatalı veya alias'ı uyuşmayan anahtarla APK üretmez. Aynı JKS dosyasını ve alias/parolaları tüm sürümlerde koru; anahtarı kaybedersen mevcut APK'nın üzerine güncelleme imzalayamazsın.

İkinci alana yalnızca Supabase'in herkese açık anon/publishable anahtarı konur. `service_role` veya secret anahtar hiçbir zaman GitHub Actions değişkeni olarak ya da uygulama içine eklenmemelidir. Değerlerden biri eksikse APK iş akışı artık yapılandırmasız ve bulut butonları pasif bir APK üretmek yerine hata vererek durur. `SUPABASE_ANON_KEY` alanı için `sb_publishable_...` veya eski `anon` anahtarı kullanılabilir; `service_role` ya da `sb_secret_...` kesinlikle kullanılmaz.

Web ve Android aynı Supabase projesini kullanacaksa yeni/boş projede [`supabase/ortak-proje-kurulumu.sql`](supabase/ortak-proje-kurulumu.sql) dosyasını bir kez çalıştır. Yalnız Android kurulumu yapıyorsan [`supabase/sema.sql`](supabase/sema.sql), ardından [`supabase/security-hardening.sql`](supabase/security-hardening.sql) dosyalarını çalıştır. Authentication bölümünde **Anonymous sign-ins** seçeneğini etkinleştir. Önemli: Android ilk açılışta anonim oturum açar. Profil bölümünde **Bu hesabı e-posta ile koru** seçeneğiyle mevcut anonim hesabını e-posta/şifre kimliğine bağlayabilirsin; böylece aynı kullanıcı kimliği ve sürüş yedekleri korunur. Yeni telefonda **Mevcut hesabıma giriş yap** ile aynı e-posta/şifreyi kullanınca bulut sürüşleri yerel geçmişe indirilir. E-posta doğrulaması açıksa Supabase'in gönderdiği onay bağlantısına tıklamalısın. Android ve web aynı Supabase kullanıcısına Google kimliği bağlama yoluyla bağlanabilir; daha önce farklı UID'lere bağlanmış hesaplar otomatik olarak birleştirilmez. Kalıcı bulut sürüş yedeği için `ride_backups` tablosunu kuran ortak SQL veya `security-hardening.sql` migration'ı uygulanmalıdır. Mevcut Android veritabanına yalnızca bu özelliği eklemek için [`supabase/ride-backup-migration.sql`](supabase/ride-backup-migration.sql) dosyasını çalıştır. Bu tablo anon oturumlara kapalıdır; sürüş yedekleri yalnızca e-posta/şifre ile kalıcılaştırılmış hesapta etkinleşir. E-posta/şifre hesabına bağlamadan sürüşler buluta yedeklenmez; yalnızca telefonda kalır. Uygulamayı silmeden veya telefon değiştirmeden önce Profil bölümünden kalıcı hesabı oluşturup yedeklemenin tamamlandığını görmelisin. APK iş akışı, release derlemesinden önce `flutter test` çalıştırır; testlerden biri başarısız olursa APK üretilmez. Güvenlik migration'ı 8 karakterli grup kodu, grup sahibi onayı, profil görünürlüğü ve 7 günlük hesap yaşı denetimi ekler. Bir geçidi panelden onaylamak için Supabase SQL Editor'de yönetici olarak `UPDATE public.crossings SET admin_onayli = true WHERE id = '<gecit-uuid>';` çalıştır. Güncel güvenlik SQL'i, değişiklikten sonra geçit durumunu ve sürücü sayacını otomatik hesaplar.

## Google hesabını mevcut Android hesabına bağlama

Profil → Sürüş yedeği ve hesap → **Google hesabımı bağla** akışı, mevcut REST
oturumunu Supabase Flutter Auth'a aktarır ve `linkIdentity(Google)` ile aynı
kullanıcıya Google kimliği ekler. UID uyuşmazlığında oturum kabul edilmez.

OAuth callback: `[ANDROID_PACKAGE_NAME]://login-callback` (değişken boşsa `io.github.kadansas.app://login-callback`). APK iş akışı aynı paket adını Manifest ve Dart yapılandırmasına aktarır.

Mevcut Supabase projesinde:
1. Authentication → Providers → Google etkin olmalı. Web'de kullanılan OAuth
   Client ID ve Client Secret Supabase panelinde kalır.
2. Authentication → URL Configuration → Redirect URLs listesine
   `io.github.kadansas.app://login-callback` ekle.
3. Authentication güvenlik ayarlarında **Manual Linking** özelliğini etkinleştir.
4. Google sağlayıcısının mevcut Supabase Callback URL'sini değiştirme.

Google kimliği başka bir Supabase kullanıcısına zaten bağlıysa Supabase bağlantıyı
reddeder. Bu yama iki UID'nin verisini otomatik birleştirmez ve kayıt silmez;
bu durum ayrıca kontrollü veri taşıma gerektirir.

Paket adını `ANDROID_PACKAGE_NAME` ile değiştirdiysen APK iş akışı callback şemasını otomatik aynı değere ayarlar; Supabase Redirect URLs listesine de o şemayı ekle.

## Bisiklet garajı

Profil → **Bisiklet garajım** yolundan kendi bisikletini, hayalindeki modeli veya bir konsepti oluşturabilirsin. Bisiklet tipi, kadro ve ayrı parça renkleri, gidon, sele, tekerlek ölçüsü, jant türü, maşa, fren, aktarma, pedal ve aksesuar seçimleri cihazda yerel olarak saklanır. Ana bisikletin rengi, ana haritadaki konum işaretinin bisiklet rengini belirler. Konum işareti hareket yönüne göre dönen bisiklet siluetidir.

Fotoğrafla başlama özelliği **DEMO**'dur: fotoğraf otomatik tanınmaz, sunucuya gönderilmez ve Garaj kaydına eklenmez; yalnızca düzenleyicide geçici referans olarak kullanılır. Kullanıcı aile seçerek en fazla üç örnek başlangıç modeli görür; tüm parçaları kendisi değiştirebilir. Garajda bütün bisiklet tipleri 3B önizlenir.

## Eski destek/hediye yaması

Eski dijital hediye, profil süsü, rozet/çerçeve, kapak ve vitrin akışları uygulamadan kaldırılmıştır. Eski 36 hediye görseli ve destek ekranı dosyaları artık kaynak paketinde bulunmaz. Yalnızca eski kayıt şemasını anlamak için gerekli model/servis referansları, test ve Supabase geçmişi arşiv olarak bırakılmıştır; yeni Garaj bunlara bağlı değildir. Eski destek akışı yeni sürümde kullanıcıya sunulmaz.

## Yerelde çalıştırma

Gerekenler: Flutter 3.35.7 (Dart SDK 3.9 veya üstü), Android SDK, Java 21 ve Python 3. Bu depo Android platform klasörünü CI sırasında üretir; ilk yerel çalıştırmada şu komutları sırayla çalıştır:

```bash
flutter create --platforms=android --org io.github.kadansas --project-name app .
python3 tool/prepare_android.py
flutter pub get
flutter run
```

Release APK:

```bash
flutter build apk --release \
  --dart-define=SUPABASE_URL="https://PROJE.supabase.co" \
  --dart-define=SUPABASE_ANON_KEY="SUPABASE_ANON_ANAHTARI"
```

APK yolu: `build/app/outputs/flutter-apk/app-release.apk`.

## Proje yapısı

- `lib/map/`: MapLibre harita, arama ve çevrimdışı bölge indirme.
- `lib/ride/`: GPS sürüş motoru, sesli yönlendirme, kaybolma yardımı.
- `lib/routing/`: BRouter rota isteği, rota modeli ve paylaşım.
- `lib/album/`: Yerel albüm, fotoğraf/not paylaşımı ve akış.
- `lib/group/`: Grup sürüşü ve grup konum işlemleri.
- `lib/garage/`: Yerel bisiklet garajı, tasarım düzenleyici ve 3B önizleme.
- `lib/privacy/`: Gizlilik açıklaması ve ev bölgesi maskeleme.
- `lib/core/kadansas_ui.dart`: Diğer mevcut ekranlarda kullanılan ortak tasarım bileşenleri ve işlev ikonları.
- `assets/icons/`: Mevcut gezinme/harita/işlev ikonları ve bisiklet GPS konum işareti. Eski hediye görselleri ve dekoratif ikon seti kaynak paketinden çıkarılmıştır.
- `assets/ikon.png`: İlk açılış ekranında kullanılan krem tema uygulama simgesi.
- `android_res/`: Krem temalı Android başlatıcı simgeleri (adaptive foreground/background ve yoğunluk boyutları).
- `.github/workflows/apk.yml`: Sabit Flutter sürümüyle APK derleme, Actions Artifact ve etiketli Release.
- `.github/workflows/flutter-test.yml`: Flutter testleri.
- `test/routing_model_test.dart`, `test/route_preferences_test.dart`, `test/gpx_export_test.dart`: Rota JSON, web ile rota parametre eşitliği ve GPX üretim testleri.
- `test/garaj_model_test.dart`: Garaj modelinin kayıt/dönüşüm ve eski kayıtlarla geriye uyumluluk testleri.
- `supabase/ortak-proje-kurulumu.sql`: Web + Android için tek proje şeması.
- `supabase/security-hardening.sql`: Grup onayı, gizlilik, oy/şikayet yaşı, yönetici geçit onayı ve kullanıcıya özel `ride_backups` tablosu.
- `supabase/ride-backup-migration.sql`: Mevcut Supabase projesine kalıcı sürüş yedeği tablosu ve anonim oturuma kapalı RLS politikaları.

## Tasarım

Arayüz, sıcak krem zemin, siyah kontur, bisiklet mavisi, kum sarısı ve mercan uyarı rengini kullanır. İkonlar emoji değildir; `assets/icons/` altında kaynak SVG ve yüksek çözünürlüklü PNG olarak tutulur. Tasarım ortaklaştırılırken harita, GPS, gizlilik, grup ve albüm işleyişleri korunmuştur.

## Bilinen sınırlar

- Rota hesaplama BRouter'ın herkese açık uç noktasını kullanır.
- Supabase yapılandırılmadığında grup, ortak albüm, akış ve geçit oylaması kullanılamaz.
- Bluetooth aktarımı, otomatik Mapillary geçit tespiti ve tam çevrimdışı yeniden rota hesabı bu sürümde bulunmaz.
- Bu çalışma ortamında Flutter/Dart SDK bulunmadığından `flutter test`, Android derlemesi ve `pubspec.lock` üretimi doğrulanamadı. GitHub Actions'taki test iş akışı bunları çalıştırır; çözümlenen `pubspec.lock` dosyası üretilip depoya eklenmelidir.
- Android anonim hesap e-posta/şifre kimliğine bağlanabilir; ancak Android hesabı web Google hesabıyla otomatik birleşmez. Tek Supabase projesi tek başına hesapları birleştirmez.
- Sürüş geçmişindeki kayda dokununca yerel iz haritada açılır; GPX dışa aktarımında ayarlı ev bölgesi çıkarılır. Sürüşler kalıcı e-posta hesabına otomatik yedeklenir, yeni telefonda aynı hesapla giriş yapınca geri yüklenir. Eski sürümlerde 100 kayıt sınırı nedeniyle daha önce silinmiş dosyalar ancak mevcut bir bulut yedeğinde varsa geri gelebilir.
- Uygulama gerçek cihazda GPS, ekran kilidi, sesli yönlendirme ve Android izinleriyle test edilmelidir.
