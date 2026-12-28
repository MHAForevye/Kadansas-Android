# KADANSAS GARAJ — ESKİ YAMANIN YERİNE GEÇECEK TAM UYGULAMA ŞARTNAMESİ

**Durum:** Yeni ana ürün yönü  
**Hedef:** Mevcut Kadansas Flutter uygulamasına Garaj özelliğini eklemek  
**Öncelik:** Önce çalışan ve dürüst bir demo; sonra kaliteli 3B katalog  
**Temel karar:** Eski dijital hediye/süs odaklı yama bu ürünün yerine geçmeyecek. Garaj onun yerine geliştirilecek.

---

## 0. Bu dokümanla alınan kesin kararlar

1. Önceki özel ikon seti/ikon çizimi çalışması durdurulmuştur. Garaj için yeni bir ikon paketi tasarlanmayacak.
2. Önceki 36 dijital hediye, profil süsü, rozet, çerçeve, unvan, isim plakası ve vitrin fikri Garaj'ın parçası değildir. Bu görsel hediye akışı yeni Garaj deneyimiyle değiştirilecektir.
3. Mevcut uygulamada zaten kullanılan harita, sürüş, albüm, GPS ve gezinme ikonları körlemesine silinmeyecektir. Bunlar başka ekranlarda kullanılıyor. Yalnızca eski hediye/ikon işine ait, artık referans edilmeyen dosyalar güvenli biçimde temizlenebilir.
4. Garaj'da kullanıcı yalnızca gerçek bisikletini kopyalamak zorunda değildir. Kendi bisikletini, hayalindeki bisikleti veya sadece denemek istediği bir konsepti oluşturabilir.
5. Fotoğrafla belirleme **demo/yardımcı başlangıç** özelliğidir. Fotoğraftan birebir 3B model, kusursuz parça tanıma veya otomatik mühendislik ölçümü yapılacağı söylenmeyecektir.
6. Kullanıcı kadro, gidon, sele, teker, fren, renk ve aksesuar gibi parçaları kendisi seçebilir. Garaj, görsel bir kurma/özelleştirme alanıdır; gerçek bisikletin mekanik uyumluluğunu veya sürüş güvenliğini onaylayan bir sistem değildir.
7. İlk sürümde bütün bisiklet tiplerini ve yüzlerce parçayı aynı anda yetiştirmeye çalışmayacağız. Önce az sayıda, iyi görünen model ve çalışan parça değiştirme akışı tamamlanacaktır.
8. Bu yama mevcut Harita, Akış, SÜR, Albüm, Profil, GPS, rota, widget ve bildirim işlevlerini bozmamalıdır.
9. İlk Garaj sürümünde gerçek ödeme, kilitli bisiklet türü veya zorunlu satın alma olmayacaktır. Eski hediye/ödeme altyapısı Garaj'a otomatik taşınmayacaktır.

## 1. Ürünün amacı

Kadansas kullanıcısı Profil içindeki **Garajım** bölümüne girer. Burada bir bisiklet tasarlar, hazır bir bisiklet tipinden başlar, fotoğrafıyla örnek eşleştirmeyi dener veya tamamen hayalindeki bisikleti kurar. Bisikletini isimlendirir, parçalarını ve renklerini değiştirir, kaydeder ve isterse profilinde sergiler.

Garaj'ın amacı kullanıcının gerçekten o bisiklete sahip olduğunu ispatlamak değildir. Garaj bir kişisel tasarım alanıdır. Kullanıcı kendi bisikletinin aynısını yapmak zorunda olmadığı gibi fotoğraf da yüklemek zorunda değildir.

### Ürünün kullanıcıya verdiği söz

- Bisikletini veya hayalindeki bisikleti kurabilirsin.
- Başlangıç modelini seçebilir, sonra parçaları kendin değiştirebilirsin.
- Fotoğrafla deneme yalnızca başlangıç için örnek öneriler sunar.
- Tasarımın fotoğraftaki bisikletle birebir aynı olacağı garanti edilmez.
- Fotoğraf kullanmadan da sıfırdan başlayabilirsin.

## 2. Eski yama ile ilişki ve temizlenecek alan

### Devreden çıkarılacak eski deneyim

QA paketindeki Yama 02'nin şu kullanıcı deneyimleri yeni Garaj'ın kapsamı değildir:

- 36 dijital hediye kataloğu ve hediye seçme akışı.
- Profil çerçevesi, rozet, unvan, banner, isim plakası, imza ve vitrin süsleri.
- Albüm/grup kapağı ve sürüş paylaşım süsü gibi hediye üzerinden açılan dekoratif ürünler.
- Hediyeyi etkinleştirme, hediye koleksiyonu ve hediye vitrini ekranları.
- Garaj özelliğiyle ilgisi olmayan hediye satın alma/hediye seçme yönlendirmeleri.

