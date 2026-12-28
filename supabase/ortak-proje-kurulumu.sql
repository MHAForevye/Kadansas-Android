-- KADANSAS ORTAK SUPABASE PROJESİ
-- Yalnızca yeni/boş bir Supabase projesinde SQL Editor ile bir defa çalıştır.
-- Android üyeliği public.group_members, web üyeliği public.bike_group_members kullanır.



-- ===== ANDROID TEMEL ŞEMA =====
-- Bisiklet uygulaması veritabanı.
-- Supabase > SQL Editor içine tamamını yapıştırıp bir kez çalıştır.
-- Ayrıca: Authentication > Sign In / Providers > "Anonymous sign-ins" açık olmalı.

-- ------------------------------------------------------------ tablolar
create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  ad text not null default 'Sürücü' check (char_length(ad) between 1 and 30),
  onayli boolean not null default false,
  dogru_sayisi int not null default 0,
  yanlis_sayisi int not null default 0
);

create table public.routes (
  id text primary key check (char_length(id) <= 40),
  sahip uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  ad text not null check (char_length(ad) between 1 and 200),
  cizgi jsonb not null check (pg_column_size(cizgi) < 400000),
  mesafe int not null default 0,
  gorunurluk text not null check (gorunurluk in ('grup', 'herkes')),
  gizli boolean not null default false,
  olusturma timestamptz not null default now()
);

create table public.posts (
  id text primary key check (char_length(id) <= 40),
  sahip uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  yer_turu text not null check (yer_turu in ('istasyon', 'rota', 'nokta')),
  yer_id text not null check (char_length(yer_id) <= 60),
  yer_ad text not null check (char_length(yer_ad) <= 200),
  lat double precision,
  lon double precision,
  foto text,
  metin text not null default '' check (char_length(metin) <= 280),
  gorunurluk text not null check (gorunurluk in ('grup', 'herkes')),
  gizli boolean not null default false,
  olusturma timestamptz not null default now()
);
create index on public.posts (yer_id);

create table public.groups (
  id uuid primary key default gen_random_uuid(),
  kod text not null,
  sahip uuid not null references public.profiles (id) on delete cascade,
  bitis_zamani timestamptz not null default now() + interval '12 hours'
);

