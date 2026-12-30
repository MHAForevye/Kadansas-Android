# Kadansas Android — Cloudflare hibrit bağlantı notu

- Supabase kullanıcı kimliği ve grup üyeliğinin tek yetkili kaynağıdır.
- `CLOUDFLARE_API_URL` derleme değişkeni boşsa Android mevcut Supabase RPC grup konum yoluna geri döner.
- Worker URL'si tanımlıysa `lib/data/edge_grup.dart` önce Supabase oturumundan kısa ömürlü grup bileti alır; GPS konumlarını Cloudflare Durable Object'e iletir ve grup üyelerini WebSocket akışından alır.
- Normal hareket aralığı 15 saniye, durma 60 saniye, acil/yakın dönüş 5 saniyedir. Worker güncellemeleri grup bazında 5 saniyelik paketlerle yayınlar.
- Mola verildiğinde WebSocket kapatılır ve kullanıcının son canlı konumu silinir. Sürüş yeniden başlayınca yeni GPS konumu gönderilir.
- Worker erişilemiyorsa grup konumu ve üye listesi için eski Supabase RPC yolu kullanılmaya devam eder.
- `lib/data/edge_grup.dart` içinde sohbet ve grup izleri için API metotları bulunur. Bu projede henüz bu metotları kullanan sohbet/iz arşivi ekranı yoktur; UI ayrıca eklenmelidir.

GitHub Actions → Settings → Secrets and variables → Actions → Variables içine `CLOUDFLARE_API_URL` ekle. APK workflow'u bu değişkeni `--dart-define` ile derlemeye aktarır.
