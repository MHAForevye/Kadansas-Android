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
Profil bölümünde hesabını e-posta/şifre ile kalıcılaştırmayı seçersen tamamlanmış sürüşlerin tam GPS izi, başka telefona geri yüklenebilmesi için Supabase'deki yalnızca sana açık (RLS korumalı) yedek tablosuna aktarılır. Bu bağlantıyı kurmazsan sürüş izleri telefonda kalır. GPX olarak dışa aktardığın izlerden ayarlı ev bölgesi çıkarılır.

Dışarıya gidenler
• Rota hesabı için başlangıç ve hedef noktaları brouter.de sunucusuna gider. Ev bölgesindeki uçlar bölgenin kenarıyla değiştirilir.
• Harita görüntüsü OpenFreeMap'ten, adres arama ve istasyonlar OpenStreetMap servislerinden alınır.
• Grup, paylaşım ve geçit verileri (kurulduysa) Supabase sunucusunda saklanır. Canlı konum geçmişi tutulmaz.
• Geçit bildirirken bulunduğun nokta sunucuya gider; kimin bildirdiği başkalarına gösterilmez.

Hakların
Profil sekmesinden hesabını ve verilerini silebilirsin.

Kullanım şartları
Rota yalnızca bir öneridir. Trafik kurallarına uymak ve geçitleri kendin kontrol etmek senin sorumluluğundur.
''';

const pilRehberi =
    'Bazı telefonlar, özellikle Xiaomi ve Redmi, ekran kapalıyken uygulamayı '
    'durdurur.\n\nAçılacak ekranda "Pil" veya "Pil tasarrufu" bölümünden '
    '"Kısıtlama yok" seçeneğini işaretle.';