-- Üye başına tek satır: yalnızca son konum, geçmiş tutulmaz.
create table public.group_members (
  group_id uuid not null references public.groups (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  lat double precision,
  lon double precision,
  konum_zamani timestamptz,
  primary key (group_id, user_id)
);

create table public.join_attempts (
  user_id uuid not null references public.profiles (id) on delete cascade,
  zaman timestamptz not null default now()
);

create table public.crossings (
  id uuid primary key default gen_random_uuid(),
  lat double precision not null,
  lon double precision not null,
  bildiren uuid references public.profiles (id) on delete set null,
  durum text not null default 'aday'
    check (durum in ('aday', 'dogrulanmis', 'onayli', 'askida')),
  olusturma timestamptz not null default now(),
  son_teyit timestamptz not null default now()
);

create table public.crossing_votes (
  crossing_id uuid not null references public.crossings (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  cihaz text not null,
  evet_mi boolean not null,
  sahte boolean not null default false,
  zaman timestamptz not null default now(),
  primary key (crossing_id, user_id)
);

create table public.reports (
  hedef_tur text not null check (hedef_tur in ('post', 'route')),
  hedef_id text not null,
  sikayet_eden uuid not null references public.profiles (id) on delete cascade,
  neden text not null check (char_length(neden) <= 100),
  zaman timestamptz not null default now(),
  primary key (hedef_tur, hedef_id, sikayet_eden)
);

create table public.blocks (
  engelleyen uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  engellenen uuid not null references public.profiles (id) on delete cascade,
  primary key (engelleyen, engellenen)
);

-- ------------------------------------------------------------ güvenlik
alter table public.profiles enable row level security;
alter table public.routes enable row level security;
alter table public.posts enable row level security;
alter table public.groups enable row level security;
alter table public.group_members enable row level security;
alter table public.join_attempts enable row level security;
alter table public.crossings enable row level security;
alter table public.crossing_votes enable row level security;
alter table public.reports enable row level security;
alter table public.blocks enable row level security;

-- Supabase yeni tablolara herkese yetki verir; önce hepsini geri al.
revoke all on public.profiles, public.routes, public.posts, public.groups,
  public.group_members, public.join_attempts, public.crossings,
  public.crossing_votes, public.reports, public.blocks
  from anon, authenticated;

-- onayli ve sayaçları istemci değiştiremez.
grant select (id, ad, onayli) on public.profiles to authenticated;
grant select, delete on public.routes to authenticated;
grant insert (id, sahip, ad, cizgi, mesafe, gorunurluk) on public.routes to authenticated;
grant select, delete on public.posts to authenticated;
grant insert (id, sahip, yer_turu, yer_id, yer_ad, lat, lon, foto, metin, gorunurluk)
  on public.posts to authenticated;
grant select, insert, delete on public.blocks to authenticated;
-- groups, group_members, crossings, votes, reports: yalnızca fonksiyonlarla.

create function public.ayni_grup(diger uuid) returns boolean
language sql security definer stable set search_path = public as $$
  select exists (
    select 1 from group_members a
    join group_members b using (group_id)
    where a.user_id = auth.uid() and b.user_id = diger
  );
$$;

create function public.engelli(diger uuid) returns boolean
language sql security definer stable set search_path = public as $$
  select exists (select 1 from blocks where engelleyen = auth.uid() and engellenen = diger);
$$;

create policy profil_oku on public.profiles for select to authenticated using (true);

create policy rota_oku on public.routes for select to authenticated using (
  sahip = auth.uid() or (
    not gizli and not public.engelli(sahip)
    and (gorunurluk = 'herkes' or public.ayni_grup(sahip))));
create policy rota_ekle on public.routes for insert to authenticated
  with check (sahip = auth.uid());
create policy rota_sil on public.routes for delete to authenticated
  using (sahip = auth.uid());

create policy post_oku on public.posts for select to authenticated using (
  sahip = auth.uid() or (
    not gizli and not public.engelli(sahip)
    and (gorunurluk = 'herkes' or public.ayni_grup(sahip))));
create policy post_ekle on public.posts for insert to authenticated
  with check (sahip = auth.uid()
    and (foto is null or split_part(foto, '/', 1) = auth.uid()::text));
create policy post_sil on public.posts for delete to authenticated
  using (sahip = auth.uid());

create policy engel_oku on public.blocks for select to authenticated using (engelleyen = auth.uid());
create policy engel_ekle on public.blocks for insert to authenticated with check (engelleyen = auth.uid());
create policy engel_sil on public.blocks for delete to authenticated using (engelleyen = auth.uid());

-- ------------------------------------------------------------ profil
create function public.profil_hazirla(p_ad text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'Giriş gerekli'; end if;
  insert into profiles (id, ad) values (auth.uid(), left(coalesce(nullif(trim(p_ad), ''), 'Sürücü'), 30))
  on conflict (id) do update set ad = excluded.ad;
end $$;

create function public.istatistigim() returns json
language sql security definer stable set search_path = public as $$
  select coalesce(
    (select json_build_object('onayli', onayli, 'dogru', dogru_sayisi) from profiles where id = auth.uid()),
    json_build_object('onayli', false, 'dogru', 0));
$$;

-- ------------------------------------------------------------ grup
create function public.grup_kur() returns json
language plpgsql security definer set search_path = public as $$
declare g groups; yeni_kod text;
begin
  if auth.uid() is null then raise exception 'Giriş gerekli'; end if;
  delete from groups where bitis_zamani < now() - interval '1 day';
  loop
    yeni_kod := lpad((floor(random() * 1000000))::int::text, 6, '0');
    exit when not exists (select 1 from groups where kod = yeni_kod and bitis_zamani > now());
  end loop;
  insert into groups (kod, sahip) values (yeni_kod, auth.uid()) returning * into g;
  insert into group_members (group_id, user_id) values (g.id, auth.uid());
  return json_build_object('id', g.id, 'kod', g.kod);
end $$;

-- Yanlış kodda hata değil null döner; böylece deneme sayacı kaydedilir.
create function public.gruba_katil(p_kod text) returns json
language plpgsql security definer set search_path = public as $$
declare g groups;
begin
  if auth.uid() is null then raise exception 'Giriş gerekli'; end if;
  delete from join_attempts where zaman < now() - interval '1 hour';
  if (select count(*) from join_attempts where user_id = auth.uid()) >= 10 then
    raise exception 'Çok fazla yanlış deneme; bir saat sonra dene';
  end if;
  select * into g from groups where kod = p_kod and bitis_zamani > now();
  if not found then
    insert into join_attempts (user_id) values (auth.uid());
    return null;
  end if;
  if (select count(*) from group_members where group_id = g.id) >= 20 then
    raise exception 'Grup dolu';
  end if;
  insert into group_members (group_id, user_id) values (g.id, auth.uid())
  on conflict do nothing;
  return json_build_object('id', g.id, 'kod', g.kod);
end $$;

create function public.gruptan_ayril(p_id uuid) returns void
language sql security definer set search_path = public as $$
  delete from group_members where group_id = p_id and user_id = auth.uid();
$$;

create function public.konum_gonder(p_id uuid, p_lat double precision, p_lon double precision) returns void
language plpgsql security definer set search_path = public as $$
begin
  update group_members m set lat = p_lat, lon = p_lon, konum_zamani = now()
  from groups g
  where m.group_id = p_id and m.user_id = auth.uid()
    and g.id = m.group_id and g.bitis_zamani > now();
  if not found then raise exception 'Grup sona ermiş'; end if;
  -- Unutulmuş eski konumları sil.
  update group_members set lat = null, lon = null, konum_zamani = null
  where konum_zamani < now() - interval '1 hour';
end $$;

create function public.konum_sil(p_id uuid) returns void
language sql security definer set search_path = public as $$
  update group_members set lat = null, lon = null, konum_zamani = null
  where group_id = p_id and user_id = auth.uid();
$$;

create function public.grup_uyeleri(p_id uuid)
returns table (user_id uuid, ad text, lat double precision, lon double precision, yas int)
language sql security definer stable set search_path = public as $$
  select m.user_id, p.ad,
    case when m.konum_zamani > now() - interval '1 hour' then m.lat end,
    case when m.konum_zamani > now() - interval '1 hour' then m.lon end,
    coalesce(extract(epoch from now() - m.konum_zamani)::int, 0)
  from group_members m
  join profiles p on p.id = m.user_id
  join groups g on g.id = m.group_id
  where m.group_id = p_id and g.bitis_zamani > now()
    and exists (select 1 from group_members ben where ben.group_id = p_id and ben.user_id = auth.uid());
$$;

-- ------------------------------------------------------------ geçitler
create function public.uzaklik_m(a_lat double precision, a_lon double precision,
  b_lat double precision, b_lon double precision) returns double precision
language sql immutable as $$
  select 2 * 6371000 * asin(least(1, sqrt(
    power(sin(radians(b_lat - a_lat) / 2), 2) +
    cos(radians(a_lat)) * cos(radians(b_lat)) * power(sin(radians(b_lon - a_lon) / 2), 2))));
$$;

-- Onaylı sürücü: 5 doğrulanmış bildirim. Son 10 bildirimin 2'si çürürse tik kalkar.
create function public.guven_guncelle(p_kisi uuid) returns void
language plpgsql security definer set search_path = public as $$
declare d int; y int; son_yanlis int; yeni boolean;
begin
  if p_kisi is null then return; end if;
  -- Doğrulanmış sayılması için başkalarından en az 2 "var" oyu gerekir ve
  -- en az biri onaylı olmayan birinden gelmeli (onaylılar birbirini besleyemez).
  select count(*) into d from crossings c
  where c.bildiren = p_kisi and c.durum <> 'askida'
    and (select count(distinct v.cihaz) from crossing_votes v
         where v.crossing_id = c.id and v.evet_mi and not v.sahte
           and v.user_id <> p_kisi
           and v.cihaz not in (select cihaz from crossing_votes b
                               where b.crossing_id = c.id and b.user_id = p_kisi)) >= 2
    and exists (select 1 from crossing_votes v join profiles p on p.id = v.user_id
                where v.crossing_id = c.id and v.evet_mi and not v.sahte
                  and v.user_id <> p_kisi and not p.onayli);
  select count(*) into y from crossings where bildiren = p_kisi and durum = 'askida';
  select count(*) into son_yanlis from (
    select durum from crossings where bildiren = p_kisi order by olusturma desc limit 10) s
  where s.durum = 'askida';
  yeni := d >= 5 and son_yanlis < 2;
  update profiles set onayli = yeni, dogru_sayisi = d, yanlis_sayisi = y where id = p_kisi;
  if not yeni then
    update crossings set durum = 'aday' where bildiren = p_kisi and durum = 'onayli';
  end if;
end $$;

create function public.gecit_hesapla(p_id uuid) returns void
language plpgsql security definer set search_path = public as $$
declare e int; h int; c crossings; bildiren_onayli boolean; bildiren_sahte boolean; yeni text;
begin
  select * into c from crossings where id = p_id;
  -- Aynı cihazdan açılan hesaplar tek oy; sahte GPS oyları sayılmaz.
  select count(distinct cihaz) filter (where evet_mi and not sahte),
         count(distinct cihaz) filter (where not evet_mi and not sahte)
    into e, h from crossing_votes where crossing_id = p_id;
  select onayli into bildiren_onayli from profiles where id = c.bildiren;
  select sahte into bildiren_sahte from crossing_votes where crossing_id = p_id and user_id = c.bildiren;
  if h >= 2 then yeni := 'askida';
  elsif e >= 3 then yeni := 'dogrulanmis';
  elsif coalesce(bildiren_onayli, false) and not coalesce(bildiren_sahte, true) then yeni := 'onayli';
  else yeni := 'aday';
  end if;
  update crossings set durum = yeni where id = p_id;
  perform guven_guncelle(c.bildiren);
end $$;

create function public.gecit_oyla(p_id uuid, p_evet boolean, p_lat double precision,
  p_lon double precision, p_cihaz text, p_sahte boolean) returns void
language plpgsql security definer set search_path = public as $$
declare c crossings;
begin
  if auth.uid() is null then raise exception 'Giriş gerekli'; end if;
  select * into c from crossings where id = p_id;
  if not found then raise exception 'Geçit bulunamadı'; end if;
  if uzaklik_m(p_lat, p_lon, c.lat, c.lon) > 45 then
    raise exception 'Geçide yeterince yakın değilsin';
  end if;
  -- Kişi başına tek oy; fikrini değiştirirse güncellenir. Oy veren konumu saklanmaz.
  insert into crossing_votes (crossing_id, user_id, cihaz, evet_mi, sahte)
  values (p_id, auth.uid(), p_cihaz, p_evet, p_sahte)
  on conflict (crossing_id, user_id) do update
    set evet_mi = excluded.evet_mi, sahte = excluded.sahte, cihaz = excluded.cihaz, zaman = now();
  if p_evet and not p_sahte then update crossings set son_teyit = now() where id = p_id; end if;
  perform gecit_hesapla(p_id);
end $$;

create function public.gecit_bildir(p_lat double precision, p_lon double precision,
  p_cihaz text, p_sahte boolean) returns void
language plpgsql security definer set search_path = public as $$
declare yakin uuid; yeni uuid;
begin
  if auth.uid() is null then raise exception 'Giriş gerekli'; end if;
  if (select count(*) from crossings where bildiren = auth.uid()
      and olusturma > now() - interval '1 day') >= 30 then
    raise exception 'Bugün çok fazla bildirim yaptın';
  end if;
  select id into yakin from crossings
  where abs(lat - p_lat) < 0.001 and abs(lon - p_lon) < 0.001
    and uzaklik_m(lat, lon, p_lat, p_lon) <= 15
  order by uzaklik_m(lat, lon, p_lat, p_lon) limit 1;
  if yakin is not null then
    perform gecit_oyla(yakin, true, p_lat, p_lon, p_cihaz, p_sahte);
    return;
  end if;
  insert into crossings (lat, lon, bildiren) values (p_lat, p_lon, auth.uid()) returning id into yeni;
  insert into crossing_votes (crossing_id, user_id, cihaz, evet_mi, sahte)
  values (yeni, auth.uid(), p_cihaz, true, p_sahte);
  perform gecit_hesapla(yeni);
end $$;

-- Bildirenin kim olduğu döndürülmez.
create function public.gecitler(p_g double precision, p_b double precision,
  p_k double precision, p_d double precision)
returns table (id uuid, lat double precision, lon double precision, durum text, son_teyit timestamptz)
language sql security definer stable set search_path = public as $$
  select id, lat, lon, durum, son_teyit from crossings
  where lat between p_g and p_k and lon between p_b and p_d
  limit 300;
$$;

-- ------------------------------------------------------------ şikayet ve silme
create function public.sikayet_et(p_tur text, p_id text, p_neden text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'Giriş gerekli'; end if;
  insert into reports (hedef_tur, hedef_id, sikayet_eden, neden)
  values (p_tur, p_id, auth.uid(), left(p_neden, 100))
  on conflict do nothing;
  -- 3 ayrı şikayette inceleme yapılana kadar gizlenir.
  if (select count(*) from reports where hedef_tur = p_tur and hedef_id = p_id) >= 3 then
    if p_tur = 'post' then update posts set gizli = true where id = p_id;
    else update routes set gizli = true where id = p_id;
    end if;
  end if;
end $$;

create function public.hesabimi_sil() returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'Giriş gerekli'; end if;
  delete from auth.users where id = auth.uid();
end $$;

-- Fonksiyonlar yalnızca giriş yapmış kullanıcıya; iç yardımcılar kimseye.
revoke execute on all functions in schema public from public, anon, authenticated;
grant execute on function
  public.ayni_grup(uuid), public.engelli(uuid), public.profil_hazirla(text),
  public.istatistigim(), public.grup_kur(), public.gruba_katil(text),
  public.gruptan_ayril(uuid),
  public.konum_gonder(uuid, double precision, double precision),
  public.konum_sil(uuid), public.grup_uyeleri(uuid),
  public.gecit_oyla(uuid, boolean, double precision, double precision, text, boolean),
  public.gecit_bildir(double precision, double precision, text, boolean),
  public.gecitler(double precision, double precision, double precision, double precision),
  public.sikayet_et(text, text, text), public.hesabimi_sil()
  to authenticated;

-- ------------------------------------------------------------ fotoğraflar
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('photos', 'photos', false, 1048576, array['image/jpeg']);

create policy foto_yukle on storage.objects for insert to authenticated
  with check (bucket_id = 'photos' and (storage.foldername(name))[1] = auth.uid()::text);
-- Fotoğrafı, ona bağlı paylaşımı görebilen görür (posts kuralları uygulanır).
create policy foto_oku on storage.objects for select to authenticated using (
  bucket_id = 'photos' and (
    (storage.foldername(name))[1] = auth.uid()::text
    or exists (select 1 from public.posts p where p.foto = storage.objects.name)));
create policy foto_sil on storage.objects for delete to authenticated
  using (bucket_id = 'photos' and (storage.foldername(name))[1] = auth.uid()::text);


-- ===== WEB TEMEL ŞEMA =====
-- BISIKLET / SUPABASE ILK KURULUM
-- Bu dosyayi Supabase Dashboard > SQL Editor > New query alanina yapistirip Run ile calistir.
-- Tarayiciya yalnizca sb_publishable_ anahtari konur. sb_secret_ / service_role ASLA kullanilmaz.

create extension if not exists pgcrypto;

-- 1) Kullanici profilleri (grup suruslerinde gorunen takma ad icin temel)
create table if not exists public.user_profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null default 'Bisikletli',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint user_profiles_display_name_len check (char_length(display_name) between 1 and 40)
);

alter table public.user_profiles enable row level security;
grant select, insert, update on public.user_profiles to authenticated;
drop policy if exists "profile_read_authenticated" on public.user_profiles;
create policy "profile_read_authenticated" on public.user_profiles
  for select to authenticated using (true);
drop policy if exists "profile_insert_self" on public.user_profiles;
create policy "profile_insert_self" on public.user_profiles
  for insert to authenticated with check (id = auth.uid());
drop policy if exists "profile_update_self" on public.user_profiles;
create policy "profile_update_self" on public.user_profiles
  for update to authenticated using (id = auth.uid()) with check (id = auth.uid());

create or replace function public.create_bisiklet_profile()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.user_profiles (id, display_name)
  values (
    new.id,
    coalesce(nullif(left(new.raw_user_meta_data->>'display_name', 40), ''), nullif(left(split_part(coalesce(new.email, ''), '@', 1), 40), ''), 'Bisikletli')
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_bisiklet_auth_user_created on auth.users;
create trigger on_bisiklet_auth_user_created
after insert on auth.users
for each row execute procedure public.create_bisiklet_profile();

-- 2) Her kullanicinin tek ozel yedek kaydi.
-- Ev bolgesi koordinati bu JSON'a istemci tarafinda dahil edilmez.
create table if not exists public.user_backups (
  user_id uuid primary key references auth.users(id) on delete cascade,
  data jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now()
);

alter table public.user_backups enable row level security;
grant select, insert, update, delete on public.user_backups to authenticated;
drop policy if exists "backup_owner_all" on public.user_backups;
create policy "backup_owner_all" on public.user_backups
  for all to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

-- 3) Album metadatasi; fotograf dosyalari asagidaki private Storage bucket'indedir.
create table if not exists public.user_photos (
  user_id uuid not null references auth.users(id) on delete cascade,
  id text not null,
  object_path text,
  place text not null default '',
  note text not null default '',
  created_at_ms bigint not null default 0,
  primary key (user_id, id),
  constraint user_photos_object_path_owner check (object_path is null or object_path like (user_id::text || '/%'))
);

alter table public.user_photos enable row level security;
grant select, insert, update, delete on public.user_photos to authenticated;
drop policy if exists "photos_owner_all" on public.user_photos;
create policy "photos_owner_all" on public.user_photos
  for all to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('bisiklet-photos', 'bisiklet-photos', false, 10485760, array['image/jpeg'])
on conflict (id) do update set
  name = excluded.name,
  public = false,
  file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "bisiklet_photo_read_own" on storage.objects;
create policy "bisiklet_photo_read_own" on storage.objects
  for select to authenticated
  using (
    bucket_id = 'bisiklet-photos'
    and (storage.foldername(name))[1] = (select auth.uid()::text)
  );

drop policy if exists "bisiklet_photo_insert_own" on storage.objects;
create policy "bisiklet_photo_insert_own" on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'bisiklet-photos'
    and (storage.foldername(name))[1] = (select auth.uid()::text)
  );

