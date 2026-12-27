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
