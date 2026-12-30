begin;
set local role authenticated;

do $$
declare
  user_a uuid := '<USER_A_UUID>';
  user_b uuid := '<USER_B_UUID>';
  fixture_id uuid;
  updated_rows integer;
  deleted_rows integer;
  inserted_rows integer := 0;
  insert_denied boolean := false;
begin
  if user_a = user_b then
    raise exception 'User A and User B must be different accounts.';
  end if;

  perform pg_catalog.set_config('request.jwt.claim.sub', user_a::text, true);
  perform pg_catalog.set_config(
    'request.jwt.claims',
    pg_catalog.jsonb_build_object(
      'sub', user_a::text,
      'role', 'authenticated'
    )::text,
    true
  );

  if not exists (
    select 1
    from public.profiles
    where id = user_a and role = 'owner'
  ) then
    raise exception 'User A must have role owner.';
  end if;

  insert into public.kos (name, address, price)
  values ('[RLS TEST] temporary fixture', 'Rollback-only test row', 0)
  returning id into fixture_id;

  perform pg_catalog.set_config('request.jwt.claim.sub', user_b::text, true);
  perform pg_catalog.set_config(
    'request.jwt.claims',
    pg_catalog.jsonb_build_object(
      'sub', user_b::text,
      'role', 'authenticated'
    )::text,
    true
  );

  if not exists (
    select 1
    from public.profiles
    where id = user_b and role = 'owner'
  ) then
    raise exception 'User B must have role owner.';
  end if;

  update public.kos
  set name = name
  where id = fixture_id;
  get diagnostics updated_rows = row_count;

  delete from public.kos
  where id = fixture_id;
  get diagnostics deleted_rows = row_count;

  begin
    insert into public.kos (owner_id, name, address, price)
    values (
      user_a,
      '[RLS TEST] unauthorized insert',
      'Rollback-only test row',
      0
    );
    get diagnostics inserted_rows = row_count;
  exception
    when insufficient_privilege then
      insert_denied := true;
  end;

  raise notice
    'User B UPDATE rows=%, DELETE rows=%, INSERT denied=%',
    updated_rows,
    deleted_rows,
    insert_denied;
end;
$$;

rollback;