drop policy if exists "bisiklet_photo_update_own" on storage.objects;
create policy "bisiklet_photo_update_own" on storage.objects
  for update to authenticated
  using (
    bucket_id = 'bisiklet-photos'
    and (storage.foldername(name))[1] = (select auth.uid()::text)
  )
  with check (
    bucket_id = 'bisiklet-photos'
    and (storage.foldername(name))[1] = (select auth.uid()::text)
  );

drop policy if exists "bisiklet_photo_delete_own" on storage.objects;
create policy "bisiklet_photo_delete_own" on storage.objects
  for delete to authenticated
  using (
    bucket_id = 'bisiklet-photos'
    and (storage.foldername(name))[1] = (select auth.uid()::text)
  );

-- 4) Grup surusu veri modeli. Bu ilk yama tablo ve RLS temelini kurar;
-- uygulamadaki grup davet/katilma ekrani ayri arayuz yamasinda baglanacaktir.
create table if not exists public.bike_groups (
  id uuid primary key default gen_random_uuid(),
  created_by uuid not null references auth.users(id) on delete cascade,
  name text not null,
  created_at timestamptz not null default now(),
  constraint bike_groups_name_len check (char_length(name) between 2 and 60)
);

create table if not exists public.bike_group_members (
  group_id uuid not null references public.bike_groups(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  role text not null default 'member' check (role in ('owner', 'member')),
  joined_at timestamptz not null default now(),
  primary key (group_id, user_id)
);

create or replace function public.is_bisiklet_group_member(group_to_check uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.bike_group_members gm
    where gm.group_id = group_to_check and gm.user_id = auth.uid()
  );
$$;

revoke all on function public.is_bisiklet_group_member(uuid) from public;
grant execute on function public.is_bisiklet_group_member(uuid) to authenticated;

create or replace function public.add_bisiklet_group_owner()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.bike_group_members (group_id, user_id, role)
  values (new.id, new.created_by, 'owner')
  on conflict (group_id, user_id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_bisiklet_group_created on public.bike_groups;
create trigger on_bisiklet_group_created
after insert on public.bike_groups
for each row execute procedure public.add_bisiklet_group_owner();

create table if not exists public.group_locations (
  group_id uuid not null references public.bike_groups(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  latitude double precision not null,
  longitude double precision not null,
  accuracy_m double precision,
  updated_at timestamptz not null default now(),
  primary key (group_id, user_id),
  constraint group_locations_lat_range check (latitude between -90 and 90),
  constraint group_locations_lon_range check (longitude between -180 and 180)
);

alter table public.bike_groups enable row level security;
alter table public.bike_group_members enable row level security;
alter table public.group_locations enable row level security;

grant select, insert, update, delete on public.bike_groups to authenticated;
grant select, insert, delete on public.bike_group_members to authenticated;
grant select, insert, update, delete on public.group_locations to authenticated;

drop policy if exists "bike_groups_read_members" on public.bike_groups;
create policy "bike_groups_read_members" on public.bike_groups
  for select to authenticated using (public.is_bisiklet_group_member(id));
drop policy if exists "bike_groups_create_self" on public.bike_groups;
create policy "bike_groups_create_self" on public.bike_groups
  for insert to authenticated with check (created_by = auth.uid());
drop policy if exists "bike_groups_owner_update" on public.bike_groups;
create policy "bike_groups_owner_update" on public.bike_groups
  for update to authenticated using (created_by = auth.uid()) with check (created_by = auth.uid());
drop policy if exists "bike_groups_owner_delete" on public.bike_groups;
create policy "bike_groups_owner_delete" on public.bike_groups
  for delete to authenticated using (created_by = auth.uid());

drop policy if exists "group_members_read_members" on public.bike_group_members;
create policy "group_members_read_members" on public.bike_group_members
  for select to authenticated using (public.is_bisiklet_group_member(group_id));
drop policy if exists "group_members_owner_add" on public.bike_group_members;
create policy "group_members_owner_add" on public.bike_group_members
  for insert to authenticated with check (
    exists (select 1 from public.bike_groups g where g.id = group_id and g.created_by = auth.uid())
  );
drop policy if exists "group_members_self_leave_or_owner_remove" on public.bike_group_members;
create policy "group_members_self_leave_or_owner_remove" on public.bike_group_members
  for delete to authenticated using (
    user_id = auth.uid()
    or exists (select 1 from public.bike_groups g where g.id = group_id and g.created_by = auth.uid())
  );

drop policy if exists "group_locations_read_members" on public.group_locations;
create policy "group_locations_read_members" on public.group_locations
  for select to authenticated using (public.is_bisiklet_group_member(group_id));
drop policy if exists "group_locations_insert_own" on public.group_locations;
create policy "group_locations_insert_own" on public.group_locations
  for insert to authenticated with check (user_id = auth.uid() and public.is_bisiklet_group_member(group_id));
drop policy if exists "group_locations_update_own" on public.group_locations;
create policy "group_locations_update_own" on public.group_locations
  for update to authenticated using (user_id = auth.uid() and public.is_bisiklet_group_member(group_id))
  with check (user_id = auth.uid() and public.is_bisiklet_group_member(group_id));
drop policy if exists "group_locations_delete_own" on public.group_locations;
create policy "group_locations_delete_own" on public.group_locations
  for delete to authenticated using (user_id = auth.uid() or exists (
    select 1 from public.bike_groups g where g.id = group_id and g.created_by = auth.uid()
  ));

-- 5) Tehlike / yol bildirimi temeli. Koordinatlar topluluk bildirimi olarak kullanilir;
-- ev bolgesi noktalarini istemciden gondermemek uygulamanin sorumlulugundadir.
create table if not exists public.community_reports (
  id uuid primary key default gen_random_uuid(),
  created_by uuid not null references auth.users(id) on delete cascade,
  report_type text not null check (report_type in ('pothole', 'blocked', 'danger', 'bad_surface', 'closed_path', 'crossing')),
  latitude double precision not null,
  longitude double precision not null,
  description text not null default '',
  status text not null default 'open' check (status in ('open', 'confirmed', 'resolved')),
  created_at timestamptz not null default now(),
  constraint community_reports_lat_range check (latitude between -90 and 90),
  constraint community_reports_lon_range check (longitude between -180 and 180),
  constraint community_reports_description_len check (char_length(description) <= 300)
);

alter table public.community_reports enable row level security;
grant select, insert, update, delete on public.community_reports to authenticated;
drop policy if exists "community_reports_read_open" on public.community_reports;
create policy "community_reports_read_open" on public.community_reports
  for select to authenticated using (status <> 'resolved' or created_by = auth.uid());
drop policy if exists "community_reports_insert_self" on public.community_reports;
create policy "community_reports_insert_self" on public.community_reports
  for insert to authenticated with check (created_by = auth.uid());
drop policy if exists "community_reports_update_self" on public.community_reports;
create policy "community_reports_update_self" on public.community_reports
  for update to authenticated using (created_by = auth.uid()) with check (created_by = auth.uid());
drop policy if exists "community_reports_delete_self" on public.community_reports;
create policy "community_reports_delete_self" on public.community_reports
  for delete to authenticated using (created_by = auth.uid());

-- Realtime: grup konumlari ve uyelik degisikliklerini dinlemek icin hazir.
do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    if not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'group_locations') then
      alter publication supabase_realtime add table public.group_locations;
    end if;
    if not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'bike_group_members') then
      alter publication supabase_realtime add table public.bike_group_members;
    end if;
  end if;