### Korunacak mevcut uygulama

- Harita, GPS, rota planlama, sürüş kaydı ve sürüş geçmişi.
- Akış, albüm, grup ve profilin Garaj dışındaki mevcut işlevleri.
- QA Yama 01'deki hızlı sürüş/canlı sürüş/istatistik/haftalık hedef widget'ları ve bildirim akışı.
- Android `MainActivity` intent köprüsü ve widget/bildirim hedef yönlendirmeleri.
- Mevcut kullanıcı hesabı, sürüş verileri, yerel kayıtlar ve Supabase bağlantısı.
- Garaj dışındaki ekranlarda kullanılan mevcut Kadansas renkleri, panelleri ve gezinme düzeni.

### Güvenli kaldırma ilkesi

Eski hediye arayüzü yeni sürümde gösterilmeyecek ve Garaj ile değiştirilecektir. Ancak eski destek tabloları, sipariş kayıtları veya kullanıcı verileri doğrudan `DROP TABLE` ile silinmeyecektir. Önce kaynak kod referansları taranır, mevcut veriler yedeklenir ve eski ekranların başka bir yerde kullanılmadığı doğrulanır. Veritabanı temizliği ayrı ve geri alınabilir bir migration olarak ele alınır.

`assets/icons/` ve `KadansasIcon` sınıfı mevcut navigasyon ve istatistik ekranlarında kullanıldığı için bu yamada topluca silinmeyecektir. Garaj'ın kendi arayüzü yeni ikon çizimleri yerine metin etiketleri, basit seçim kartları ve bisiklet önizlemeleri kullanacaktır.

## 3. Garaj nerede bulunacak?

Ana alt gezinme beş sekmeli mevcut yapısını korur:

- Harita
- Akış
- SÜR
- Albüm
- Profil

Yeni bir alt sekme eklenmeyecektir. Garaj, **Profil → Garajım** satırından açılacaktır. Böylece ana navigasyon kalabalıklaşmaz ve mevcut sekme düzeni değişmez.

Profil ekranında Garajım satırının altında kısa açıklama:

> Bisikletini veya hayalindeki modeli oluştur.

Garaj ekranında boş durum metni:

> Garajın şimdilik boş. İlk tasarımını oluşturmaya başla.

Ana buton:

> İlk bisikletimi oluştur

## 4. Kullanıcı akışı

### 4.1 Garaja giriş

Kullanıcı Profil → Garajım yolunu izler.

Garaj boşsa:
- “İlk bisikletimi oluştur” butonu gösterilir.
- Altında “Fotoğrafla dene (Demo)” ikincil seçenek olarak sunulur.
- “Fotoğraf kullanmadan başla” seçeneği de görünür olmalıdır.

Garaj doluysa:
- Kaydedilmiş bisikletler kartlar halinde gösterilir.
- Her kartta ad, seçilen tip ve statik küçük resim bulunur.
- Kullanıcı bir kartı açabilir, düzenleyebilir, kopyalayabilir veya silebilir.
- Bir bisiklet ana tasarım olarak işaretlenebilir.
- Liste ekranında her bisiklet için canlı 3B sahne çalıştırılmaz; küçük resim kullanılır.

### 4.2 Tasarımın ne olduğunu seçme

Kullanıcıya şu seçenekler sunulur:

1. **Kendi bisikletim:** Gerçek bisikletinden esinlenerek tasarla. Fotoğraf isteğe bağlıdır.
2. **Hayalimdeki bisiklet:** Gerçekte sahip olman gerekmeyen bir tasarım oluştur.
3. **Bir konsept deniyorum:** Serbestçe parça ve renk dene.

Bu seçim zorunlu bir sahiplik doğrulaması değildir. Kullanıcı istediği zaman tasarım türünü değiştirebilmelidir.

Kayıt kartında bu bilgi küçük bir metinle belirtilebilir: “Kendi bisikletim”, “Hayalimdeki” veya “Konsept”. Bu etiket, bisikletin gerçek hayatta kullanıcıya ait olduğunu iddia etmez.

### 4.3 Başlangıç modelini seçme

Kullanıcı üç yoldan biriyle başlar:

- Katalogdan bisiklet tipi seçer.
- Fotoğrafla deneme ekranını açar.
- Fotoğraf kullanmadan katalogdaki tüm mevcut tipleri inceler.

Fotoğraf yüklemek zorunlu değildir. Fotoğrafla deneme akışından çıkan kullanıcı her zaman katalog listesine geri dönebilmelidir.

### 4.4 Garaj düzenleyici

Düzenleyici ekranı şu bölümlerden oluşur:

