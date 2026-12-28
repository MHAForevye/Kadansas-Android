# Kadansas QA kaydı — Yama 01: Widget ve bildirimler

## Kaynaklar
- Başlangıç sürümü: `Kadansas-Android-tam.zip`
- Gelen yama: `Kadansas-widget-bildirim.zip`
- Bu paket, gelen yamanın üzerine yapılan küçük entegrasyon düzeltmelerini içerir.

## Birleştirilen özellikler
- Hızlı sürüş widget'ı.
- Canlı sürüş widget'ı.
- İstatistik widget'ı.
- Haftalık hedef widget'ı.
- Sürüş kaydedildi bildirimi.
- Haftalık hedefin yarısına ve tamamlanmasına ilişkin bildirim.
- Kullanıcının seçtiği gün ve saatte sürüş hatırlatıcısı.
- Bildirimler ve haftalık hedef ayar ekranı.
- Widget/bildirim tıklamalarının uygulama içindeki hedef ekrana yönlendirilmesi.

## Entegrasyon düzeltmeleri
- İstatistik widget'ının hedefi Profil yerine SÜR sekmesine alındı. Bu sekmede sürüş geçmişi bulunur.
- Bildirim ayar ekranındaki `TextEditingController` dispose ediliyor.
- Android `MainActivity.onNewIntent` içinde yeni intent, Activity intent'i olarak da güncelleniyor.

## Yapılan kontroller
- Başlangıç paketi ile gelen yama dosya bazında karşılaştırıldı; dosya silinmesi tespit edilmedi.
- `prepare_android.py` Python sözdizimi kontrolünden geçti.
- Android hazırlık betiği örnek bir Android proje iskeletinde iki kez çalıştırıldı; yinelenen receiver/izin eklemedi.
- Oluşturulan manifestte dört widget receiver'ı ve hatırlatıcı receiver'ı bulundu.
- Eklenen Android kaynak XML dosyaları XML ayrıştırıcısından geçti.
- ZIP bütünlüğü kontrol edildi.

## Henüz doğrulanmayanlar
- Bu çalışma ortamında Flutter/Dart SDK bulunmadığından `flutter pub get`, `flutter analyze`, `flutter test` ve APK derlemesi çalıştırılamadı.
- Gerçek Android cihazda widget ekleme/kaldırma, launcher uyumluluğu, uygulama kapalıyken bildirim, yeniden başlatma sonrası hatırlatıcı ve pil tasarrufu/Doze davranışı test edilmedi.
- Android 13 ve üzerindeki bildirim izni, ayar değişikliklerinden sonra `kur` çağrısıyla isteniyor. İzin reddedildiğinde uygulama içinde açık bir izin durumu/ayar yönlendirmesi gösterilmiyor; cihaz testinde ayrıca kontrol edilmeli.
- Ödeme ve dijital hediye özellikleri bu yamada bulunmuyor.

## Yayın kararı
Bu paket kaynak kod entegrasyonu olarak birleştirilmiştir; gerçek cihaz ve derleme doğrulamaları tamamlanmadığı için yayın onayı verilmiş değildir.