end $$;

-- Kontrol: RLS acik mi?
select schemaname, tablename, rowsecurity
from pg_tables
where schemaname = 'public'
  and tablename in ('user_profiles', 'user_backups', 'user_photos', 'bike_groups', 'bike_group_members', 'group_locations', 'community_reports')
order by tablename;

-- ============================================================
-- EK: ARKADASLIK KODU VE ISTEKLERI
-- ============================================================

-- BISIKLET / ARKADASLIK SISTEMI MIGRASYONU
-- Mevcut Supabase projesinde Dashboard > SQL Editor > New query alaninda bir kez calistir.
-- Bu migration kullanici e-postalarini asla aciga cikarmaz. Arkadas bulma 8 karakterli kodla yapilir.

alter table public.user_profiles
  add column if not exists friend_code text;

alter table public.user_profiles
  alter column friend_code set default upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 8));

update public.user_profiles
set friend_code = upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 8))
where friend_code is null or friend_code = '';

alter table public.user_profiles
  alter column friend_code set not null;

create unique index if not exists user_profiles_friend_code_uidx
  on public.user_profiles (friend_code);

create table if not exists public.friend_requests (
  id uuid primary key default gen_random_uuid(),
  from_user uuid not null references auth.users(id) on delete cascade,
  to_user uuid not null references auth.users(id) on delete cascade,
  status text not null default 'pending' check (status in ('pending', 'accepted', 'declined')),
  created_at timestamptz not null default now(),
  constraint friend_requests_not_self check (from_user <> to_user)
);

