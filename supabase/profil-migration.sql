-- Kadansas profil sayfası: kullanıcı adı, biyografi, profil fotoğrafı,
-- çerçeve ve arkadaşlık. Supabase > SQL Editor içinde bir kez çalıştır.
-- Tekrar çalıştırmak güvenlidir; web uygulamasının tablolarını korur.
--
-- DİKKAT: Takma ad, kullanıcı adı, biyografi, profil fotoğrafı ve çerçeve
-- giriş yapmış diğer kullanıcılar tarafından okunabilir (arkadaş bulmak için).
-- Sürüşler ve e-posta adresi paylaşılmaz.

create table if not exists public.user_profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null default 'Bisikletli',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint user_profiles_display_name_len check (char_length(display_name) between 1 and 40)
);

alter table public.user_profiles add column if not exists friend_code text;
alter table public.user_profiles
  alter column friend_code set default upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 8));
update public.user_profiles
  set friend_code = upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 8))
  where friend_code is null or friend_code = '';
alter table public.user_profiles alter column friend_code set not null;
create unique index if not exists user_profiles_friend_code_uidx
  on public.user_profiles (friend_code);

alter table public.user_profiles add column if not exists username text;
alter table public.user_profiles add column if not exists bio text;
alter table public.user_profiles add column if not exists avatar text;
alter table public.user_profiles add column if not exists frame text;

alter table public.user_profiles drop constraint if exists user_profiles_username_format;
alter table public.user_profiles add constraint user_profiles_username_format
  check (username is null or username ~ '^[a-z0-9_.]{3,20}$');
alter table public.user_profiles drop constraint if exists user_profiles_bio_len;
alter table public.user_profiles add constraint user_profiles_bio_len
  check (bio is null or char_length(bio) <= 160);
alter table public.user_profiles drop constraint if exists user_profiles_avatar_len;
alter table public.user_profiles add constraint user_profiles_avatar_len
  check (avatar is null or char_length(avatar) <= 80000);
alter table public.user_profiles drop constraint if exists user_profiles_frame_ids;
alter table public.user_profiles add constraint user_profiles_frame_ids
  check (frame is null or frame in ('yok', 'yol', 'ramazan', 'karbon', 'obsidyen', 'yilbasi'));
create unique index if not exists user_profiles_username_uidx
  on public.user_profiles (lower(username));

alter table public.user_profiles enable row level security;
revoke all on public.user_profiles from anon, public;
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
  for select to authenticated using (from_user = auth.uid() or to_user = auth.uid());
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
  for delete to authenticated using (from_user = auth.uid() or to_user = auth.uid());

notify pgrst, 'reload schema';
