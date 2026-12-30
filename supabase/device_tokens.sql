create table if not exists public.device_tokens (
  token text primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.device_tokens enable row level security;

revoke all on table public.device_tokens from public, anon, authenticated;
grant select, insert, update, delete
  on table public.device_tokens to authenticated;

drop policy if exists "device_tokens_select_own"
  on public.device_tokens;
create policy "device_tokens_select_own"
  on public.device_tokens
  for select
  to authenticated
  using (user_id = (select auth.uid()));

drop policy if exists "device_tokens_insert_own"
  on public.device_tokens;
create policy "device_tokens_insert_own"
  on public.device_tokens
  for insert
  to authenticated
  with check (user_id = (select auth.uid()));

drop policy if exists "device_tokens_update_own"
  on public.device_tokens;
create policy "device_tokens_update_own"
  on public.device_tokens
  for update
  to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

drop policy if exists "device_tokens_delete_own"
  on public.device_tokens;
create policy "device_tokens_delete_own"
  on public.device_tokens
  for delete
  to authenticated
  using (user_id = (select auth.uid()));
