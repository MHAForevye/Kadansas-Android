/// Taslak metin: yayınlamadan önce bir hukukçuya gösterilmeli.
const gizlilikMetni = '''
TASLAK AYDINLATMA METNİ VE KULLANIM ŞARTLARI

Hangi veriler işlenir?
• Konum: rota çizmek, yönlendirmek ve istersen grubunla paylaşmak için.
• Fotoğraf ve not: yalnızca senin eklediklerin. Konum bilgisi (EXIF) silinir.
• Takma ad, tercihler, geçit bildirimlerin.

Telefonda kalanlar
Ev konumunun ayarı ve "Sadece ben" paylaşımların telefonda kalır.

İsteğe bağlı sürüş yedeği
Ayarlar → Hesap ve oturum bölümünde hesabını e-posta/şifre ile kalıcılaştırmayı seçersen tamamlanmış sürüşlerin tam GPS izi ile hız ve yükseklik ölçümleri, başka telefona geri yüklenebilmesi için Supabase'deki yalnızca sana açık (RLS korumalı) yedek tablosuna aktarılır. Bu bağlantıyı kurmazsan sürüş izleri telefonda kalır. GPX olarak dışa aktardığın izlerden ayarlı ev bölgesi çıkarılır.

Dışarıya gidenler
• Rota hesabı için başlangıç ve hedef noktaları brouter.de sunucusuna gider. Ev bölgesindeki uçlar bölgenin kenarıyla değiştirilir.
• Harita görüntüsü OpenFreeMap'ten, adres arama ve istasyonlar OpenStreetMap servislerinden alınır. Arama kutusuna yazarken (3 harften sonra) öneri için metin Photon'a gönderilir. Arama yaptığında yazdığın metin ve yaklaşık (1 km'ye yuvarlanmış) konumun OpenStreetMap Nominatim ile Photon (komoot) servislerine gider.
• Grup, paylaşım ve geçit verileri (kurulduysa) Supabase sunucusunda saklanır. Canlı konum geçmişi tutulmaz.
• Profil ve arkadaşlık (kurulduysa): takma ad, kullanıcı adı, biyografi, profil fotoğrafı ve çerçeven Supabase'e gönderilir ve giriş yapmış diğer kullanıcılara görünür. Arkadaşlık istekleri de orada saklanır.
• Geçit bildirirken bulunduğun nokta sunucuya gider; kimin bildirdiği başkalarına gösterilmez.

Önceki sürümlerdeki destek işlemleri
Önceki sürümlerde destek/hediye özelliğini kullandıysan, bu işlemlere ait geçmiş envanter veya işlem kayıtları Supabase tarafında saklanıyor olabilir. Bu sürümde yeni hediye satın alma, hediye seçme veya profil süsü etkinleştirme akışı sunulmaz. Eski sunucu kayıtları bu yama kapsamında topluca silinmez. Önceki ödeme kayıtları, ilgili hizmetin yasal ve muhasebe saklama yükümlülüklerine göre hesap ilişkisinden ayrıştırılarak tutulabilir.

Hakların
Profil → Ayarlar → Hesap ve oturum bölümünden hesabını ve verilerini silebilirsin.

Kullanım şartları
Rota yalnızca bir öneridir. Trafik kurallarına uymak ve geçitleri kendin kontrol etmek senin sorumluluğundur.
''';

const pilRehberi =
    'Bazı telefonlar, özellikle Xiaomi ve Redmi, ekran kapalıyken uygulamayı '
    'durdurur.\n\nAçılacak ekranda "Pil" veya "Pil tasarrufu" bölümünden '
    '"Kısıtlama yok" seçeneğini işaretle.';
