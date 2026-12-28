> **DURUM: KULLANICI ARAYÜZÜ DEVREDEN ÇIKARILDI.** Bu QA belgesi önceki destek/hediye yamasının tarihsel kayıt ve test referansıdır. Yeni Garaj akışında hediye, profil süsü, vitrin ve satın alma ekranları gösterilmez. Eski veritabanı tabloları ve tarihsel model/servis referansları topluca silinmemiştir; hediye ekranları, dekoratif çizimler ve 36 hediye görseli kaynak paketinden kaldırılmıştır.

# Kadansas QA kaydı — Yama 02: Geliştiriciye destek ve dijital hediyeler

## Kaynaklar
- Birleştirme tabanı: `Kadansas-QA-01-Widget-Bildirim-Birlesik.zip`
- Gelen yama: `Kadansas-destek-yamasi.zip`

## Birleştirilen özellikler
- Geliştiriciye destek ekranı ve paket kataloğu.
- Paket başına 10 dijital hediye arasından doğrulanmış işlem sonrası 2 hediye seçimi.
- Hediye koleksiyonu, etkinleştirme ve vitrin sistemi.
- Ücretsiz özel gün hediyeleri ve etkinlik duyurusu.
- Profil kartı süsleri, çerçeve, rozet, unvan, isim plakası ve banner.
- Albüm kapağı, grup kapağı/amblem, sürüş özeti teması ve sürüş paylaşım görseli.
- Yönetici ekranı, etkinlik/paket/hediye düzenleme ve yönetim kayıtları.
- Destek sistemi için Supabase SQL migration'ı ve iki Edge Function taslağı.
- 36 hediye görseli ve birim test dosyası.

## QA-01 ile uyumluluk düzeltmeleri
Gelen yama, widget/bildirim birleştirmesinden önceki bazı dosya sürümlerini içeriyordu. Dosyaları doğrudan kopyalamak aşağıdaki mevcut işlevleri bozabilirdi; birleştirme sırasında korundu:
- Native widget/bildirim intent köprüsü ve widget tıklamasını uygulama içinde hedefe yönlendirme.
- Widget ve bildirimden gelen hedef değerlerinin okunması ve widget verilerinin yenilenmesi.
- Sürüş ekranının açık/kapalı durum işareti (`SurusEkrani.acik`).
- Profildeki “Bildirimler ve haftalık hedef” ayar bağlantısı.
- Ana ekrandaki etkinlik bandı ve destek durumu yenilemesi.

## İlk kaynak incelemesi
- Destek tablolarında RLS etkinleştiriliyor; tablo erişimleri kapatılıp gerekli yönetim/işlem izinleri ve politikaları ayrı tanımlanıyor.
- Paket siparişinde anonim olmayan hesap, etkin destek zamanı, onaylı fiyat, bekleyen hediye seçimi ve günlük sipariş sayısı denetleniyor.
- Hediye seçimi, kullanıcı sahipliği ve işlem durumuyla sunucu tarafında doğrulanıyor.
- `ds_odeme_bildir` yalnızca `service_role` için yürütme izni alıyor.
- Flutter istemci kodunda `service_role` anahtarı bulunmadı.
- Hediye görsellerinin depolama kovası herkese açık okumaya açık; yükleme politikası yönetici rolüyle sınırlandırılmış.

Bu inceleme statik kaynak incelemesidir; canlı Supabase projesine bağlanılarak güvenlik testi yapılmış değildir.

## Kritik sınır: gerçek ödeme henüz bağlı değil
- `odeme-baslat` Edge Function şu anda bilerek HTTP 501 döndürüyor ve tahsilat başlatmıyor.
- `odeme-bildirimi` belirli bir ödeme sağlayıcısına göre tamamlanmış değildir; genel HMAC şablonudur.
- Veritabanında `odeme_acik` varsayılanı `false` olarak kalır.
- Paket siparişi/hediye seçimi akışı kaynakta hazırlanmıştır; gerçek kart tahsilatı ve otomatik ödeme bildirimi henüz çalışır kabul edilemez.
- Yönetim ekranındaki gerçek ödeme anahtarı, sağlayıcı entegrasyonu ve imza doğrulaması tamamlanmadan açılmamalıdır.
- Uygulama içi destek bildirimi bu yamada bulunmuyor.

## Yapılan kontroller
- Gelen ZIP ve oluşturulan ZIP bütünlük kontrolünden geçti.
- QA-01 tabanındaki hiçbir dosya silinmedi.
- Önceki sürümdeki `assets/hediyeler/` klasörü (36 görsel) bu kaynak paketinden çıkarılmıştır. `pubspec.yaml` artık yalnızca uygulamanın aktif ikonları ile yeni bisiklet konum simgesini içerir.
- SQL kataloğunda başvurulan 36 `asset:` görselinin tamamı projede bulundu.
- Android kaynak klasöründeki 7 XML dosyası ayrıştırıldı.
- Önceki widget/bildirim köprüsü, bildirim ayar ekranı bağlantısı ve sürüş ekranı durum işareti kaynakta kontrol edildi.
- İstemci Dart kaynaklarında Supabase `service_role` anahtarı bulunmadı.

## Henüz doğrulanmayanlar
- Bu çalışma ortamında Flutter, Dart, Android SDK, PostgreSQL istemcisi ve Deno bulunmadığından `flutter pub get`, `dart format`, `flutter analyze`, `flutter test`, APK derlemesi ve SQL migration yürütmesi yapılamadı.
- `test/destek_test.dart` eklendi; testler çalıştırılmış değildir.
- Gerçek Android cihaz testi yapılmadı.
- Canlı Supabase RLS davranışı, yönetici hesabı, Storage yükleme/okuma ve ödeme webhook'u test edilmedi.
- Bildirim/ödeme sağlayıcısı ve Play Store ödeme kuralları için yayın öncesi ayrıca doğrulama gerekir.

## Kurulum notu
Mevcut Supabase ana şeması ve güvenlik migration'ları kurulduktan sonra `supabase/destek-sistemi.sql` bir kez çalıştırılmalıdır. Yönetici hesabı ve etkinlik ayarları `DESTEK_SISTEMI.md` içindedir. Bu ZIP yalnızca kaynak ve migration dosyalarını içerir; canlı veritabanına uygulanmış değildir.

## Yayın kararı
Kaynak kod birleştirmesi tamamlandı. Gerçek ödeme sağlayıcısı, Flutter derlemesi, SQL/Edge Function canlı testi ve gerçek cihaz QA'sı tamamlanmadığından bu paket **yayına hazır olarak onaylanmamıştır**.
