-- 0011_rift.sql
-- Weekly Rift (v0.4.0, roadmap M4). Run this BEFORE deploying the client that has it.
-- Older clients keep working: nothing they call changes its signature.
--   * The server decides the week (Monday 00:00 WIB) and pays each reward tier
--     once per week through rpc_rift_result. A result for another week is refused.
--   * The number of layers is reported by the client, like all combat results.
--     The server bounds the payout: at most one week's tiers (60 Diamonds).
--   * Tiers, unlock stage and layer limit mirror godot/data/rift.json; change them
--     together (CI compares them).
--   * bn_cmp treats 9.99999999999999 and 10 as equal, like BigNumber.cmp. After
--     many pulls a balance of exactly 10 Diamonds could not pay 10.

create table if not exists public.rift_results (
  user_id uuid not null references auth.users(id) on delete cascade,
  week integer not null,
  best integer not null default 0 check (best >= 0),
  tiers integer not null default 0 check (tiers >= 0),
  updated_at timestamptz not null default now(),
  primary key (user_id, week)
);

alter table public.rift_results enable row level security;

drop policy if exists "rift_results_select_own" on public.rift_results;
create policy "rift_results_select_own"
  on public.rift_results for select
  to authenticated
  using (auth.uid() = user_id);

revoke all on public.rift_results from anon, authenticated;
grant select on public.rift_results to authenticated;

-- Weeks since Monday 1970-01-05 00:00 WIB; same number as RiftSystem.week_index().
create or replace function public.rift_week()
returns integer
language sql
stable
set search_path = public, pg_temp
as $$
  select floor((extract(epoch from now()) + 25200 - 345600) / 604800)::integer;
$$;

revoke all on function public.rift_week() from public, anon;
grant execute on function public.rift_week() to authenticated;

-- ---------------------------------------------------------------------------
-- RPC: report the best result of a week and collect the tiers it opened.
-- ---------------------------------------------------------------------------
create or replace function public.rpc_rift_result(p_week integer, p_layers integer)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
  v_week integer := public.rift_week();
  v_state jsonb;
  v_row public.rift_results%rowtype;
  v_reached integer := 0;
  v_reward integer := 0;
  v_unlock_stage integer := 30;
  v_max_layers integer := 10;
  v_tier_layers integer[] := array[1, 3, 5];
  v_tier_dia integer[] := array[10, 20, 30];
begin
  if v_uid is null then
    raise exception 'Unauthorized';
  end if;

  -- The row lock makes two simultaneous reports run one after the other.
  select state_json into v_state
    from public.player_saves
   where user_id = v_uid
     for update;
  if v_state is null then
    return jsonb_build_object('ok', false, 'error', 'SAVE_NOT_FOUND');
  end if;
  if coalesce((v_state->>'max_stage_reached')::integer, 1) < v_unlock_stage then
    return jsonb_build_object('ok', false, 'error', 'LOCKED');
  end if;

  if p_week is distinct from v_week then
    select * into v_row from public.rift_results where user_id = v_uid and week = v_week;
    return jsonb_build_object('ok', false, 'error', 'WEEK_CHANGED', 'week', v_week,
                              'best', coalesce(v_row.best, 0), 'tiers', coalesce(v_row.tiers, 0));
  end if;

  insert into public.rift_results (user_id, week) values (v_uid, v_week) on conflict do nothing;
  select * into v_row from public.rift_results where user_id = v_uid and week = v_week for update;
  v_row.best := greatest(v_row.best, least(v_max_layers, greatest(0, coalesce(p_layers, 0))));

  for i in 1..array_length(v_tier_layers, 1) loop
    if v_row.best >= v_tier_layers[i] then
      v_reached := i;
      if i > v_row.tiers then
        v_reward := v_reward + v_tier_dia[i];
      end if;
    end if;
  end loop;
  v_row.tiers := greatest(v_row.tiers, v_reached);

  update public.rift_results
     set best = v_row.best, tiers = v_row.tiers, updated_at = now()
   where user_id = v_uid and week = v_week;

  v_state := v_state || jsonb_build_object(
    'diamonds', public.bn_add(public.bn_from(v_state->'diamonds'), public.bn_norm(v_reward::double precision, 0)),
    'rift_week', v_week,
    'rift_best', v_row.best,
    'rift_tiers', v_row.tiers,
    'last_save_unix', floor(extract(epoch from now()))::bigint
  );
  perform set_config('app.in_rpc', '1', true);
  update public.player_saves set state_json = v_state where user_id = v_uid;

  return jsonb_build_object('ok', true, 'week', v_week, 'best', v_row.best,
                            'tiers', v_row.tiers, 'reward_dia', v_reward);
end;
$$;

revoke all on function public.rpc_rift_result(integer, integer) from public, anon;
grant execute on function public.rpc_rift_result(integer, integer) to authenticated;

-- ---------------------------------------------------------------------------
-- bn_cmp (0002 + rounding across a power of ten)
-- ---------------------------------------------------------------------------
create or replace function public.bn_cmp(p_a jsonb, p_b jsonb)
returns integer
language plpgsql
immutable
as $$
declare
  a jsonb := public.bn_from(p_a);
  b jsonb := public.bn_from(p_b);
  am double precision := (a->>'m')::double precision;
  ae integer := (a->>'e')::integer;
  bm double precision := (b->>'m')::double precision;
  be integer := (b->>'e')::integer;
  sa integer := case when am = 0.0 then 0 when am > 0.0 then 1 else -1 end;
  sb integer := case when bm = 0.0 then 0 when bm > 0.0 then 1 else -1 end;
begin
  if sa <> sb then
    return case when sa > sb then 1 else -1 end;
  end if;
  if sa = 0 then
    return 0;
  end if;
  if ae <> be then
    if (ae = be + 1 and abs(am * 10.0 - bm) <= 1e-11)
       or (be = ae + 1 and abs(am - bm * 10.0) <= 1e-11) then
      return 0;
    end if;
    return (case when ae > be then 1 else -1 end) * sa;
  end if;
  if abs(am - bm) <= 1e-12 then
    return 0;
  end if;
  return case when am > bm then 1 else -1 end;
end;
$$;

-- Make the API see the new function at once.
notify pgrst, 'reload schema';
