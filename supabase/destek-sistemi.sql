-- Kadansas — geliştiriciye destek ve dijital hediye sistemi.
-- sema.sql + security-hardening.sql (veya ortak-proje-kurulumu.sql) çalıştırıldıktan SONRA,
-- Supabase > SQL Editor içinde tamamını bir kez çalıştır. Tekrar çalıştırmak güvenlidir.
--
-- Yönetici eklemek için (e-posta ile korunmuş hesabının kimliği):
--   insert into public.ds_yoneticiler select id from auth.users where email = 'sen@ornek.com';

-- ------------------------------------------------------------ tablolar
create table if not exists public.ds_yoneticiler (
  user_id uuid primary key references auth.users (id) on delete cascade
);

create table if not exists public.ds_ayarlar (
  id boolean primary key default true check (id),
  acil_kapatma boolean not null default false,
  odeme_acik boolean not null default false
);
insert into public.ds_ayarlar (id) values (true) on conflict do nothing;

create table if not exists public.ds_paketler (
  id text primary key check (id in ('starter', 'middle', 'large')),
  ad text not null,
  aciklama text not null default '',
  fiyat_kurus int not null check (fiyat_kurus between 100 and 10000000),
  fiyat_onayli boolean not null default false,
  aktif boolean not null default true,
  sira int not null default 0
);
insert into public.ds_paketler values
  ('starter', 'Başlangıç Desteği', 'Sade ve sıcak tasarımlar.', 2500, false, true, 1),
  ('middle', 'Orta Destek', 'Karbon, neon ve metalik tasarımlar.', 5000, true, true, 2),
  ('large', 'Büyük Destek', 'Obsidyen, altın ve sinematik tasarımlar.', 10000, false, true, 3)
on conflict (id) do nothing;

create table if not exists public.ds_hediyeler (
  id text primary key check (id ~ '^[a-z0-9_]{3,60}$'),
  ad text not null,
  aciklama text not null default '',
  kategori text not null check (kategori in (
    'profile_frame', 'profile_badge', 'profile_title', 'profile_card_theme',
    'route_share_template', 'ride_summary_theme', 'album_cover', 'group_emblem',
    'route_stamp', 'profile_banner', 'group_cover', 'collection_display',
    'profile_signature', 'profile_plate')),
  katman text not null check (katman in ('starter', 'middle', 'large', 'free')),
  gorsel text not null check (gorsel ~ '^(asset:[a-z0-9_]+|https://.+)$'),
  ekran text not null default '',
  yazi_rengi text not null default '#171717' check (yazi_rengi ~ '^#[0-9A-Fa-f]{6}$'),
  aktif boolean not null default true,
  sira int not null default 0
);

create table if not exists public.ds_etkinlikler (
  id uuid primary key default gen_random_uuid(),
  ad text not null check (char_length(ad) between 1 and 80),
  aciklama text not null default '' check (char_length(aciklama) <= 500),
  gorsel text check (gorsel is null or gorsel ~ '^https://.+'),
  baslangic timestamptz not null,
  bitis timestamptz not null,
  hedef text not null default 'herkes' check (hedef in ('herkes', 'sehir')),
  sehir text,
  acik boolean not null default false,
  destek_acik boolean not null default true,
  check (bitis > baslangic),
  check (hedef = 'herkes' or sehir is not null)
);

create table if not exists public.ds_etkinlik_hediyeleri (
  etkinlik_id uuid not null references public.ds_etkinlikler (id) on delete restrict,
  hediye_id text not null references public.ds_hediyeler (id),
  baslangic timestamptz,
  bitis timestamptz,
  primary key (etkinlik_id, hediye_id)
);

create table if not exists public.ds_kapali_gunler (
  id uuid primary key default gen_random_uuid(),
  ad text not null,
  tur text not null default 'yas' check (tur in ('yas', 'kapali')),
  baslangic date not null,
  bitis date not null,
  her_yil boolean not null default false,
  check (bitis >= baslangic)
);

create table if not exists public.ds_islemler (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references auth.users (id) on delete set null,
  paket_id text not null references public.ds_paketler (id),
  tutar_kurus int not null,
  durum text not null default 'bekliyor'
    check (durum in ('bekliyor', 'tamamlandi', 'basarisiz', 'iade')),
  saglayici text,
  saglayici_islem_id text,
  secim_zamani timestamptz,
  olusturma timestamptz not null default now(),
  guncelleme timestamptz not null default now(),
  unique (saglayici, saglayici_islem_id)
);
create index if not exists ds_islemler_kisi on public.ds_islemler (user_id);

