# Profil sayfası yenilemesi

## Kurulum
1. Yamadaki dosyaları deponun köküne aynı klasör yapısıyla kopyala.
2. Supabase > SQL Editor içinde `supabase/profil-migration.sql` dosyasını bir kez çalıştır.
3. Push et; **Kadansas APK** iş akışı test edip APK üretir. `apk.yml` değiştirilmedi.

## Yapılanlar
- Üst başlık, bisiklet vitrini (3B model veya fotoğraf, arka plan seçimi), profil kimliği.
- Dört istatistik kartı ve beş sekme; grafik, son sürüş, başarılar, rekorlar.
- Arkadaşlık: kod/ad ile arama, istek, kabul/ret, geri çekme, çıkarma, davet.
- Dört profil çerçevesi; ayarlarda üç kategori ve oturum kapatma.

## Yapılmayanlar / sınırlar
- Profil görünürlüğü ve sürüş paylaşım izni ayarı yok. Sürüşler zaten yalnızca sahibine açık.
- Anlık (push) arkadaşlık bildirimi yok; istekler uygulama açılınca görünür.
- Çevrimiçi / son aktif bilgisi yok.
- "Dengeli rota" seçeneği eklenmedi; mevcut rota tercihleri korundu.
- Son sürüşteki küçük harita, karosuz GPS izi çizimidir.
- Arkadaş profilinde sürüş istatistiği gösterilmez.