create unique index if not exists friend_requests_pair_uidx
  on public.friend_requests (least(from_user, to_user), greatest(from_user, to_user));
create index if not exists friend_requests_to_status_idx
  on public.friend_requests (to_user, status, created_at desc);
create index if not exists friend_requests_from_status_idx
  on public.friend_requests (from_user, status, created_at desc);

alter table public.friend_requests enable row level security;
revoke all on public.friend_requests from anon, public;
grant select, insert, delete on public.friend_requests to authenticated;
grant update(status) on public.friend_requests to authenticated;

drop policy if exists "friend_requests_read_participant" on public.friend_requests;
create policy "friend_requests_read_participant" on public.friend_requests
  for select to authenticated
  using (from_user = auth.uid() or to_user = auth.uid());

drop policy if exists "friend_requests_send_self" on public.friend_requests;
create policy "friend_requests_send_self" on public.friend_requests
  for insert to authenticated
  with check (from_user = auth.uid() and to_user <> auth.uid() and status = 'pending');

drop policy if exists "friend_requests_recipient_respond" on public.friend_requests;
create policy "friend_requests_recipient_respond" on public.friend_requests
  for update to authenticated
  using (to_user = auth.uid() and status = 'pending')
  with check (to_user = auth.uid() and status in ('accepted', 'declined'));