- Üstte büyük bisiklet önizlemesi.
- Önizlemenin altında döndürme ve görünüm kontrolleri (3B model destekliyorsa).
- Alt bölümde metin etiketli parça kategorileri.
- Seçili kategorinin seçenekleri kart veya yatay liste biçiminde açılır.
- Renk ve yüzey seçimi ayrı bölümde bulunur.
- Kaydet ve vazgeç eylemleri sürekli erişilebilir olur.

Parça kategorileri:

1. Bisiklet tipi / kadro
2. Gidon
3. Sele veya koltuk
4. Ön ve arka teker
5. Jant ve lastik
6. Fren
7. Aktarma / pedal
8. Aksesuar
9. Renk ve yüzey
10. Zil ve zil görünümü (ses özelliği daha sonraki aşamaya bırakılabilir)

Kullanıcı seçimi değiştirdiğinde önizleme mümkünse hemen güncellenir. Parça henüz model olarak hazır değilse seçenek varmış gibi davranılmaz; “Daha sonra eklenecek” etiketiyle gösterilir veya katalogdan çıkarılır.

### 4.5 İsim verme ve kaydetme

Kullanıcı bisiklete bir isim verebilir. Örnek: “Akşam Turu”, “Mavi Hayal”, “Kıyı Gezisi”.

İsim boş bırakılamaz; uzunluk sınırı ve uygunsuz ad filtresi uygulanır. Kaydetme sırasında tasarım türü, model kimliği, seçilen parçalar ve renkler saklanır. Fotoğrafın kendisi varsayılan olarak kaydedilmez.

### 4.6 Profilde gösterme

Profilde Garajım özeti bulunabilir. Kullanıcı açıkça paylaşmayı seçmedikçe tasarım herkese açık olmaz. Gizlilik seçeneği daha sonra eklenebilir; ilk sürümde profil kartı yalnızca mevcut profil sisteminin izin verdiği kapsamda gösterilir.

## 5. Fotoğrafla belirleme — DEMO

Bu bölümde beklentiler özellikle düşük ve dürüst tutulacaktır. Fotoğraf tanıma, birebir kopya çıkarma veya otomatik 3B model üretme iddiası yoktur.

### Ekranda gösterilecek açıklama

> **Fotoğrafla dene (Demo)**  
> Fotoğrafın, sana yakın bir başlangıç bisikleti seçmene yardımcı olur. Bu özellik bisikletinin birebir 3B kopyasını oluşturmaz. Önerilen modeli ve bütün parçaları kendin değiştirebilirsin. İstersen hayalindeki bisikleti de tasarlayabilirsin.

Fotoğraf seçme ekranında ek açıklama:

> Bu bir deneme özelliğidir. Sonuçlar yaklaşık olabilir; doğru modeli kendin seçebilirsin.

### Demo nasıl çalışacak?

1. Kullanıcı kameradan fotoğraf çeker veya galeriden seçer.
2. Kullanıcı isterse bisiklet ailesini kendisi işaretler (Yol, Dağ, Şehir, Tur vb.). Bu seçim yoksa katalog açılır; sistem kesin tahmin yapıyormuş gibi davranmaz.
3. Demo, seçilen aile içinden katalogda bulunan en fazla üç örnek kart gösterir.
4. Fotoğraftan renk örneği alma özelliği uygulanırsa “yaklaşık renk” olarak sunulur. Kullanıcı rengi istediği an elle değiştirebilir.
5. Kullanıcı bir örnek seçebilir, “Hiçbiri değil” diyebilir veya tüm kataloğu açabilir.
6. Seçilen model Garaj düzenleyicide açılır. Kullanıcı her parçayı kendisi değiştirir.

### Demo için kesinlikle yapılmayacak iddialar

- “Bisikletini taradık.”
- “Bisikletinin aynısını 3B yaptık.”
- “Bütün parçaları fotoğraftan tanıdık.”
- “Bu model bisikletinle mekanik olarak tamamen uyumludur.”
- “Yapay zekâ bisikletini kusursuz tanıdı.”

Gerçek cihaz üzerinde eğitilmiş ve doğrulanmış bir sınıflandırma modeli yoksa fotoğrafın otomatik analiz edildiği söylenmez. İlk demo, kullanıcı seçimi ve örnek katalog kartlarıyla çalışan yardımcı bir akıştır.

### Gizlilik

- Fotoğraf işleme mümkün olduğunca cihazda yapılır.
- İlk sürümde fotoğraf sunucuya yüklenmez ve hesapta saklanmaz.
- Kullanıcı yalnızca seçtiği model ve özelleştirme değerlerini kaydeder.
- Fotoğraf yalnızca düzenleyici açıkken geçici referans olarak kullanılır; bisiklet kaydına veya sunucuya eklenmez. Geçici dosya temizliği, kullanılan `image_picker` sürümünün platform davranışı gerçek cihazda ayrıca doğrulanır.
- İleride sunucuya fotoğraf gönderilmesi planlanırsa bu, ayrı açık izin ve yeni gizlilik açıklaması gerektirir.

