> **ARŞİV NOTU — ESKİ SİSTEM:** Bu belge önceki dijital hediye/destek yamasını açıklar. Garaj sürümünde bu satın alma ve hediye arayüzleri kullanıcıya sunulmaz. Aşağıdaki teknik bilgiler yalnızca tarihsel/geri dönüş referansı içindir; yeni Garaj bunlara bağlı değildir. Veritabanı tabloları ayrıca yedek ve migration planı olmadan silinmemelidir.

# Geliştiriciye destek ve dijital hediye sistemi

## Kurulum
1. Supabase > SQL Editor: `supabase/destek-sistemi.sql` dosyasını çalıştır (mevcut kurulumdan sonra).
2. Uygulamada hesabını e-posta ile koru, sonra SQL Editor'de kendini yönetici yap:
   `insert into public.ds_yoneticiler select id from auth.users where email = 'sen@ornek.com';`
3. Profil > **Destek yönetimi**: fiyatları onayla, etkinliği aç. Örnek etkinlikler KAPALI gelir.
   Ramazan/Kurban etkinliğini tarihleriyle ekleyip ücretsiz hediyesini bağla.

## Ödeme (henüz bağlı değil)
Uygulama gerçek tahsilat yapmaz: `odeme_acik` kapalıdır ve `odeme-baslat` 501 döner.
Sağlayıcı seçilince `supabase/functions/` altındaki iki fonksiyon ona göre tamamlanır.

**Sağlayıcı önerisi:** iyzico veya PayTR (ikisi de TL ile çalışan, barındırılan ödeme sayfası sunan
lisanslı kuruluşlar). Gereken: satıcı hesabı (kimlik/vergi bilgisiyle), API anahtarı, gizli anahtar.
Komisyon ve başvuru koşulları değiştiği için güncel teklifi kuruluştan al. Anahtarlar yalnızca
Supabase secrets'a konur, uygulamaya asla.

**Google Play:** APK'yı GitHub'dan dağıtırken bu kural uygulanmaz. Play'de yayınlarsan uygulama içi
dijital içerik satışı Play kurallarına tabidir. Google, Türkiye'de alternatif ödemeye 31.12.2026'ya
kadar izin vereceğini duyurdu; kayıt, teknik şartlar ve hizmet ücreti koşullarını Play Console'dan
kontrol et.

### Para çekmeden uçtan uca deneme (test projesinde)
1. Yönetim panelinde bir etkinliği aç ve "Gerçek ödeme açık"ı aç.
2. Uygulamada orta paketi seç, ödemeye geç. "Sağlayıcı bağlanmadı" uyarısı gelir; sipariş açılmıştır.
3. SQL Editor:
   `select public.ds_odeme_bildir(id, 'deneme', id::text, id::text, 'tamamlandi', tutar_kurus)
    from public.ds_islemler where durum = 'bekliyor' order by olusturma desc limit 1;`
4. Uygulamayı yeniden aç: "Hediyeni seç" görünür.
5. Denemeden sonra ödemeyi tekrar kapat.

## Hediyelerin göründüğü yerler
| Tür | Ekran |
|---|---|
| Çerçeve, rozet, unvan, kart teması, banner, plaka, işaret/amblem, vitrin | Profil kartı (yeni); akışta yazar adına dokununca da görünür |
| Paylaşım şablonu, damga/mühür | Sürüş ayrıntısı / özeti > Görsel olarak paylaş (yeni) |
| Sürüş özeti teması | Sürüş özeti |
| Albüm kapağı | Albüm sekmesi ve yer albümü |
| Grup amblemi, grup kapağı | SÜR sekmesindeki grup kartı, **yalnızca kendi ekranında** |

## Verilen kararlar
- İade edilen işlemin iki hediyesi kullanımdan kalkar; kayıt silinmez.
- Ücretli destek için e-posta ile korunmuş hesap gerekir (anonim hesap silinince hediyeler kaybolur).
- Onaylanmamış fiyatlı paketler (25 TL, 100 TL) görünür ama satılmaz.
- 10 Kasım sunucuda ve uygulamada sabittir; panelden açılamaz.
- Acil kapatma destek ekranı, ödeme ve duyuruyu kapatır. Ücretsiz hediye profilden alınabilir;
  yas gününde o da kapalıdır. Ödenmiş ama seçilmemiş hediye her durumda seçilebilir.
- Şehir kullanıcı tarafından isteğe bağlı seçilir; konum alınmaz.

## Açık kalanlar
- Sözleşme, ön bilgilendirme ve diğer hukuki metinler uygulama sahibinden gelmeli.
- Uygulamada bildirim sistemi olmadığı için "destek bildirimi" yoktur.
- Mühür animasyonsuzdur. Paylaşım görselinde harita zemini yoktur.
- Flutter derlemesi ve gerçek cihaz denemesi yapılmadı.