drop policy if exists "friend_requests_participant_delete" on public.friend_requests;
create policy "friend_requests_participant_delete" on public.friend_requests
  for delete to authenticated
  using (from_user = auth.uid() or to_user = auth.uid());

-- Gerekli alanlari authenticated kullanicilar okuyabilir; e-posta, telefon ve konum acilmaz.
-- Var olan profile_read_authenticated politikasi bu davranisi saglar.

select 'friend migration ready' as status,
       (select count(*) from public.user_profiles where friend_code is not null) as profiles_with_codes;


-- ===== ANDROID GÜVENLİK GÜNCELLEMESİ =====
-- Kadansas Android güvenlik sertleştirmesi (mevcut sema.sql sonrasında çalıştırılır).
-- Grup katılımı artık kodu bilmekle otomatik olmaz; grup sahibi onaylar.

create extension if not exists pgcrypto;

create table if not exists public.group_join_requests (
  group_id uuid not null references public.groups(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  status text not null default 'pending' check (status in ('pending','accepted','declined')),
  created_at timestamptz not null default now(),
  primary key (group_id, user_id)
);
alter table public.group_join_requests enable row level security;
revoke all on public.group_join_requests from anon, public, authenticated;

create or replace function public.grup_kur() returns json
language plpgsql security definer set search_path = public, extensions as $$
declare g groups; yeni_kod text;
begin
  if auth.uid() is null then raise exception 'Giriş gerekli'; end if;
  delete from groups where bitis_zamani < now() - interval '1 day';
  loop
    yeni_kod := upper(substr(encode(gen_random_bytes(8), 'hex'), 1, 8));
    exit when not exists (select 1 from groups where kod = yeni_kod and bitis_zamani > now());
  end loop;
  insert into groups (kod, sahip) values (yeni_kod, auth.uid()) returning * into g;
  insert into group_members (group_id, user_id) values (g.id, auth.uid());
  return json_build_object('id', g.id, 'kod', g.kod);
end $$;

create or replace function public.gruba_katil(p_kod text) returns json
language plpgsql security definer set search_path = public as $$
declare g groups; onceki text;
begin
  if auth.uid() is null then raise exception 'Giriş gerekli'; end if;
  if upper(coalesce(p_kod,'')) !~ '^[A-F0-9]{8}$' then raise exception 'Grup kodu 8 karakter olmalı'; end if;
  delete from join_attempts where zaman < now() - interval '1 hour';
  if (select count(*) from join_attempts where user_id = auth.uid()) >= 10 then
    raise exception 'Çok fazla yanlış deneme; bir saat sonra dene';
  end if;
  select * into g from groups where kod = upper(p_kod) and bitis_zamani > now();
  if not found then insert into join_attempts (user_id) values (auth.uid()); return null; end if;
  if exists (select 1 from group_members where group_id = g.id and user_id = auth.uid()) then
    return json_build_object('id', g.id, 'kod', g.kod);
  end if;
  select status into onceki from group_join_requests where group_id = g.id and user_id = auth.uid();
  if onceki = 'accepted' then
    if (select count(*) from group_members where group_id = g.id) >= 20 then raise exception 'Grup dolu'; end if;
    insert into group_members (group_id, user_id) values (g.id, auth.uid()) on conflict do nothing;
    return json_build_object('id', g.id, 'kod', g.kod);
  end if;
  insert into group_join_requests (group_id, user_id, status)
  values (g.id, auth.uid(), 'pending')
  on conflict (group_id, user_id) do update set status = 'pending', created_at = now();
  return json_build_object('pending', true, 'id', g.id, 'kod', g.kod);
end $$;

create or replace function public.grup_istekleri(p_id uuid)
returns table(user_id uuid, ad text, created_at timestamptz)
language plpgsql security definer stable set search_path = public as $$
begin
  if not exists (select 1 from groups where id = p_id and sahip = auth.uid()) then
    return;
  end if;
  return query select r.user_id, p.ad, r.created_at
    from group_join_requests r join profiles p on p.id = r.user_id
    where r.group_id = p_id and r.status = 'pending'
    order by r.created_at asc;
end $$;

create or replace function public.grup_istegi_yanitla(p_id uuid, p_kullanici uuid, p_kabul boolean)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from groups where id = p_id and sahip = auth.uid()) then
    raise exception 'Yalnızca grup sahibi onay verebilir';
  end if;
  if not exists (select 1 from group_join_requests where group_id = p_id and user_id = p_kullanici and status = 'pending') then
    raise exception 'Bekleyen istek bulunamadı';
  end if;
  if p_kabul then
    if (select count(*) from group_members where group_id = p_id) >= 20 then raise exception 'Grup dolu'; end if;
    insert into group_members (group_id, user_id) values (p_id, p_kullanici) on conflict do nothing;
    update group_join_requests set status = 'accepted' where group_id = p_id and user_id = p_kullanici;
  else
    update group_join_requests set status = 'declined' where group_id = p_id and user_id = p_kullanici;
  end if;
end $$;