## 6. Bisiklet kataloğu

İlk sürümde kalite, model sayısından önemlidir. Modeli hazır olmayan bisiklet türü kullanıcıya tamamlanmış gibi gösterilmez.

### İlk demo / Aşama 0

İlk uçtan uca deneme için bir kaliteli yol bisikleti modeli yeterlidir:

- `road_race` — Yarış yol bisikleti

Bu modelde öncelikli olarak renk, gidon, sele, teker/jant, lastik ve fren değişimi denenir. İlk aşamada modelin kalitesi ve düşük seviye Android cihaz performansı onaylanmadan katalog genişletilmez.

### İlk genişletme / Faz 1

Aşağıdaki tipler sırayla eklenebilir:

| Kimlik | Görünen ad | Ayırt edici görünüm |
|---|---|---|
| `road_race` | Yarış yol | İnce lastik, hafif kadro |
| `gravel` | Gravel | Geniş dişli lastik, açılan drop gidon |
| `touring` | Tur bisikleti | Bagaj, çamurluk, uzun yol görünümü |
| `mtb_hardtail` | Dağ bisikleti | Ön süspansiyon, kalın lastik |
| `city_hybrid` | Şehir / hibrit | Dik oturuş, düz gidon |
| `step_through` | Alçak kadro | Üst borusuz kadro |
| `folding` | Katlanır | Menteşeli kadro, küçük teker |
| `e_city` | Elektrikli şehir | Batarya ve motor görünümü |
| `tandem_road` | Yol tandemi | İki sele ve iki sürüş bölümü |
| `rear_seat` | Arka oturma yerli | Bagaj üstünde yolcu minderi |

Daha sonraki fazlarda touring dışı yol çeşitleri, tam süspansiyonlu dağ, fatbike, cruiser, BMX, çocuk, üç tekerli, el pedallı ve sıra dışı tipler eklenebilir. Bunlar ilk sürümün teslim şartı değildir.

### Katalog kuralı

Bir bisiklet çeşidinin adı listede bulunuyor diye 3B model hazır sayılmaz. Katalog verisi ile gerçekten teslim edilmiş GLB dosyaları aynı kimlik üzerinden eşleştirilir. Hazır olmayan model için yanlış veya benzer başka model gösterilmez.

## 7. Parça seçimi ve özgür özelleştirme

Kullanıcı parça seçerken yalnızca birkaç önceden hazırlanmış görünüm arasında sıkıştırılmaz. Modelde gerçekten bulunan seçenekler arasından serbestçe seçim yapabilir.

### Parça grupları

**Gidon:** Düz, yükseltilmiş, drop, gravel drop, bullhorn, aero, kelebek, bıyık, geriye kıvrık şehir, cruiser, BMX ve koltuk altı tipi.

**Sele/koltuk:** İnce yarış, geniş konfor, yaylı konfor, klasik görünüm, muz sele, BMX, yolcu minderi, çocuk koltuğu, file sırtlı ve sert kabuk koltuk.

**Teker/jant/lastik:** Mevcut modele göre 12, 16, 20, 24, 26, 27.5, 29 inç ve 700c ölçü görünümleri; telli, derin profil, üç kollu ve disk jant; ince, dişli, kalın ve balon lastik.

**Fren:** Kaliper, V fren, cantilever, mekanik disk, hidrolik disk, kampana, kontrpedal ve frensiz görünüm seçeneği. Frensiz görünüm gibi seçimlerde Garaj'ın yalnızca görsel konsept oluşturduğu açıkça belirtilir; gerçek bisiklet için güvenli veya uygun olduğu söylenmez.

**Aksesuar:** Ön/arka far, çamurluk, sepet, bagaj, yan çanta, gidon çantası, suluk kafesi, ayaklık, bayrak, zincir koruma ve taşıma aksesuarları.

**Renk/yüzey:** Kadro ana rengi, ikinci renk, maşa, jant, lastik yanağı, gidon bandı, sele; parlak, mat ve metalik yüzeyler.

**Küçük görsel detaylar:** Reflektör, jant şeridi, sibop kapağı ve benzeri detaylar model hazır oldukça eklenir. Bunlar için ayrı özel ikon seti çizilmez.

### Parça özgürlüğü