-- Aynı bildirim ikinci kez gelirse birincil anahtar sayesinde yok sayılır.
create table if not exists public.ds_islem_olaylari (
  saglayici text not null,
  olay_id text not null,
  islem_id uuid not null references public.ds_islemler (id),
  durum text not null,
  zaman timestamptz not null default now(),
  primary key (saglayici, olay_id)
);

create table if not exists public.ds_envanter (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  hediye_id text not null references public.ds_hediyeler (id),
  kaynak text not null check (kaynak in ('destek', 'ucretsiz')),
  islem_id uuid references public.ds_islemler (id),
  etkinlik_id uuid references public.ds_etkinlikler (id),
  etkin boolean not null default false,
  vitrinde boolean not null default false,
  iptal boolean not null default false,
  zaman timestamptz not null default now()
);
create unique index if not exists ds_env_destek on public.ds_envanter (user_id, hediye_id)
  where kaynak = 'destek' and not iptal;
create unique index if not exists ds_env_ucretsiz on public.ds_envanter (user_id, hediye_id, etkinlik_id)
  where kaynak = 'ucretsiz';

create table if not exists public.ds_yonetim_kaydi (
  id bigint generated always as identity primary key,
  yonetici uuid,
  tablo text not null,
  islem text not null,
  eski jsonb,
  yeni jsonb,
  zaman timestamptz not null default now()
);

