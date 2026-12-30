create table if not exists public.kos (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null default auth.uid()
    references auth.users (id) on delete cascade,
  name text not null check (char_length(btrim(name)) > 0),
  address text not null check (char_length(btrim(address)) > 0),
  price numeric not null check (price >= 0),
  created_at timestamptz not null default now()
);

alter table public.kos enable row level security;

revoke all on table public.kos from public, anon, authenticated;
grant select, insert, update, delete on table public.kos to authenticated;

drop policy if exists "kos_select_authenticated" on public.kos;
create policy "kos_select_authenticated"
  on public.kos
  for select
  to authenticated
  using (true);

drop policy if exists "kos_insert_owner_or_admin" on public.kos;
create policy "kos_insert_owner_or_admin"
  on public.kos
  for insert
  to authenticated
  with check (
    owner_id = (select auth.uid())
    and exists (
      select 1
      from public.profiles
      where profiles.id = (select auth.uid())
        and profiles.role in ('owner', 'admin')
    )
  );

drop policy if exists "kos_update_owner" on public.kos;
create policy "kos_update_owner"
  on public.kos
  for update
  to authenticated
  using (owner_id = (select auth.uid()))
  with check (owner_id = (select auth.uid()));

drop policy if exists "kos_delete_owner" on public.kos;
create policy "kos_delete_owner"
  on public.kos
  for delete
  to authenticated
  using (owner_id = (select auth.uid()));