- Kullanıcı seçimleri elle yapar; otomatik öneriler zorunlu değildir.
- Seçenek değiştirildiğinde önceki seçim geri alınabilir.
- Kullanıcı istediği kadar kombinasyon deneyebilir.
- Görsel olarak uyumsuz bir kombinasyon seçilirse seçim engellenmez; gerekiyorsa “Bu birleşim yalnızca görsel konsepttir; gerçek bisiklet uyumluluğunu göstermez.” uyarısı gösterilir.
- Bir parça seçeneğinin 3B karşılığı henüz yoksa uydurma önizleme yapılmaz.
- Uyumluluk uyarıları kullanıcıyı kilitlemek için değil, yanlış beklentiyi önlemek için kullanılır.

## 8. Görsel tasarım ilkeleri

- Mevcut Kadansas sıcak krem zemin, koyu metin ve mavi vurgu sistemiyle uyumlu ol.
- Garaj için yeni özel ikon ailesi çizme.
- Emoji ikon olarak kullanma.
- Kategori adlarını metin olarak yaz; gerekiyorsa basit standart Material simgeleri kullanılabilir, ancak yeni bir ikon paketi geliştirilmez.
- Ana görsel bisikletin kendisi olsun; dekoratif ikonlar değil.
- Ekranı gereksiz rozet, parıltı, çerçeve ve süslerle doldurma.
- Parça seçim kartlarında net ad, kısa açıklama ve mümkünse küçük gerçek parça önizlemesi kullan.
- Küçük ekranlarda parça seçimi yatay kaydırılabilir; ana kaydetme eylemi görünür kalmalıdır.
- Erişilebilirlik için metin, kontrast ve dokunma alanları yeterli olmalıdır.

## 9. 3B görüntüleme ve model üretimi

### Model dosyası standardı

Garaj 3B varlıkları glTF 2.0 / GLB formatında hazırlanır.

- Ölçü birimi metre.
- Orijin orta göbek çevresinde tanımlanır.
- Bisikletin yönü bütün modellerde aynı olur.
- Parça adları katalog kimlikleriyle tutarlı olur.
- Renk değişecek malzemeler ayrı adlandırılır.
- Her model için kullanım/lisans hakkı belgelenir.
- Gerçek marka, logo ve tescilli tasarım taklit edilmez.

Örnek parça kimlikleri:

- Kadro: `frame_road_race`
- Gidon: `bar_drop`
- Fren: `brake_v`
- Malzeme yuvaları: `mat_frame`, `mat_frame_accent`, `mat_rim`, `mat_tyre_wall`, `mat_tape`, `mat_saddle`
- Bağlantı noktaları: `anchor_bar`, `anchor_saddle`, `anchor_wheel_f`, `anchor_wheel_r`

### Performans

- Profil liste görünümünde sürekli canlı 3B kullanılmaz; kaydedilmiş küçük resim gösterilir.
- Canlı 3B yalnızca Garaj düzenleyicisinde açılır.
- İlk test en az bir düşük seviye Android cihazda yapılır.
- Kare hızı ve bellek kullanımı ölçülmeden model sayısı artırılmaz.
- 3B motoru seçilmeden ve gerçek GLB modeli teslim edilmeden uygulamada çalışan tam 3B özelliği varmış gibi sunulmaz.

### Paket/SDK uyumluluğu kontrolü

Mevcut ZIP'in `pubspec.yaml` dosyasında `image_picker` ve `image` bağımlılıkları vardır; fotoğraf seçimi için bunları yeniden eklemek gerekmez. Mevcut CI/README Flutter sürümü ile ilk Garaj planında adı geçen 3B paketinin gerektirdiği Flutter sürümü aynı olmayabilir. Bu nedenle:

1. 3B paketinin güncel sürüm ve SDK gereksinimi doğrulanır.
2. `.github/workflows/apk.yml` içindeki Flutter sürümü ve mevcut Dart kısıtları incelenir.
3. Paket uyumlu değilse sırf Garaj için CI sürümü gelişigüzel yükseltilmez.
4. Önce ayrı bir dalda tek GLB'li küçük deneme yapılır.
5. Android gerçek cihaz testi geçmeden ana uygulama akışına alınmaz.

## 10. Veri modeli

İlk sürüm verisi küçük ve sürümlenebilir tutulur. Fotoğraf dosyasının kendisi bisiklet kaydının parçası değildir.

Örnek kayıt:

```json
{
  "id": "uuid",
  "name": "Mavi Hayal",
  "type": "road_race",
  "originMode": "dream",
  "isMain": true,
  "photoDemoUsed": false,
  "parts": {
    "handlebar": "bar_drop",
    "saddle": "saddle_race",
    "wheelSet": "wheel_spoked_700",
    "brake": "brake_disc_mech",
    "accessories": ["light_front", "bottle_cage"]
  },
  "colors": {
    "frame": "#2F6FD1",
    "frameAccent": "#F8F4EC",
    "rim": "#171717",
    "tyreWall": "#C9A77A"
  },
  "finish": "matte",
  "thumbnailPath": "local-thumbnail-path",
  "schemaVersion": 2,
  "createdAt": "2026-12-28T10:00:00+03:00",
  "updatedAt": "2026-12-28T10:00:00+03:00"
}
```