-- ------------------------------------------------------------ hediyeler
insert into public.ds_hediyeler (id, ad, aciklama, kategori, katman, gorsel, ekran, yazi_rengi, sira) values
('starter_profile_frame_01','Yol Arkadaşı Profil Çerçevesi','Profil resminin çevresinde tekerlek süslü mavi çerçeve.','profile_frame','starter','asset:starter_profile_frame_01','Profil kartı','#171717',1),
('starter_support_badge_01','Pedal Dostu Rozeti','Pedal ve jant desenli hatıra rozeti.','profile_badge','starter','asset:starter_support_badge_01','Profil kartı','#171717',2),
('starter_title_01','Yol Arkadaşı','Adının altında gösterilen unvan.','profile_title','starter','asset:starter_title_01','Profil kartı','#171717',3),
('starter_card_theme_01','Açık Rota Kart Teması','Açık renkli tepeler ve kıvrılan yol.','profile_card_theme','starter','asset:starter_card_theme_01','Profil kartı','#171717',4),
('starter_share_01','Sade Parkur Şablonu','Sürüş paylaşım görseli için sade şablon.','route_share_template','starter','asset:starter_share_01','Paylaşım görseli','#171717',5),
('starter_summary_01','Günlük Sürüş Özeti Teması','Sürüş özetine gündüz manzarası.','ride_summary_theme','starter','asset:starter_summary_01','Sürüş özeti','#171717',6),
('starter_album_01','Yol Anıları Albüm Kapağı','Albüm ekranları için fotoğraf kartlı kapak.','album_cover','starter','asset:starter_album_01','Albüm','#171717',7),
('starter_group_emblem_01','Birlikte Pedallıyoruz Amblemi','Grup kartında görünen küçük amblem.','group_emblem','starter','asset:starter_group_emblem_01','Grup kartı (kendi ekranında)','#171717',8),
('starter_route_stamp_01','Rota Hatıra Damgası','Paylaşım görseline eklenen dekoratif damga.','route_stamp','starter','asset:starter_route_stamp_01','Paylaşım görseli','#171717',9),
('starter_profile_mark_01','Yolculuk Hatırası İşareti','Adının yanında küçük işaret.','profile_signature','starter','asset:starter_profile_mark_01','Profil kartı','#171717',10),
('middle_profile_frame_01','Karbon Fiber Çerçeve','Karbon doku ve ince ışık çizgileri.','profile_frame','middle','asset:middle_profile_frame_01','Profil kartı','#171717',11),
('middle_badge_01','Pusula Yıldızı Rozeti','Pusula ve yıldız temalı rozet.','profile_badge','middle','asset:middle_badge_01','Profil kartı','#171717',12),
('middle_title_01','Rota Kaşifi','Adının altında gösterilen neon unvan.','profile_title','middle','asset:middle_title_01','Profil kartı','#FFFFFF',13),
('middle_card_theme_01','Karbon Kart Teması','Karbon fiber profil kartı.','profile_card_theme','middle','asset:middle_card_theme_01','Profil kartı','#FFFFFF',14),
('middle_route_theme_01','Neon Track Şablonu','Neon çizgili paylaşım görseli.','route_share_template','middle','asset:middle_route_theme_01','Paylaşım görseli','#FFFFFF',15),
('middle_summary_01','Neon Pulse Sürüş Özeti','Neon nabız temalı özet.','ride_summary_theme','middle','asset:middle_summary_01','Sürüş özeti','#FFFFFF',16),
('middle_album_01','Gece Yolculuğu Albüm Teması','Yıldızlı gece temalı albüm kapağı.','album_cover','middle','asset:middle_album_01','Albüm','#FFFFFF',17),
('middle_group_cover_01','Gece Ekibi Grup Kapağı','Grup kartına gece sürüşü kapağı.','group_cover','middle','asset:middle_group_cover_01','Grup kartı (kendi ekranında)','#FFFFFF',18),
('middle_name_plate_01','Metalik İsim Plakası','Adın metalik plakanın üzerinde yazar.','profile_plate','middle','asset:middle_name_plate_01','Profil kartı','#171717',19),
('middle_route_stamp_01','Neon Sürüş Hatıra Mührü','Paylaşım görseline neon mühür. Yarış derecesi değildir.','route_stamp','middle','asset:middle_route_stamp_01','Paylaşım görseli','#FFFFFF',20),
('large_obsidian_frame_01','Obsidyen Altın Çerçeve','Siyah obsidyen ve altın detaylar.','profile_frame','large','asset:large_obsidian_frame_01','Profil kartı','#171717',21),
('large_badge_01','Kuzey Yıldızı Efsanevi Rozeti','Işıklı yıldız rozeti.','profile_badge','large','asset:large_badge_01','Profil kartı','#171717',22),
('large_title_01','Ufuk Ötesi','Altın süslemeli unvan.','profile_title','large','asset:large_title_01','Profil kartı','#FFE9A6',23),
('large_card_01','Royal Black Profil Kartı','Siyah ve altın profil kartı.','profile_card_theme','large','asset:large_card_01','Profil kartı','#FFFFFF',24),
('large_share_01','Sinematik Rota Şablonu','Film karesi görünümlü paylaşım görseli.','route_share_template','large','asset:large_share_01','Paylaşım görseli','#FFFFFF',25),
('large_summary_01','Zirve Gecesi Sürüş Özeti','Gece zirvesi temalı özet.','ride_summary_theme','large','asset:large_summary_01','Sürüş özeti','#FFFFFF',26),
('large_banner_01','Kuzey Işıkları Banner''ı','Profil kartının üstünde geniş görsel.','profile_banner','large','asset:large_banner_01','Profil kartı','#FFFFFF',27),
('large_group_cover_01','Altın Takım Grup Kapağı','Grup kartına altın kupalı kapak.','group_cover','large','asset:large_group_cover_01','Grup kartı (kendi ekranında)','#FFFFFF',28),
('large_display_01','Efsanevi Koleksiyon Vitrini','Seçtiğin hediyeleri profilinde sergile.','collection_display','large','asset:large_display_01','Profil kartı','#FFFFFF',29),
('large_signature_01','Kişisel İmza Amblemi','Baş harflerinle özel amblem.','profile_signature','large','asset:large_signature_01','Profil kartı','#FFE9A6',30),
('free_newyear_badge_01','Yılbaşı Hatıra Rozeti','Yılbaşı anısı.','profile_badge','free','asset:free_newyear_badge_01','Profil kartı','#171717',31),
('free_ramazan_frame_01','Ramazan Bayramı Çerçevesi','Bayram anısı.','profile_frame','free','asset:free_ramazan_frame_01','Profil kartı','#171717',32),
('free_kurban_badge_01','Kurban Bayramı Rozeti','Bayram anısı.','profile_badge','free','asset:free_kurban_badge_01','Profil kartı','#171717',33),
('free_city_emblem_01','Şehir Kurtuluş Günü Amblemi','Kurtuluş günü anısı.','profile_badge','free','asset:free_city_emblem_01','Profil kartı','#171717',34),
('free_anniversary_theme_01','Kadansas Yıldönümü Teması','Kuruluş yıldönümü anısı.','profile_card_theme','free','asset:free_anniversary_theme_01','Profil kartı','#FFFFFF',35),
('free_day_card_01','Özel Gün Profil Kartı','Özel gün anısı.','profile_card_theme','free','asset:free_day_card_01','Profil kartı','#171717',36)
on conflict (id) do nothing;

