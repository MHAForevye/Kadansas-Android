-- Mevcut Kadansas Supabase projesinde kalıcı Android sürüş yedeğini etkinleştirir.
-- Güvenli biçimde tekrar çalıştırılabilir.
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
  for select to authenticated
  using (auth.uid() = user_id and auth.jwt() ->> 'is_anonymous' = 'false');

drop policy if exists ride_backups_insert_own on public.ride_backups;
create policy ride_backups_insert_own on public.ride_backups
  for insert to authenticated
  with check (auth.uid() = user_id and auth.jwt() ->> 'is_anonymous' = 'false');

drop policy if exists ride_backups_update_own on public.ride_backups;
create policy ride_backups_update_own on public.ride_backups
  for update to authenticated
  using (auth.uid() = user_id and auth.jwt() ->> 'is_anonymous' = 'false')
  with check (auth.uid() = user_id and auth.jwt() ->> 'is_anonymous' = 'false');

drop policy if exists ride_backups_delete_own on public.ride_backups;
create policy ride_backups_delete_own on public.ride_backups
  for delete to authenticated
  using (auth.uid() = user_id and auth.jwt() ->> 'is_anonymous' = 'false');

grant select, insert, update, delete on public.ride_backups to authenticated;