`originMode` değerleri:

- `owned`: Kullanıcının kendi bisikletinden esinlendiği tasarım.
- `dream`: Hayalindeki bisiklet.
- `concept`: Deneme/konsept tasarım.

Bu alan sahiplik doğrulaması değildir. Kullanıcı istediğinde değiştirebilir.

### Saklanacaklar

- Bisiklet adı.
- Katalog tipi.
- Kullanıcının seçtiği parça kimlikleri.
- Renk ve yüzey değerleri.
- Tasarım türü.
- Ana bisiklet olup olmadığı.
- Küçük resim yolu ve şema sürümü.

### Saklanmayacaklar

- Fotoğrafın kendisi (ilk sürümde).
- Fotoğraftaki konum/EXIF bilgisi.
- Kullanıcının bisikletin sahibi olduğunu kanıtladığına dair bir kayıt.
- Otomatik olarak çıkarılmış, doğrulanmamış mekanik ölçüler.

### Yerel kayıt ve bulut

İlk sürümde önce yerel kayıt güvenilir biçimde tamamlanır. Bulut eşitleme ve arkadaşların 3B tasarımı görüntülemesi, mevcut hesap ve paylaşım altyapısı üzerinden ayrıca tasarlanır. Var olan sürüş yedek tablosu bisiklet tasarımlarını saklamak için gelişigüzel kullanılmaz.

## 11. Kod mimarisi ve mevcut depoya entegrasyon

Yeni özellik ayrı bir modül altında tutulmalıdır. Önerilen dizin:

```text
lib/
  garage/
    garaj.dart              # Garaj listesi ve boş durum
    garaj_editor.dart       # Bisiklet düzenleyici
    foto_demo.dart          # Fotoğrafla deneme akışı
    katalog.dart            # Bisiklet tipleri ve parça kataloğu
    model.dart              # GarajBisikleti ve JSON modeli
    servis.dart             # Yerel kayıt, silme, kopyalama
    onizleme.dart           # 3B/önizleme adaptörü
assets/
  garaj/
    models/
    thumbnails/
    parts/
```

### Mevcut dosyalara yapılacak sınırlı dokunuşlar

**`lib/profil/profil.dart`**
- Profil'e `Garajım` satırı ekle.
- Satır `Garaj()` ekranını açsın.
- Garaj modülü profil hesabı, sürüş geçmişi veya gizlilik işlevlerine müdahale etmesin.

**`lib/main.dart`**
- Ana beş sekme korunur.
- Ana bottom navigation'a Garaj sekmesi eklenmez.
- Widget/bildirim intent yönlendirmesi değiştirilmez.
- Etkinlik bandı veya eski hediye güncellemeleri kaldırılacaksa yalnızca eski destek/hediye akışına ait bağlantılar kontrollü biçimde temizlenir; GPS ve widget yaşam döngüsü kodu korunur.

**`pubspec.yaml`**
- `assets/garaj/` eklenir.
- `image_picker` ve `image` tekrar eklenmez; mevcut bağımlılıklar kontrol edilir.
- 3B bağımlılığı, SDK uyumluluğu ayrı test edildikten sonra eklenir.
- Uygulama referansları kaldırıldıktan sonra eski `assets/hediyeler/` klasörü ve 36 dekoratif görsel kaynak paketinden çıkarılır; aktif `assets/icons/` işlev ikonları korunur.

**`lib/core/tema.dart`**
- Var olan renk sistemi kullanılır; Garaj için ikinci bir tema oluşturulmaz.

**`lib/core/kadansas_ui.dart` ve `assets/icons/`**
- Bu yama sırasında mevcut ikon yardımcı sınıfı topluca silinmez; ana uygulamanın başka ekranları buna bağlıdır.
- Garaj kendi özel ikon setini üretmez.

### Eski destek/hediye kodu

Eski `lib/destek/` modülünün kullanıcıya dönük ekran, süs ve yönetim dosyaları kaldırılır; geçmiş veriyi anlamak için gereken model/servis referansları arşivlenebilir. Hediye ekranlarının, profil girişlerinin ve ana ekrandaki eski etkinlik bandının referansları ayrı ayrı bulunur. Bu eski deneyim kaldırılırken hesap giriş/çıkış akışı, sürüş yedekleri ve kullanıcı silme işlemi bozulmamalıdır. Veritabanı tabloları ve eski sipariş kayıtları, veri yedeği ve ayrıca onaylanmış migration olmadan silinmez.

## 12. Aşamalar ve teslim sırası