-- Akışta yalnızca görünür paylaşımı olan yazarların sınırlı profil alanları okunabilir.
-- SECURITY DEFINER, posts/routes RLS sorgusunun iç içe tekrarına girmeden görünürlüğü denetler.
create or replace function public.paylasim_yazari(diger uuid) returns boolean
language sql security definer stable set search_path = pg_catalog, public as $$
  select auth.uid() is not null and not public.engelli(diger) and (
    exists (select 1 from public.posts p where p.sahip = diger and not p.gizli
      and (p.gorunurluk = 'herkes' or (p.gorunurluk = 'grup' and public.ayni_grup(diger))))
    or exists (select 1 from public.routes r where r.sahip = diger and not r.gizli
      and (r.gorunurluk = 'herkes' or (r.gorunurluk = 'grup' and public.ayni_grup(diger))))
  );
$$;
revoke all on function public.paylasim_yazari(uuid) from public, anon;
grant execute on function public.paylasim_yazari(uuid) to authenticated;

-- Kendi profili, aynı grup üyeleri ve görünür paylaşımı olan yazarlar.
drop policy if exists profil_oku on public.profiles;
create policy profil_oku on public.profiles for select to authenticated using (
  id = auth.uid() or public.ayni_grup(id) or public.paylasim_yazari(id)
);

-- Geçit oyları / şikayetler için hesap en az 7 günlük olmalı.
-- Yeni adaylar otomatik olarak rotaya alınmaz: panel yöneticisi crossings.admin_onayli=true yapmalıdır.
alter table public.crossings add column if not exists admin_onayli boolean not null default false;

-- Yönetici onaylı geçitler, profil rozeti yeniden hesaplansa da onaylı kalır.
create or replace function public.guven_guncelle(p_kisi uuid) returns void
language plpgsql security definer set search_path = public as $$
declare d int; y int; son_yanlis int; yeni boolean;
begin
  if p_kisi is null then return; end if;
  select count(*) into d from crossings c
  where c.bildiren = p_kisi and c.durum <> 'askida'
    and (select count(distinct v.cihaz) from crossing_votes v
         where v.crossing_id = c.id and v.evet_mi and not v.sahte
           and v.user_id <> p_kisi
           and v.cihaz not in (select cihaz from crossing_votes b
                               where b.crossing_id = c.id and b.user_id = p_kisi)) >= 2
    and exists (select 1 from crossing_votes v join profiles p on p.id = v.user_id
                where v.crossing_id = c.id and v.evet_mi and not v.sahte
                  and v.user_id <> p_kisi and not p.onayli);
  select count(*) into y from crossings where bildiren = p_kisi and durum = 'askida';
  select count(*) into son_yanlis from (
    select durum from crossings where bildiren = p_kisi order by olusturma desc limit 10) s
  where s.durum = 'askida';
  yeni := d >= 5 and son_yanlis < 2;
  update profiles set onayli = yeni, dogru_sayisi = d, yanlis_sayisi = y where id = p_kisi;
  if not yeni then
    update crossings set durum = 'aday'
    where bildiren = p_kisi and durum = 'onayli' and not admin_onayli;
  end if;
end $$;

create or replace function public.gecit_hesapla(p_id uuid) returns void
language plpgsql security definer set search_path = public as $$
declare e int; h int; c crossings; yeni text;
begin
  select * into c from crossings where id = p_id;
  select count(distinct cihaz) filter (where evet_mi and not sahte),
         count(distinct cihaz) filter (where not evet_mi and not sahte)
    into e, h from crossing_votes where crossing_id = p_id;
  if h >= 2 then yeni := 'askida';
  elsif coalesce(c.admin_onayli, false) and e >= 3 then yeni := 'dogrulanmis';
  elsif coalesce(c.admin_onayli, false) then yeni := 'onayli';
  else yeni := 'aday'; end if;
  update crossings set durum = yeni where id = p_id;
  -- Profildeki doğrulanmış geçit sayacı ve onaylı sürücü rozeti de güncel kalsın.
  perform public.guven_guncelle(c.bildiren);
end $$;

-- Supabase panelinden admin_onayli değişince durum ve sürücü sayacı otomatik yenilenir.
create or replace function public.admin_gecit_onayini_hesapla() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  perform public.gecit_hesapla(new.id);
  return new;
end $$;
revoke all on function public.admin_gecit_onayini_hesapla() from public, anon, authenticated;
drop trigger if exists crossings_admin_approval_recalc on public.crossings;
create trigger crossings_admin_approval_recalc
after update of admin_onayli on public.crossings
for each row when (old.admin_onayli is distinct from new.admin_onayli)
execute function public.admin_gecit_onayini_hesapla();

create or replace function public.gecit_oyla(p_id uuid, p_evet boolean, p_lat double precision,
  p_lon double precision, p_cihaz text, p_sahte boolean) returns void
language plpgsql security definer set search_path = public as $$
declare c crossings; created_at timestamptz;
begin
  if auth.uid() is null then raise exception 'Giriş gerekli'; end if;
  select u.created_at into created_at from auth.users u where u.id = auth.uid();
  if created_at is null or created_at > now() - interval '7 days' then raise exception 'Oy vermek için hesabın en az 7 günlük olmalı'; end if;
  select * into c from crossings where id = p_id;
  if not found then raise exception 'Geçit bulunamadı'; end if;
  if uzaklik_m(p_lat, p_lon, c.lat, c.lon) > 45 then raise exception 'Geçide yeterince yakın değilsin'; end if;
  insert into crossing_votes (crossing_id, user_id, cihaz, evet_mi, sahte)
  values (p_id, auth.uid(), p_cihaz, p_evet, p_sahte)
  on conflict (crossing_id, user_id) do update set evet_mi = excluded.evet_mi, sahte = excluded.sahte, cihaz = excluded.cihaz, zaman = now();
  if p_evet and not p_sahte then update crossings set son_teyit = now() where id = p_id; end if;
  perform gecit_hesapla(p_id);
end $$;

create or replace function public.gecit_bildir(p_lat double precision, p_lon double precision,
  p_cihaz text, p_sahte boolean) returns void
