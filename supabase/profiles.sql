create table if not exists public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  name text not null check (char_length(btrim(name)) > 0),
  role text not null default 'seeker'
    check (role in ('seeker', 'owner', 'admin')),
  created_at timestamptz not null default now()
);

alter table public.profiles enable row level security;

drop policy if exists "Users can read their own profile"
  on public.profiles;
create policy "Users can read their own profile"
  on public.profiles
  for select
  to authenticated
  using ((select auth.uid()) = id);

drop policy if exists "Users can update their own profile name"
  on public.profiles;
create policy "Users can update their own profile name"
  on public.profiles
  for update
  to authenticated
  using ((select auth.uid()) = id)
  with check ((select auth.uid()) = id);

revoke all on table public.profiles from public, anon, authenticated;
revoke update (role) on table public.profiles from public, anon, authenticated;
grant select on table public.profiles to authenticated;
grant update (name) on table public.profiles to authenticated;

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  profile_name text;
  requested_role text;
begin
  profile_name := coalesce(
    nullif(pg_catalog.btrim(new.raw_user_meta_data ->> 'name'), ''),
    nullif(pg_catalog.split_part(coalesce(new.email, ''), '@', 1), ''),
    'Pengguna'
  );
  requested_role := new.raw_user_meta_data ->> 'role';

  insert into public.profiles (id, name, role)
  values (
    new.id,
    profile_name,
    case
      when requested_role in ('seeker', 'owner') then requested_role
      else 'seeker'
    end
  )
  on conflict (id) do nothing;

  return new;
end;
$$;

revoke all on function public.handle_new_user() from public, anon, authenticated;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

insert into public.profiles (id, name, role)
select
  users.id,
  coalesce(
    nullif(pg_catalog.btrim(users.raw_user_meta_data ->> 'name'), ''),
    nullif(pg_catalog.split_part(coalesce(users.email, ''), '@', 1), ''),
    'Pengguna'
  ),
  case
    when users.raw_user_meta_data ->> 'role' in ('seeker', 'owner')
      then users.raw_user_meta_data ->> 'role'
    else 'seeker'
  end
from auth.users as users
on conflict (id) do nothing;

-- Trusted SQL Editor only; never assign admin through the client app.
-- update public.profiles set role = 'admin' where id = '<auth.users UUID>';