### Aşama 0 — Çalışan iskelet

- Profil'e Garajım girişi.
- Boş Garaj ekranı.
- Kendi bisikletim / hayalimdeki / konsept seçimleri.
- Tek `road_race` başlangıç modeli.
- Parça seçimi ve renk değiştirme akışı.
- Kaydetme, yeniden açma, düzenleme ve silme.
- Gerçek 3B motor seçilmediyse yalnızca açıkça demo olarak işaretlenmiş önizleme.

**Geçiş koşulu:** Bir kullanıcı bisiklet kurup kaydedebiliyor, uygulamayı kapatıp açınca tasarımını kaybetmiyor ve mevcut Kadansas ana işlevleri bozulmuyor.

### Aşama 1 — Fotoğraf demo ve katalog başlangıcı

- Kamera/galeriden fotoğraf seçme.
- Demo açıklaması ve açık beklenti metinleri.
- En fazla üç örnek model önerisi.
- “Hiçbiri değil / Katalogdan seç” yolu.
- Fotoğraftan yaklaşık renk örneği (uygulanabilirse).
- Faz 1 katalog tiplerinin kaliteli modelleri.

**Geçiş koşulu:** Kullanıcı fotoğrafla demo sonucunu gerçek bir tarama veya birebir kopya sanmıyor; her ekranda manuel seçim yolu var.

### Aşama 2 — 3B kalite ve profil küçük resimleri

- Seçilen GLB motoruyla etkileşimli döndürme.
- Parça yuvalarına göre model değiştirme.
- Kaydedilen tasarımdan küçük resim alma.
- Düşük seviye Android cihaz testi.

**Geçiş koşulu:** Görsel kalite, performans ve parça değiştirme aynı testte onaylanır.

### Aşama 3 — Genişletme

- Faz 2 ve Faz 3 bisiklet tipleri.
- Daha fazla parça ve aksesuar.
- İsteğe bağlı arkadaş görünümü ve paylaşım görseli.
- Kullanıcı geri bildirimine göre ek model türleri.

## 13. Test ve kabul kriterleri

### Garaj akışı

- [ ] Profil'den Garaj açılıyor.
- [ ] Boş Garaj doğru boş durum metnini gösteriyor.
- [ ] Kullanıcı fotoğrafsız tasarıma başlayabiliyor.
- [ ] Kullanıcı “Hayalimdeki bisiklet” seçebiliyor.
- [ ] Kullanıcı tasarıma isim verebiliyor.
- [ ] Kullanıcı her desteklenen parça grubunu değiştirebiliyor.
- [ ] Kullanıcı renkleri değiştirebiliyor.
- [ ] Kaydetme sonrası tasarım listede görünüyor.
- [ ] Uygulama yeniden başlatılınca kayıt korunuyor.
- [ ] Düzenleme, kopyalama ve silme doğru çalışıyor.
- [ ] Ana bisiklet seçimi doğru kaydediliyor.

### Fotoğraf demo

- [ ] Kamera veya galeriden seçim yapılabiliyor.
- [ ] İzin reddedilirse uygulama çökmüyor ve fotoğrafsız seçenek sunuluyor.
- [ ] Açıklamada “Demo” ibaresi görülüyor.
- [ ] Birebir 3B kopya üretildiği iddia edilmiyor.
- [ ] En fazla üç örnek öneri gösteriliyor.
- [ ] “Hiçbiri değil” seçeneği mevcut.
- [ ] Kullanıcı bütün parça seçimlerini kendisi değiştirebiliyor.
- [ ] Fotoğraf sunucuya gönderilmiyor.
- [ ] Fotoğraf akıştan çıkınca gereksiz kopyası tutulmuyor.

### Mevcut uygulama regresyonu

- [ ] Harita açılıyor ve konum işlevi çalışıyor.
- [ ] Sürüş başlatma, mola, devam ve bitirme çalışıyor.
- [ ] Sürüş geçmişi ve GPX dışa aktarma korunuyor.
- [ ] Rota planlama bozulmuyor.
- [ ] Albüm ve Akış sekmeleri açılıyor.
- [ ] Widget'lar ve bildirim tıklamaları doğru ekrana yönleniyor.
- [ ] Profil hesabı, e-posta ile koruma ve hesap silme akışı bozulmuyor.
- [ ] Eski hediye ekranları Garaj deneyiminin içinde görünmüyor.
- [ ] Uygulama Flutter analyze, test ve Android APK derlemesinden geçiyor.

## 14. Yayın öncesi dürüstlük kontrolü

