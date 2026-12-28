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