-- Örnek etkinlikler KAPALI eklenir; tarihleri kontrol edip panelden aç.
-- Ramazan ve Kurban Bayramı tarihleri her yıl panelden girilir.
insert into public.ds_etkinlikler (ad, aciklama, baslangic, bitis, hedef, sehir)
select * from (values
  ('Yılbaşı 2027', 'Yeni yıla birlikte pedallıyoruz.', timestamptz '2026-12-31 00:00+03', timestamptz '2027-01-02 23:59+03', 'herkes', null),
  ('Mersin''in Kurtuluş Günü', '3 Ocak kutlu olsun.', '2027-01-03 00:00+03', '2027-01-03 23:59+03', 'herkes', null),
  ('İzmir''in Kurtuluş Günü', '9 Eylül kutlu olsun.', '2027-09-09 00:00+03', '2027-09-09 23:59+03', 'herkes', null),
  ('İstanbul''un Kurtuluş Günü', '6 Ekim kutlu olsun.', '2027-10-06 00:00+03', '2027-10-06 23:59+03', 'herkes', null)
) v
where not exists (select 1 from public.ds_etkinlikler);

insert into public.ds_etkinlik_hediyeleri (etkinlik_id, hediye_id)
select id, case when ad like 'Yılbaşı%' then 'free_newyear_badge_01' else 'free_city_emblem_01' end
from public.ds_etkinlikler e
where not exists (select 1 from public.ds_etkinlik_hediyeleri);

-- ------------------------------------------------------------ yardımcılar
create or replace function public.ds_yonetici() returns boolean
language sql security definer stable set search_path = public as $$
  select exists (select 1 from ds_yoneticiler where user_id = auth.uid());
$$;

-- 10 Kasım kodun içinde sabittir: panelden silinemez, kapatılamaz.
create or replace function public.ds_yas_gunu(p_an timestamptz) returns boolean
language sql security definer stable set search_path = public as $$
  with g as (select (p_an at time zone 'Europe/Istanbul')::date as d)
  select to_char(g.d, 'MM-DD') = '11-10' or exists (
    select 1 from ds_kapali_gunler k
    where case when k.her_yil then
      case when to_char(k.baslangic, 'MM-DD') <= to_char(k.bitis, 'MM-DD')
        then to_char(g.d, 'MM-DD') between to_char(k.baslangic, 'MM-DD') and to_char(k.bitis, 'MM-DD')
        else to_char(g.d, 'MM-DD') >= to_char(k.baslangic, 'MM-DD')
          or to_char(g.d, 'MM-DD') <= to_char(k.bitis, 'MM-DD')
      end
    else g.d between k.baslangic and k.bitis end)
  from g;
$$;

-- Destek (ödeme) açık mı? Sıra: yas → acil kapatma → etkinlik tarihi.
-- Açıksa etkinlik kimliği, değilse null.
create or replace function public.ds_destek_etkinligi(p_an timestamptz, p_sehir text) returns uuid
language sql security definer stable set search_path = public as $$
  select e.id from ds_etkinlikler e
  where not ds_yas_gunu(p_an)
    and not (select acil_kapatma from ds_ayarlar)
    and e.acik and e.destek_acik and p_an >= e.baslangic and p_an <= e.bitis
    and (e.hedef = 'herkes' or e.sehir = p_sehir)
  order by e.baslangic desc limit 1;
$$;

create or replace function public.ds_sahipsiz_sayisi(p_kisi uuid, p_katman text) returns int
language sql security definer stable set search_path = public as $$
  select count(*)::int from ds_hediyeler h
  where h.katman = p_katman and h.aktif and not exists (
    select 1 from ds_envanter v
    where v.user_id = p_kisi and v.hediye_id = h.id and not v.iptal);
$$;

-- ------------------------------------------------------------ uygulamanın okuduğu tek durum
create or replace function public.ds_durum(p_sehir text default null) returns json
language plpgsql security definer set search_path = public as $$
declare
  kisi uuid := auth.uid();
  an timestamptz := now();
  yas boolean := ds_yas_gunu(now());
  ayar ds_ayarlar;
  destek uuid;
  etk ds_etkinlikler;