- Fotoğraf özelliği yalnızca demo ise ekranda demo diye yazmalıdır.
- 3B model henüz yoksa kullanıcıya tam 3B düzenleyici varmış gibi gösterilmemelidir.
- Hazır olmayan bisiklet tipleri katalogda tamamlanmış gibi listelenmemelidir.
- Gerçek bisiklet uyumluluğu veya sürüş güvenliği garantisi verilmemelidir.
- Gerçek ödeme entegrasyonu yoksa ödeme veya satın alma düğmesi eklenmemelidir.
- Fotoğrafın sunucuya gitmediği söyleniyorsa ağ istekleriyle doğrulanmalıdır.
- Kullanıcı tasarımının kendi gerçek bisikleti olduğuna dair iddia üretilmemelidir.

## 15. Geliştiriciye verilecek doğrudan uygulama talimatı

Aşağıdaki talimat bu dokümanın kısa uygulama emridir:

> Mevcut Kadansas Flutter projesine, önceki dijital hediye/özel ikon odaklı yamanın yerine Garaj özelliğini ekle. Eski 36 hediye kataloğunu, profil süslerini, rozet/çerçeve/vitrin ekranlarını yeni kullanıcı deneyiminden çıkar. Ancak mevcut Harita, Akış, SÜR, Albüm, Profil, GPS, rota, widget ve bildirim işlevlerini bozma. Mevcut uygulamanın başka ekranlarda kullandığı `KadansasIcon` ve `assets/icons/` dosyalarını körlemesine silme. Profil'e “Garajım” girişi ekle; ana alt navigasyonu değiştirme. Kullanıcı kendi bisikletini, hayalindeki bisikleti veya bir konsepti tasarlayabilsin; gerçek bisiklete sahip olma veya fotoğraf yükleme şartı koyma. Fotoğrafla belirleme özelliğini her yerde “Demo” olarak sun; birebir 3B kopya veya kusursuz tanıma vaat etme. Fotoğrafı ilk sürümde sunucuya yükleme ve saklama. En fazla üç örnek katalog önerisi göster, “Hiçbiri değil” ve fotoğrafsız başlama yollarını sun. Kullanıcı her desteklenen parçayı ve rengi kendisi seçebilsin; görsel uyumsuzluk seçimleri engellemek yerine yalnızca açıklayıcı uyarı versin. İlk önce tek kaliteli yol bisikleti modeliyle uçtan uca çalışan, kaydedilebilen bir Garaj prototipi yap. Gerçek 3B motor ve GLB modelleri doğrulanmadan tam 3B özelliği varmış gibi davranma. Eski destek/hediye veritabanı kayıtlarını yedeksiz silme. Yama sonunda Flutter analyze/test/APK derlemesini ve mevcut uygulama regresyonlarını çalıştır; çalıştıramadığın kontrolleri açıkça raporla. Tüm değişiklikleri bu şartnameye göre uygula ve tamamlanan dosyaları/eklenen dosyaları listele.

---

## 16. Kaynak paket incelemesinden notlar

Bu şartname hazırlanırken verilen `Kadansas-Garaj-Plani.md` ile `Kadansas-QA-02-Destek-Birlesik.zip` incelenmiştir.

- Proje bir Flutter Android uygulamasıdır.
- Mevcut ana gezinme Harita, Akış, SÜR, Albüm ve Profil sekmelerinden oluşur.
- Profil ve ana ekran kodunda eski destek/hediye modülüne bağlantılar bulunur.
- `assets/icons/` ve `KadansasIcon` mevcut uygulamanın farklı ekranlarında kullanılmaktadır.
- Paket içinde `image_picker` ve `image` bağımlılıkları zaten bulunmaktadır.
- İlk Garaj planındaki 3B bağımlılığının SDK koşulu, mevcut CI Flutter sürümüyle ayrıca karşılaştırılmalıdır.
- QA belgelerinde Flutter testleri, gerçek cihaz davranışı ve ödeme/Supabase canlı doğrulamaları tamamlanmış kabul edilmemektedir.

Bu doküman uygulama şartnamesi ve entegrasyon talimatıdır; tek başına kaynak kod değişikliği veya çalışır APK değildir. Gerçek kod yaması, mevcut dosyalar üzerinde uygulanıp Flutter/Android ortamında test edilmelidir.


---

## Uygulama eki — Haritada bisiklet biçimli konum işareti

Harita sekmesindeki varsayılan konum oku bu sürümde bisiklet siluetiyle değiştirilir. İşaret GPS koordinatını izler, geçerli hareket yönü geldikçe döner ve Garaj'da seçilen ana bisikletin kadro rengine uyum sağlar. Garaj boşsa varsayılan mavi renk kullanılır. Bu harita işareti, tasarlanan bisikletin tüm parçalarını haritada birebir çizen küçük bir 3B model değildir; yönlü, tek renkli bir bisiklet simgesidir. Yeni ve genel bir ikon paketi oluşturulmaz.