language plpgsql security definer set search_path = public as $$
declare yakin uuid; yeni uuid; created_at timestamptz;
begin
  if auth.uid() is null then raise exception 'Giriş gerekli'; end if;
  select u.created_at into created_at from auth.users u where u.id = auth.uid();
  if created_at is null or created_at > now() - interval '7 days' then raise exception 'Geçit oylamak/bildirmek için hesabın en az 7 günlük olmalı'; end if;
  if (select count(*) from crossings where bildiren = auth.uid() and olusturma > now() - interval '1 day') >= 30 then raise exception 'Bugün çok fazla bildirim yaptın'; end if;
  select id into yakin from crossings where abs(lat - p_lat) < 0.001 and abs(lon - p_lon) < 0.001
    and uzaklik_m(lat, lon, p_lat, p_lon) <= 15 order by uzaklik_m(lat, lon, p_lat, p_lon) limit 1;
  if yakin is not null then perform gecit_oyla(yakin, true, p_lat, p_lon, p_cihaz, p_sahte); return; end if;
  insert into crossings (lat, lon, bildiren) values (p_lat, p_lon, auth.uid()) returning id into yeni;
  insert into crossing_votes (crossing_id, user_id, cihaz, evet_mi, sahte) values (yeni, auth.uid(), p_cihaz, true, p_sahte);
  perform gecit_hesapla(yeni);
end $$;

create or replace function public.sikayet_et(p_tur text, p_id text, p_neden text) returns void
language plpgsql security definer set search_path = public as $$
declare created_at timestamptz;
begin
  if auth.uid() is null then raise exception 'Giriş gerekli'; end if;
  select u.created_at into created_at from auth.users u where u.id = auth.uid();
  if created_at is null or created_at > now() - interval '7 days' then raise exception 'Şikayet için hesabın en az 7 günlük olmalı'; end if;
  insert into reports (hedef_tur, hedef_id, sikayet_eden, neden) values (p_tur, p_id, auth.uid(), left(p_neden, 100)) on conflict do nothing;
  if (select count(*) from reports where hedef_tur = p_tur and hedef_id = p_id) >= 3 then
    if p_tur = 'post' then update posts set gizli = true where id = p_id;
    else update routes set gizli = true where id = p_id; end if;
  end if;
end $$;

revoke execute on function public.grup_istekleri(uuid), public.grup_istegi_yanitla(uuid,uuid,boolean) from public, anon;
grant execute on function public.grup_istekleri(uuid), public.grup_istegi_yanitla(uuid,uuid,boolean) to authenticated;


-- ===== WEB GÜVENLİK VE HESAP SİLME GÜNCELLEMESİ =====
-- Kadansas web güvenlik ve hesap silme migration'ı.
-- Supabase Dashboard > SQL Editor'de bir kez çalıştır.

-- Profil tablosunu genel liste olmaktan çıkar: yalnızca profil sahibi, arkadaşlar
-- ve iki tarafın da katıldığı açık arkadaşlık isteği görebilir.
drop policy if exists "profile_read_authenticated" on public.user_profiles;
create policy "profile_read_owner_or_friend" on public.user_profiles
for select to authenticated using (
  id = auth.uid()
  or exists (
    select 1 from public.friend_requests fr
    where fr.status = 'accepted'
      and ((fr.from_user = auth.uid() and fr.to_user = user_profiles.id)
        or (fr.to_user = auth.uid() and fr.from_user = user_profiles.id))
  )
  or exists (
    select 1 from public.friend_requests fr
    where fr.status = 'pending'
      and ((fr.from_user = auth.uid() and fr.to_user = user_profiles.id)
        or (fr.to_user = auth.uid() and fr.from_user = user_profiles.id))
  )
);

-- Arkadaş kodu araması tek bir eşleşme döndürür; tabloyu tarama izni vermez.
create or replace function public.find_bisiklet_friend_by_code(p_code text)
returns table(id uuid, display_name text, friend_code text)
language sql security definer stable set search_path = public as $$
  select p.id, p.display_name, p.friend_code
  from public.user_profiles p
  where auth.uid() is not null
    and p.friend_code = upper(regexp_replace(coalesce(p_code, ''), '[^A-Z0-9]', '', 'g'))
    and p.id <> auth.uid()
    and char_length(upper(regexp_replace(coalesce(p_code, ''), '[^A-Z0-9]', '', 'g'))) = 8
  limit 1;
$$;
revoke all on function public.find_bisiklet_friend_by_code(text) from public, anon;
grant execute on function public.find_bisiklet_friend_by_code(text) to authenticated;

-- Hesap sahibi kendi Auth kaydını siler; FK'ler bağlı bulut kayıtlarını da temizler.
create or replace function public.delete_bisiklet_account()
returns void language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then raise exception 'Giriş gerekli'; end if;
  -- Storage nesneleri uygulama tarafından Supabase Storage API ile silinir.
  -- Burada yalnızca Auth kaydı ve FK ile bağlı ilişkisel veriler silinir.
  delete from auth.users where id = auth.uid();
end;
$$;
revoke all on function public.delete_bisiklet_account() from public, anon;
grant execute on function public.delete_bisiklet_account() to authenticated;

-- ------------------------------------------------------------ kalici surus yedegi
-- Her hesap yalnızca kendi tamamlanmış sürüşlerini okuyup yazabilir.
create table if not exists public.ride_backups (
  user_id uuid not null references auth.users(id) on delete cascade,
  ride_id text not null check (char_length(ride_id) between 1 and 80),
  payload jsonb not null check (jsonb_typeof(payload) = 'object'),
  updated_at timestamptz not null default now(),
  primary key (user_id, ride_id)
);
alter table public.ride_backups enable row level security;
drop policy if exists ride_backups_select_own on public.ride_backups;
create policy ride_backups_select_own on public.ride_backups
  for select to authenticated using (auth.uid() = user_id and auth.jwt() ->> 'is_anonymous' = 'false');
drop policy if exists ride_backups_insert_own on public.ride_backups;
create policy ride_backups_insert_own on public.ride_backups
  for insert to authenticated with check (auth.uid() = user_id and auth.jwt() ->> 'is_anonymous' = 'false');
drop policy if exists ride_backups_update_own on public.ride_backups;
create policy ride_backups_update_own on public.ride_backups
  for update to authenticated using (auth.uid() = user_id and auth.jwt() ->> 'is_anonymous' = 'false')
  with check (auth.uid() = user_id and auth.jwt() ->> 'is_anonymous' = 'false');
drop policy if exists ride_backups_delete_own on public.ride_backups;
create policy ride_backups_delete_own on public.ride_backups
  for delete to authenticated using (auth.uid() = user_id and auth.jwt() ->> 'is_anonymous' = 'false');
grant select, insert, update, delete on public.ride_backups to authenticated;