begin
  if kisi is null then raise exception 'Giriş gerekli'; end if;
  select * into ayar from ds_ayarlar;
  destek := ds_destek_etkinligi(an, p_sehir);
  -- Ana ekran duyurusu: yas veya acil kapatmada hiç dönmez.
  if not yas and not ayar.acil_kapatma then
    select * into etk from ds_etkinlikler e
    where e.acik and an between e.baslangic and e.bitis
      and (e.hedef = 'herkes' or e.sehir = p_sehir)
    order by (e.id = destek) desc nulls last, e.baslangic desc limit 1;
  end if;

  return json_build_object(
    'yas', yas,
    'acil', ayar.acil_kapatma,
    'odeme_acik', ayar.odeme_acik,
    'destek_acik', destek is not null,
    'yonetici', ds_yonetici(),
    'etkinlik', case when etk.id is null then null else json_build_object(
      'id', etk.id, 'ad', etk.ad, 'aciklama', etk.aciklama, 'gorsel', etk.gorsel,
      'destek', destek is not null,
      'ucretsiz', exists (select 1 from ds_etkinlik_hediyeleri b
        join ds_hediyeler h on h.id = b.hediye_id and h.aktif
        where b.etkinlik_id = etk.id
          and an between coalesce(b.baslangic, etk.baslangic) and coalesce(b.bitis, etk.bitis))) end,
    'paketler', case when destek is null then '[]'::json else coalesce((
      select json_agg(json_build_object(
        'id', p.id, 'ad', p.ad, 'aciklama', p.aciklama, 'fiyat_kurus', p.fiyat_kurus,
        'fiyat_onayli', p.fiyat_onayli,
        'alinabilir', ds_sahipsiz_sayisi(kisi, p.id) >= 2,
        'hediyeler', (select coalesce(json_agg(to_jsonb(h) || jsonb_build_object('sahip', exists (
              select 1 from ds_envanter v where v.user_id = kisi and v.hediye_id = h.id and not v.iptal))
            order by h.sira), '[]'::json)
          from ds_hediyeler h where h.katman = p.id and h.aktif)) order by p.sira)
      from ds_paketler p where p.aktif), '[]'::json) end,
    'ucretsiz', case when yas then '[]'::json else coalesce((
      select json_agg(to_jsonb(h) || jsonb_build_object(
          'etkinlik_id', e.id, 'etkinlik_ad', e.ad,
          'alindi', exists (select 1 from ds_envanter v where v.user_id = kisi
              and v.hediye_id = h.id and v.etkinlik_id = e.id)) order by e.baslangic, h.sira)
      from ds_etkinlikler e
      join ds_etkinlik_hediyeleri b on b.etkinlik_id = e.id
      join ds_hediyeler h on h.id = b.hediye_id and h.aktif and h.katman = 'free'
      where e.acik and an between e.baslangic and e.bitis
        and an between coalesce(b.baslangic, e.baslangic) and coalesce(b.bitis, e.bitis)
        and (e.hedef = 'herkes' or e.sehir = p_sehir)), '[]'::json) end,
    -- Aynı hediye birden fazla etkinlikten alınmışsa tek satır.
    'envanter', coalesce((
      select json_agg(x.j order by x.sira) from (
        select distinct on (h.id) h.sira, to_jsonb(h) || jsonb_build_object(
          'etkin', v.etkin, 'vitrinde', v.vitrinde, 'kaynak', v.kaynak) as j
        from ds_envanter v join ds_hediyeler h on h.id = v.hediye_id
        where v.user_id = kisi and not v.iptal
        order by h.id, v.etkin desc) x), '[]'::json),
    -- Ödemesi doğrulanmış, hediyesi henüz seçilmemiş işlemler. Kapatmadan etkilenmez.
    'secim_bekleyen', coalesce((
      select json_agg(json_build_object('id', i.id, 'paket_id', i.paket_id, 'paket_ad', p.ad,
        'hediyeler', (select coalesce(json_agg(h order by h.sira), '[]'::json) from ds_hediyeler h
          where h.katman = i.paket_id and h.aktif and not exists (
            select 1 from ds_envanter v where v.user_id = kisi and v.hediye_id = h.id and not v.iptal))
        ) order by i.olusturma)
      from ds_islemler i join ds_paketler p on p.id = i.paket_id
      where i.user_id = kisi and i.durum = 'tamamlandi' and i.secim_zamani is null), '[]'::json),
    'islemler', coalesce((
      select json_agg(json_build_object('paket_ad', p.ad, 'tutar_kurus', i.tutar_kurus,
        'durum', i.durum, 'tarih', i.olusturma) order by i.olusturma desc)
      from ds_islemler i join ds_paketler p on p.id = i.paket_id
      where i.user_id = kisi), '[]'::json)
  );
end $$;

