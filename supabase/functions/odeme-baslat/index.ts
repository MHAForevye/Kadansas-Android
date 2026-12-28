// Ödeme sağlayıcısı HENÜZ SEÇİLMEDİ. Bu fonksiyon bilerek tahsilat başlatmaz.
// Sağlayıcı seçilince: (1) Authorization'daki kullanıcıyı doğrula, (2) ds_islemler'den
// işlemi ve tutarı SUNUCUDA oku (istemcinin gönderdiği tutara güvenme), (3) sağlayıcının
// ödeme sayfasını oluştur ve { "url": "https://..." } döndür.
Deno.serve(() =>
  new Response(JSON.stringify({ message: 'Ödeme sağlayıcısı henüz bağlanmadı. Tahsilat yapılmadı.' }), {
    status: 501,
    headers: { 'Content-Type': 'application/json' },
  }));
