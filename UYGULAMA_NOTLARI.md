# Android sürümü — yapılan değişiklikler ve açık kalanlar

## Uygulananlar
- Aktif sürüş izi, mesafe ve rota her 10 saniyede uygulama belgelerindeki dosyaya yazılıyor; uygulama açılışında 24 saat içindeki yarım sürüş için devam/sil soruluyor.
- Tamamlanan sürüşün tam izi dosyada, tarih/süre/mesafe özeti yerel geçmiş dizininde tutuluyor; geçmişten silme eklendi. Sürüş kimliği yedek boyunca korunuyor; kayıt yazımı sırasında çökme olursa aynı sürüş ikinci kez eklenmiyor.
- Sürüş motoruna mola/devam eklendi; mola süresi sürüş süresine sayılmıyor ve duraklatma sırasında GPS/grup konum döngüsü duruyor; uygulama kapalıyken geçen mola süresi de yedekten doğru hesaplanıyor.
- Ses düğmesinde Sesli/Sessiz metni eklendi.
- Grup kodu 8 hex karakter oldu; katılım grup sahibinin onayına bağlandı. Geçit oy/bildirim/şikayet işlemlerinde 7 günlük hesap yaşı kontrol ediliyor. Geçitler yönetici onayı olmadan rotada kullanılmıyor.
- Android ve web şemaları için tablo adı çakışması olmayan ortak SQL kurulum dosyası eklendi.
- BRouter rota önbelleği eklendi; ağ/servis hatasında süresi geçmiş son rota yedek olarak döndürülebiliyor.
- Flutter sürümü CI'da sabitlendi, kalıcı JKS secret desteği ve rota modeli testi eklendi. Android/web rota tercih anahtarları ve değerleri aynı sözlüğe hizalandı.

## Açık kalan / kullanıcı kurulumu isteyenler
- Flutter/Dart bu çalışma ortamında bulunmadı; Flutter testi ve APK derlemesi burada çalıştırılamadı.
- `pubspec.lock` üretilip depoya eklenmeli; CI sürümü sabit olsa da çözülmüş paket kilidi bu ZIP'te yok.
- Kalıcı APK anahtarını kullanıcı oluşturmalı, GitHub Secrets'a koymalı ve şifreli çevrimdışı yedeğini saklamalı. Secret olmadan alınan APK debug/test anahtarıyla imzalanır.
- Android uygulaması şu an Supabase anonim oturum açıyor. Web'deki Google hesabına bağlanma/hesap birleştirme ve ortak tercih senkronu tamamlanmadı. Tercih değerleri uyumlu olsa da kullanıcı kimlikleri farklı kalır.
- Harita indirme MapLibre çevrimdışı bölge deposunu kullanıyor; cihazın uygulama verisini temizlemesi veya uygulamayı kaldırması indirmeleri siler. Bunlar uygulama içi otomatik temizlikten ayrı tutulur.
- Gerçek cihazda GPS, süreç öldürme, arka plan davranışı, rota devamı ve grup onay akışı test edilmeli.

## Garaj yaması ve harita konum işareti
- Profil içine yerel Bisiklet Garajı eklendi; kullanıcı kendi bisikletini, hayalindeki modeli veya konsepti kaydedebilir.
- Fotoğraf akışı açıkça DEMO olarak etiketlidir; otomatik tanıma veya birebir 3B kopya vaat etmez. Fotoğraf sunucuya gönderilmez ve garaj kaydında tutulmaz.
- Parça seçenekleri ve renkler yerel tasarım kaydında tutulur.
- Yarış yol bisikleti (`road_race`) 3B önizlenir; diğer tipler 2B şema kullanır. 3B, ek paket ya da native eklenti olmadan `lib/garage/garaj_3d_sahne.dart` içinde Dart ile çizilir (`interactive_3d` kullanılmadı).
- 3B modeli olmayan gidon/sele/jant/maşa/fren/pedal/aktarma seçiminde standart parça saydam gösterilir ve ekranda yazılır. Aksesuarlardan yalnız suluk kafesi 3B'de görünür.
- Model: `assets/garaj/models/road_race_v2.glb`; kaynak betik `tool/build_road_bike_glb.py` (numpy + trimesh). Parça adları değişirse `garaj3dStil` ve `test/garaj_3d_sahne_test.dart` güncellenmeli.
- Gerçek cihazda denenmeli: döndürme akıcılığı (özellikle eski telefonlar), yakınlaştırma, küçük ekran düzeni.
- Ana Harita sekmesindeki GPS oku, seçilen ana bisikletin kadro rengini kullanan ve geçerli hareket yönüne dönen bisiklet siluetiyle değiştirilmiştir.
- Eski hediye ekranları/dekoratif görseller kaldırılmış; eski sunucu tabloları yedeksiz silinmemiştir.

## Arama, rota ve sürüş analizi güncellemesi
- Yeni arama hedefi değiştirir; ara durak ayrı düğmeyle eklenir.
- Kaydedilen noktaya ad verilir, sonradan değiştirilebilir, aramada en üstte çıkar.
- Rota oluştururken GPS zayıfsa son 6 saat içindeki son konum kullanılır. İnternet uyarısı yalnızca bağlantı hatasında çıkar.
- Türkçe ses yoksa sürüş ekranında uyarı görünür.
- Harita teması 07:00 ve 19:00'da açık ekranda da yenilenir.
- Yazarken Photon önerileri gelir (3 harften sonra).
- Canlı ve sürüş sonrası analiz: hız, hareket/duruş, yükseklik, eğim, tırmanışlar. Eski sürüşlerde ölçüm olmadığı için analiz görünmez.
- Gerçek cihazda denenmeli: analiz eşikleri (`lib/ride/analiz.dart` başındaki sabitler), tema değişimi ve ses uyarısı.

## Harita işaretleri
- Mola yeri: mavi fincan, turuncu duman. Yaya geçidi: sarı levha, iple yürütülen bisiklet. Ara durak: sarı yarış bayrağı. Hedef kırmızı nokta olarak kaldı.
- Geçit levhasının köşe noktası: mavi doğrulanmış/onaylı, kırmızı aday, gri askıda. Köşesinde nokta olmayan levha, rotanın yaya geçidinden geçtiği yerdir.
- Resimler `assets/icons/` içinde (svg + png); boyutları `lib/map/harita.dart` içindeki `_isaretler` tablosunda.
- Gerçek cihazda denenmeli: işaret boyutları, dokunma ve gece teması.