-- ------------------------------------------------------------ satın alma
create or replace function public.ds_siparis_olustur(p_paket text, p_sehir text default null) returns json
language plpgsql security definer set search_path = public as $$
declare kisi uuid := auth.uid(); p ds_paketler; yeni ds_islemler;
begin
  if kisi is null then raise exception 'Giriş gerekli'; end if;
  -- Anonim hesap uygulama silinince kaybolur; ücretli hediye kalıcı hesaba bağlanır.
  if coalesce(auth.jwt() ->> 'is_anonymous', 'true') <> 'false' then
    raise exception 'Hediyelerin kaybolmaması için önce Profil bölümünden hesabını e-posta ile koru.';
  end if;
  if ds_destek_etkinligi(now(), p_sehir) is null then raise exception 'Destek şu anda kapalı.'; end if;
  if not (select odeme_acik from ds_ayarlar) then raise exception 'Ödeme henüz açılmadı.'; end if;
  select * into p from ds_paketler where id = p_paket and aktif and fiyat_onayli;
  if not found then raise exception 'Bu paket şu anda alınamıyor.'; end if;
  if exists (select 1 from ds_islemler where user_id = kisi and durum = 'tamamlandi' and secim_zamani is null) then
    raise exception 'Önce bekleyen hediye seçimini tamamla.';
  end if;
  if ds_sahipsiz_sayisi(kisi, p.id) < 2 then raise exception 'Bu paketin hediyelerinin neredeyse tamamı sende.'; end if;
  if (select count(*) from ds_islemler where user_id = kisi and olusturma > now() - interval '1 day') >= 20 then
    raise exception 'Bugün çok fazla deneme yapıldı.';
  end if;
  insert into ds_islemler (user_id, paket_id, tutar_kurus) values (kisi, p.id, p.fiyat_kurus) returning * into yeni;
  return json_build_object('id', yeni.id, 'tutar_kurus', yeni.tutar_kurus);
end $$;

-- YALNIZCA sunucu (service_role) çağırır: ödeme sağlayıcısının doğrulanmış bildirimi.
create or replace function public.ds_odeme_bildir(p_islem uuid, p_saglayici text, p_saglayici_islem text,
  p_olay text, p_durum text, p_tutar_kurus int) returns text
language plpgsql security definer set search_path = public as $$
declare i ds_islemler; eklenen int;
begin
  if p_durum not in ('tamamlandi', 'basarisiz', 'iade') then raise exception 'Geçersiz durum'; end if;
  select * into i from ds_islemler where id = p_islem for update;
  if not found then raise exception 'İşlem bulunamadı'; end if;
  insert into ds_islem_olaylari (saglayici, olay_id, islem_id, durum)
  values (p_saglayici, p_olay, p_islem, p_durum) on conflict do nothing;
  get diagnostics eklenen = row_count;
  if eklenen = 0 then return 'tekrar'; end if;
  if i.saglayici_islem_id is not null and (i.saglayici, i.saglayici_islem_id) is distinct from (p_saglayici, p_saglayici_islem) then
    return 'uyusmuyor';
  end if;
  if p_durum = 'tamamlandi' then
    if p_tutar_kurus is distinct from i.tutar_kurus then raise exception 'Tutar uyuşmuyor'; end if;
    if i.durum not in ('bekliyor', 'basarisiz') then return 'yoksayildi'; end if;
  elsif p_durum = 'basarisiz' then
    if i.durum <> 'bekliyor' then return 'yoksayildi'; end if;
  else
    if i.durum = 'iade' then return 'yoksayildi'; end if;
    -- İade: bu işlemle alınan hediyeler kullanımdan kalkar, kayıt silinmez.
    update ds_envanter set iptal = true, etkin = false, vitrinde = false where islem_id = i.id;
  end if;
  update ds_islemler set durum = p_durum, saglayici = p_saglayici,
    saglayici_islem_id = p_saglayici_islem, guncelleme = now() where id = i.id;
  return 'islendi';
end $$;

create or replace function public.ds_hediye_sec(p_islem uuid, p_bir text, p_iki text) returns void
language plpgsql security definer set search_path = public as $$
declare kisi uuid := auth.uid(); i ds_islemler;
begin
  if kisi is null then raise exception 'Giriş gerekli'; end if;
  select * into i from ds_islemler where id = p_islem and user_id = kisi for update;
  if not found or i.durum <> 'tamamlandi' then raise exception 'Doğrulanmış ödeme bulunamadı.'; end if;
  if i.secim_zamani is not null then raise exception 'Bu işlem için seçim yapıldı.'; end if;
  if p_bir is null or p_iki is null or p_bir = p_iki then raise exception 'İki farklı hediye seç.'; end if;
  if (select count(*) from ds_hediyeler where id in (p_bir, p_iki) and katman = i.paket_id and aktif) <> 2 then
    raise exception 'Hediyeler bu pakete ait değil.';
  end if;
  if exists (select 1 from ds_envanter where user_id = kisi and hediye_id in (p_bir, p_iki) and not iptal) then
    raise exception 'Bu hediye zaten sende.';
  end if;
  insert into ds_envanter (user_id, hediye_id, kaynak, islem_id)
  values (kisi, p_bir, 'destek', i.id), (kisi, p_iki, 'destek', i.id);
  update ds_islemler set secim_zamani = now(), guncelleme = now() where id = i.id;
