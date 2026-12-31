# Worker kurulumu

Worker, D1'in içinde oluşturulmaz. Ayrı bir şeydir ve D1'i "bağlama" (binding) ile kullanır.
Panelden elle Worker açman gerekmez; GitHub Actions oluşturur.

1. Cloudflare hesabında **Workers & Pages** sayfasını bir kez aç. İlk girişte
   `workers.dev` alt alan adı sorarsa bir ad seç. **Account ID** bu sayfada görünür.
2. Profil simgesi → **API Tokens → Create Token → Edit Cloudflare Workers** şablonu.
   İzinlere **Account → D1 → Edit** satırını da ekle.
3. D1 veritabanının sayfasındaki **Database ID** değerini kopyala.
4. GitHub → Settings → Secrets and variables → Actions:
   - Secrets: `CLOUDFLARE_API_TOKEN`, `CLOUDFLARE_ACCOUNT_ID`
   - Variables: `D1_DATABASE_ID` (veritabanının adı `kadansas` değilse `D1_DATABASE_NAME` de)
   - `SUPABASE_URL` ve `SUPABASE_ANON_KEY` APK derlemesi için zaten tanımlı.
5. Actions → **Cloudflare Worker → Run workflow**. Günlüğün sonunda
   `https://kadansas-grup.<adın>.workers.dev` adresi yazar.
6. Tarayıcıda `<adres>/health` aç: `{"ok":true,"supabase":true,"d1":true}` görmelisin.
7. GitHub Variables içine `CLOUDFLARE_API_URL` = bu adres. Ardından **Kadansas APK**
   iş akışını yeniden çalıştır ve yeni APK'yı gruptaki **herkese** kur.

D1 tabloları (`kd_mesaj`, `kd_iz`) ilk kullanımda kendiliğinden oluşur; SQL çalıştırma.
Canlı konum D1'de değil, Worker'ın Durable Object deposunda tutulur.