end $$;

create or replace function public.ds_ucretsiz_al(p_etkinlik uuid, p_hediye text, p_sehir text default null) returns void
language plpgsql security definer set search_path = public as $$
declare kisi uuid := auth.uid();
begin
  if kisi is null then raise exception 'Giriş gerekli'; end if;
  if ds_yas_gunu(now()) or not exists (
    select 1 from ds_etkinlikler e
    join ds_etkinlik_hediyeleri b on b.etkinlik_id = e.id
    join ds_hediyeler h on h.id = b.hediye_id and h.aktif and h.katman = 'free'
    where e.id = p_etkinlik and h.id = p_hediye and e.acik
      and now() between e.baslangic and e.bitis
      and now() between coalesce(b.baslangic, e.baslangic) and coalesce(b.bitis, e.bitis)
      and (e.hedef = 'herkes' or e.sehir = p_sehir)) then
    raise exception 'Bu hediye şu anda alınamıyor.';
  end if;
  insert into ds_envanter (user_id, hediye_id, kaynak, etkinlik_id)
  values (kisi, p_hediye, 'ucretsiz', p_etkinlik) on conflict do nothing;
end $$;

-- ------------------------------------------------------------ kullanma
-- Rozette en çok 3, diğer her kategoride 1 hediye etkin olur.
create or replace function public.ds_etkinlestir(p_hediye text, p_acik boolean) returns void
language plpgsql security definer set search_path = public as $$
declare kisi uuid := auth.uid(); k text;
begin
  select h.kategori into k from ds_envanter v join ds_hediyeler h on h.id = v.hediye_id
  where v.user_id = kisi and v.hediye_id = p_hediye and not v.iptal limit 1;
  if k is null then raise exception 'Bu hediye sende değil.'; end if;
  if p_acik and k = 'profile_badge' then
    if (select count(distinct hediye_id) from ds_envanter v join ds_hediyeler h on h.id = v.hediye_id
        where v.user_id = kisi and v.etkin and h.kategori = k and v.hediye_id <> p_hediye) >= 3 then
      raise exception 'Aynı anda en çok 3 rozet gösterebilirsin.';
    end if;
  elsif p_acik then
    update ds_envanter v set etkin = false from ds_hediyeler h
    where h.id = v.hediye_id and v.user_id = kisi and h.kategori = k;
  end if;
  update ds_envanter set etkin = p_acik where user_id = kisi and hediye_id = p_hediye and not iptal;
end $$;

create or replace function public.ds_vitrine_koy(p_hediye text, p_goster boolean) returns void
language plpgsql security definer set search_path = public as $$
declare kisi uuid := auth.uid();
begin
  if not exists (select 1 from ds_envanter where user_id = kisi and hediye_id = p_hediye and not iptal) then
    raise exception 'Bu hediye sende değil.';
  end if;
  if p_goster and (select count(distinct hediye_id) from ds_envanter
      where user_id = kisi and vitrinde and hediye_id <> p_hediye) >= 6 then
    raise exception 'Vitrine en çok 6 hediye koyabilirsin.';
  end if;
  update ds_envanter set vitrinde = p_goster where user_id = kisi and hediye_id = p_hediye and not iptal;
end $$;

-- Başkalarının profil süsleri (yalnızca görünen öğeler; engellenenler hariç).
create or replace function public.ds_vitrin(p_kisiler uuid[])
returns table (user_id uuid, hediye jsonb)
language sql security definer stable set search_path = public as $$
  select distinct on (v.user_id, h.id) v.user_id,
    to_jsonb(h) || jsonb_build_object('etkin', v.etkin, 'vitrinde', v.vitrinde)
  from ds_envanter v join ds_hediyeler h on h.id = v.hediye_id
  where auth.uid() is not null and v.user_id = any (p_kisiler[1:60])
    and not v.iptal and (v.etkin or v.vitrinde)
    and not exists (select 1 from blocks b where b.engelleyen = auth.uid() and b.engellenen = v.user_id)
  order by v.user_id, h.id, v.etkin desc;
$$;

-- ------------------------------------------------------------ yönetim kaydı ve kurallar
create or replace function public.ds_kayit_tut() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into ds_yonetim_kaydi (yonetici, tablo, islem, eski, yeni)
  values (auth.uid(), tg_table_name, tg_op,
    case when tg_op <> 'INSERT' then to_jsonb(old) end,
    case when tg_op <> 'DELETE' then to_jsonb(new) end);
  return null;
end $$;

create or replace function public.ds_ucretsiz_denetle() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from ds_hediyeler where id = new.hediye_id and katman = 'free') then
    raise exception 'Etkinliğe yalnızca ücretsiz hediye bağlanabilir.';
  end if;
  return new;
end $$;
drop trigger if exists ds_ucretsiz_t on public.ds_etkinlik_hediyeleri;
create trigger ds_ucretsiz_t before insert or update on public.ds_etkinlik_hediyeleri
  for each row execute function public.ds_ucretsiz_denetle();

do $$
declare t text;
begin
  foreach t in array array['ds_yoneticiler', 'ds_ayarlar', 'ds_paketler', 'ds_hediyeler', 'ds_etkinlikler',
    'ds_etkinlik_hediyeleri', 'ds_kapali_gunler', 'ds_islemler', 'ds_islem_olaylari',
    'ds_envanter', 'ds_yonetim_kaydi'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all on public.%I from public, anon, authenticated', t);
    execute format('grant all on public.%I to service_role', t);
  end loop;
  -- Panelden yönetilen tablolar: yalnızca yönetici.
  foreach t in array array['ds_paketler', 'ds_hediyeler', 'ds_etkinlikler',
    'ds_etkinlik_hediyeleri', 'ds_kapali_gunler', 'ds_ayarlar'] loop
    execute format('drop policy if exists yonetim on public.%I', t);
    execute format('create policy yonetim on public.%I for all to authenticated using (public.ds_yonetici()) with check (public.ds_yonetici())', t);
    execute format('drop trigger if exists ds_kayit_t on public.%I', t);
    execute format('create trigger ds_kayit_t after insert or update or delete on public.%I for each row execute function public.ds_kayit_tut()', t);
  end loop;
end $$;
grant select, update on public.ds_ayarlar to authenticated;
grant select, update on public.ds_paketler to authenticated;
grant select, insert, update on public.ds_hediyeler, public.ds_etkinlikler to authenticated;
grant select, insert, update, delete on public.ds_etkinlik_hediyeleri, public.ds_kapali_gunler to authenticated;
grant select on public.ds_yonetim_kaydi, public.ds_islemler to authenticated;
drop policy if exists yonetim_oku on public.ds_yonetim_kaydi;
create policy yonetim_oku on public.ds_yonetim_kaydi for select to authenticated using (public.ds_yonetici());
drop policy if exists yonetim_oku on public.ds_islemler;
create policy yonetim_oku on public.ds_islemler for select to authenticated using (public.ds_yonetici());

revoke execute on function
  public.ds_yonetici(), public.ds_yas_gunu(timestamptz), public.ds_destek_etkinligi(timestamptz, text),
  public.ds_sahipsiz_sayisi(uuid, text), public.ds_durum(text), public.ds_siparis_olustur(text, text),
  public.ds_odeme_bildir(uuid, text, text, text, text, int), public.ds_hediye_sec(uuid, text, text),
  public.ds_ucretsiz_al(uuid, text, text), public.ds_etkinlestir(text, boolean),
  public.ds_vitrine_koy(text, boolean), public.ds_vitrin(uuid[]), public.ds_kayit_tut(),
  public.ds_ucretsiz_denetle()
  from public, anon, authenticated;
grant execute on function
  public.ds_yonetici(), public.ds_durum(text), public.ds_siparis_olustur(text, text),
  public.ds_hediye_sec(uuid, text, text), public.ds_ucretsiz_al(uuid, text, text),
  public.ds_etkinlestir(text, boolean), public.ds_vitrine_koy(text, boolean), public.ds_vitrin(uuid[])
  to authenticated;
grant execute on function public.ds_odeme_bildir(uuid, text, text, text, text, int) to service_role;

-- ------------------------------------------------------------ panelden yüklenen görseller
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('destek-gorsel', 'destek-gorsel', true, 2097152, array['image/png', 'image/jpeg'])
on conflict (id) do nothing;
drop policy if exists destek_gorsel_yukle on storage.objects;
create policy destek_gorsel_yukle on storage.objects for insert to authenticated
  with check (bucket_id = 'destek-gorsel' and public.ds_yonetici());
