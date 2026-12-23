-- 0009_ascension.sql
-- Ascension (v0.4.0, roadmap M2). Run this BEFORE deploying the v0.4.0 client.
-- Older clients keep working: every added field and column has a default.
--   * ascension_ledger is the only source of Embers, Ascension counts and node
--     levels. Clients can read their row but never write it; the save trigger
--     copies it into every save, so edited values are ignored.
--   * rpc_ascend pays each run once: the save must belong to the current run
--     (p_ascensions) and the stage must be reachable in the time since the last
--     Ascension. Saves from before the last Ascension are refused (STALE_RUN).
--   * rpc_claim_offline_reward applies the Ember gold, EXP, Shard and offline-cap
--     nodes, matching OfflineProgress and StatCalc on the client.
--   * Unlock stage, Ember formula and nodes mirror godot/data/ascension.json;
--     change both together (CI compares them).

create table if not exists public.ascension_ledger (
  user_id uuid primary key references auth.users(id) on delete cascade,
  ascensions integer not null default 0 check (ascensions >= 0),
  embers bigint not null default 0 check (embers >= 0),
  ember_nodes jsonb not null default '{}'::jsonb,
  last_ascended_at timestamptz
);

alter table public.ascension_ledger enable row level security;

drop policy if exists "ascension_ledger_select_own" on public.ascension_ledger;
create policy "ascension_ledger_select_own"
  on public.ascension_ledger for select
  to authenticated
  using (auth.uid() = user_id);

revoke all on public.ascension_ledger from anon, authenticated;
grant select on public.ascension_ledger to authenticated;

alter table public.leaderboard_entries
  add column if not exists ascensions integer not null default 0;

-- ---------------------------------------------------------------------------
-- Ember node data and helpers
-- ---------------------------------------------------------------------------
create or replace function public.ember_node_defs()
returns table (id text, effect text, per_level double precision, max_level integer, cost_base integer, cost_step integer)
language sql
immutable
set search_path = public, pg_temp
as $$
  values
    ('kindled_edge', 'power', 0.20::double precision, 40, 1, 2),
    ('giantfall', 'boss_dmg', 0.10, 20, 1, 1),
    ('gilded_ash', 'gold', 0.20, 40, 1, 2),
    ('ember_lore', 'exp', 0.15, 20, 1, 1),
    ('shardglow', 'shards', 0.10, 20, 1, 1),
    ('long_stride', 'start_stage', 5, 12, 1, 1),
    ('banked_coals', 'offline_hours', 1, 4, 3, 3);
$$;

-- Sum of per_level x level over the nodes with this effect.
create or replace function public.ember_effect(p_nodes jsonb, p_effect text)
returns double precision
language sql
immutable
set search_path = public, pg_temp
as $$
  select coalesce(sum(d.per_level * least(d.max_level, greatest(0, coalesce((p_nodes->>d.id)::integer, 0)))), 0.0)
    from public.ember_node_defs() d
   where d.effect = p_effect;
$$;

create or replace function public.max_offline_sec(p_nodes jsonb)
returns integer
language sql
immutable
set search_path = public, pg_temp
as $$
  select 28800 + (public.ember_effect(p_nodes, 'offline_hours') * 3600)::integer;
$$;

revoke all on function public.ember_node_defs() from public, anon;
revoke all on function public.ember_effect(jsonb, text) from public, anon;
revoke all on function public.max_offline_sec(jsonb) from public, anon;
grant execute on function public.ember_node_defs() to authenticated;
grant execute on function public.ember_effect(jsonb, text) to authenticated;
grant execute on function public.max_offline_sec(jsonb) to authenticated;

-- ---------------------------------------------------------------------------
-- player_saves integrity trigger (0007 + Ascension ledger)
-- ---------------------------------------------------------------------------
create or replace function public.enforce_player_saves_integrity()
returns trigger
language plpgsql
as $$
declare
  v_in_rpc boolean := coalesce(current_setting('app.in_rpc', true), '') = '1';
  v_claiming boolean := coalesce(current_setting('app.offline_claim', true), '') = '1';
  v_gap integer;
  v_age integer;
  v_allowed_stage double precision;
  v_allowed_dia double precision;
  v_new_dia double precision;
  v_rank integer;
  v_stage integer;
  v_dia_m double precision;
  v_gold_m double precision;
  v_shard_m double precision;
  v_ledger public.ascension_ledger%rowtype;
begin
  if jsonb_typeof(new.state_json) <> 'object' then
    raise exception 'Invalid state_json: must be a JSON object';
  end if;

  -- Ascension fields always come from the server ledger, whatever the client sent.
  select * into v_ledger from public.ascension_ledger l where l.user_id = new.user_id;
  -- Checked on INSERT too: an upsert fires BEFORE INSERT first, and what that pass
  -- writes below is what the BEFORE UPDATE pass then sees.
  if not v_in_rpc
     and coalesce((new.state_json->>'ascensions')::integer, 0) < coalesce(v_ledger.ascensions, 0)
     and (tg_op = 'UPDATE' or exists (select 1 from public.player_saves p where p.user_id = new.user_id)) then
    -- This device still plays the run that was already traded for Embers. Saving it
    -- would bring the old stage back and let the same run be claimed again.
    raise exception 'STALE_RUN: this save is from before the last Ascension';
  end if;
  new.state_json := new.state_json || jsonb_build_object(
    'ascensions', coalesce(v_ledger.ascensions, 0),
    'embers', coalesce(v_ledger.embers, 0),
    'ember_nodes', coalesce(v_ledger.ember_nodes, '{}'::jsonb)
  );

  -- Plausibility limits for direct client writes (RPCs and offline claims are trusted).
  -- These cap how fast progress can grow; they do not make the client authoritative-free.
  if not v_in_rpc and not v_claiming then
    v_new_dia := public.bn_to_float(new.state_json->'diamonds');
    if tg_op = 'INSERT' and exists (select 1 from public.player_saves p where p.user_id = new.user_id) then
      -- Upsert onto an existing row: Postgres fires BEFORE INSERT first, then the
      -- ON CONFLICT update fires BEFORE UPDATE, which applies the real limits.
      v_allowed_stage := 'Infinity'::double precision;
      v_allowed_dia := 'Infinity'::double precision;
    elsif tg_op = 'INSERT' then
      v_age := public.current_account_age_sec();
      v_allowed_stage := 5 + v_age / 3.0;
      v_allowed_dia := 2100 + 2.0 * v_age;
    else
      v_gap := greatest(0, floor(extract(epoch from (now() - coalesce(old.last_seen_at, old.updated_at, now()))))::integer);
      v_allowed_stage := greatest(1, coalesce((old.state_json->>'max_stage_reached')::integer, 1)) + 5 + v_gap / 3.0;
      v_allowed_dia := public.bn_to_float(old.state_json->'diamonds') + 2000 + 2.0 * v_gap;
    end if;
    if coalesce((new.state_json->>'max_stage_reached')::integer, 1) > v_allowed_stage then
      raise exception 'Implausible progress: max_stage_reached grew too fast';
    end if;
    if v_new_dia > v_allowed_dia then
      raise exception 'Implausible progress: diamonds grew too fast';
    end if;
  end if;

  if tg_op = 'INSERT' then
    new.last_offline_claim_at := now();
    new.last_seen_at := now();
    new.pending_offline_sec := 0;
  elsif not v_claiming then
    -- Clients cannot rewind or fast-forward any server offline timer.
    if not v_in_rpc then
      new.last_offline_claim_at := coalesce(old.last_offline_claim_at, old.updated_at, now());
    end if;
    v_gap := greatest(0, floor(extract(epoch from (now() - coalesce(old.last_seen_at, old.updated_at, now()))))::integer);
    new.pending_offline_sec := least(
      public.max_offline_sec(new.state_json->'ember_nodes'),
      greatest(0, coalesce(old.pending_offline_sec, 0)) + case when v_gap >= 300 then v_gap else 0 end
    );
    new.last_seen_at := now();
  end if;

  v_stage := coalesce((new.state_json->>'max_stage_reached')::integer, 1);
  if v_stage < 1 then
    raise exception 'Invalid max_stage_reached';
  end if;

  v_rank := coalesce((new.state_json->>'promotion_rank')::integer, 0);
  if v_rank < 0 or v_rank > 6 then
    raise exception 'Invalid promotion_rank';
  end if;

  v_dia_m := coalesce((new.state_json->'diamonds'->>'m')::double precision, 0.0);
  v_gold_m := coalesce((new.state_json->'gold'->>'m')::double precision, 0.0);
  v_shard_m := coalesce((new.state_json->'shards'->>'m')::double precision, 0.0);
  if v_dia_m < 0.0 or v_gold_m < 0.0 or v_shard_m < 0.0 then
    raise exception 'Negative currency is not allowed';
  end if;

  return new;
end;
$$;

-- ---------------------------------------------------------------------------
-- Leaderboard: the Ascension count comes from the ledger, never from the client
-- ---------------------------------------------------------------------------
create or replace function public.stamp_leaderboard_ascensions()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  new.ascensions := coalesce(
    (select l.ascensions from public.ascension_ledger l where l.user_id = new.user_id), 0);
  return new;
end;
$$;

drop trigger if exists trg_leaderboard_ascensions on public.leaderboard_entries;
create trigger trg_leaderboard_ascensions
  before insert or update on public.leaderboard_entries
  for each row execute function public.stamp_leaderboard_ascensions();

-- ---------------------------------------------------------------------------
-- RPC: Ascend. p_ascensions = the count the client believes it has.
-- ---------------------------------------------------------------------------
create or replace function public.rpc_ascend(p_ascensions integer)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
  v_state jsonb;
  v_ledger public.ascension_ledger%rowtype;
  v_stage integer;
  v_start integer;
  v_run_sec double precision;
  v_gained bigint;
  v_unlock_stage integer := 100;
  v_ember_base double precision := 10;
  v_ember_growth double precision := 1.02;
begin
  if v_uid is null then
    raise exception 'Unauthorized';
  end if;

  -- The row lock makes two simultaneous calls run one after the other.
  select state_json into v_state
    from public.player_saves
   where user_id = v_uid
     for update;
  if v_state is null then
    return jsonb_build_object('ok', false, 'error', 'SAVE_NOT_FOUND');
  end if;

  insert into public.ascension_ledger (user_id) values (v_uid) on conflict do nothing;
  select * into v_ledger from public.ascension_ledger where user_id = v_uid for update;
  if p_ascensions is distinct from v_ledger.ascensions then
    return jsonb_build_object('ok', false, 'error', 'STALE_RUN');
  end if;

  v_stage := least(
    coalesce((v_state->>'stage')::integer, 1),
    coalesce((v_state->>'max_stage_reached')::integer, 1));
  if v_stage < v_unlock_stage then
    return jsonb_build_object('ok', false, 'error', 'STAGE_TOO_LOW', 'stage', v_stage);
  end if;

  -- Same growth limit as max_stage_reached: one stage per 3 seconds of this run.
  v_start := 1 + public.ember_effect(v_ledger.ember_nodes, 'start_stage')::integer;
  v_run_sec := coalesce(
    extract(epoch from (now() - v_ledger.last_ascended_at))::double precision,
    public.current_account_age_sec());
  if v_stage > v_start + 5 + v_run_sec / 3.0 then
    return jsonb_build_object('ok', false, 'error', 'TOO_SOON');
  end if;

  v_gained := floor(v_ember_base * power(v_ember_growth, least(v_stage, 1000) - v_unlock_stage))::bigint;
  update public.ascension_ledger
     set ascensions = ascensions + 1,
         embers = embers + v_gained,
         last_ascended_at = now()
   where user_id = v_uid
  returning * into v_ledger;

  v_state := v_state || jsonb_build_object(
    'stage', v_start,
    'wave_kills', 0,
    'gold', public.bn_norm(0.0, 0),
    'enhance_levels', '{}'::jsonb,
    'last_save_unix', floor(extract(epoch from now()))::bigint
  );
  perform set_config('app.in_rpc', '1', true);
  update public.player_saves set state_json = v_state where user_id = v_uid;

  return jsonb_build_object(
    'ok', true,
    'embers_gained', v_gained,
    'from_stage', v_stage,
    'start_stage', v_start,
    'ascensions', v_ledger.ascensions,
    'embers', v_ledger.embers,
    'ember_nodes', v_ledger.ember_nodes
  );
end;
$$;

-- ---------------------------------------------------------------------------
-- RPC: buy one level of an Ember node. p_level = the level the client sees, so
-- a retry after a lost response cannot buy a second level by accident.
-- ---------------------------------------------------------------------------
create or replace function public.rpc_buy_ember_node(p_node text, p_level integer)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
  v_ledger public.ascension_ledger%rowtype;
  v_def record;
  v_level integer;
  v_cost integer;
  v_error text := '';
begin
  if v_uid is null then
    raise exception 'Unauthorized';
  end if;

  select * into v_def from public.ember_node_defs() d where d.id = p_node;
  if not found then
    return jsonb_build_object('ok', false, 'error', 'UNKNOWN_NODE');
  end if;

  -- Lock the save first, in the same order as rpc_ascend.
  perform 1 from public.player_saves where user_id = v_uid for update;
  if not found then
    return jsonb_build_object('ok', false, 'error', 'SAVE_NOT_FOUND');
  end if;
  select * into v_ledger from public.ascension_ledger where user_id = v_uid for update;
  if not found then
    return jsonb_build_object('ok', false, 'error', 'INSUFFICIENT_EMBERS');
  end if;

  v_level := coalesce((v_ledger.ember_nodes->>p_node)::integer, 0);
  v_cost := v_def.cost_base + v_def.cost_step * v_level;
  if p_level is distinct from v_level then
    v_error := 'LEVEL_CHANGED';
  elsif v_level >= v_def.max_level then
    v_error := 'MAX_LEVEL';
  elsif v_ledger.embers < v_cost then
    v_error := 'INSUFFICIENT_EMBERS';
  else
    update public.ascension_ledger
       set embers = embers - v_cost,
           ember_nodes = jsonb_set(ember_nodes, array[p_node], to_jsonb(v_level + 1), true)
     where user_id = v_uid
    returning * into v_ledger;
    -- Touch the save so its trigger copies the new ledger into it.
    perform set_config('app.in_rpc', '1', true);
    update public.player_saves set state_json = state_json where user_id = v_uid;
  end if;

  return jsonb_build_object(
    'ok', v_error = '',
    'error', v_error,
    'node', p_node,
    'ascensions', v_ledger.ascensions,
    'embers', v_ledger.embers,
    'ember_nodes', v_ledger.ember_nodes
  );
end;
$$;

-- ---------------------------------------------------------------------------
-- RPC: offline reward (0005 + Ember bonuses)
-- ---------------------------------------------------------------------------
create or replace function public.rpc_claim_offline_reward()
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
  v_now timestamptz := now();
  v_state jsonb;
  v_updated_at timestamptz;
  v_last_claim timestamptz;
  v_last_seen timestamptz;
  v_pending integer;
  v_gap integer;
  v_elapsed integer;
  v_kills integer;
  v_stage integer;
  v_promo integer;
  v_luk integer;
  v_area_boost double precision;
  v_nodes jsonb;
  v_promo_exp double precision[] := array[0.0, 0.10, 0.20, 0.35, 0.50, 0.75, 1.00];
  v_promo_gold double precision[] := array[0.0, 0.0, 0.15, 0.25, 0.40, 0.60, 0.80];
  v_gold_gain jsonb;
  v_exp_gain jsonb;
  v_shard_gain jsonb;
  v_exp_cur jsonb;
  v_exp_req jsonb;
  v_level integer;
  v_levels_gained integer := 0;
  v_growth_pts integer;
begin
  if v_uid is null then
    raise exception 'Unauthorized';
  end if;

  select state_json, updated_at, last_offline_claim_at, last_seen_at, pending_offline_sec
    into v_state, v_updated_at, v_last_claim, v_last_seen, v_pending
    from public.player_saves
   where user_id = v_uid
     for update;

  if v_state is null then
    return jsonb_build_object('ok', false, 'eligible', false, 'error', 'SAVE_NOT_FOUND');
  end if;

  v_nodes := coalesce(v_state->'ember_nodes', '{}'::jsonb);

  -- Offline time = gaps already banked by the save trigger + the current gap since
  -- the last save. Gaps shorter than 300s are normal online sync cadence, not offline.
  v_gap := greatest(0, floor(extract(epoch from (v_now - coalesce(v_last_seen, v_updated_at, v_now))))::integer);
  v_elapsed := least(public.max_offline_sec(v_nodes), greatest(0, coalesce(v_pending, 0)) + case when v_gap >= 300 then v_gap else 0 end);

  if v_elapsed < 300 then
    return jsonb_build_object('ok', false, 'eligible', false, 'error', 'NOT_ENOUGH_TIME', 'elapsed_sec', v_elapsed);
  end if;

  v_kills := floor(v_elapsed::double precision / 4.0)::integer;
  v_stage := greatest(1, coalesce((v_state->>'stage')::integer, 1));
  v_promo := greatest(0, least(6, coalesce((v_state->>'promotion_rank')::integer, 0)));
  v_luk := greatest(0, coalesce((v_state->'growth_alloc'->>'luk')::integer, 0));
  v_area_boost := case when v_stage <= 50 then 1.0
                       else power(1.25::double precision, floor((v_stage - 50)::double precision / 20.0)) end;

  v_gold_gain := public.bn_floor(public.bn_mul_float(
    public.bn_mul_float(public.bn_pow_base(1.19, (v_stage - 1)::double precision), 8.0 * v_area_boost),
    (1.0 + v_luk * 0.005) * (1.0 + v_promo_gold[v_promo + 1]) * (1.0 + public.ember_effect(v_nodes, 'gold')) * 0.50 * v_kills::double precision
  ));
  v_exp_gain := public.bn_floor(public.bn_mul_float(
    public.bn_mul_float(public.bn_pow_base(1.16, (v_stage - 1)::double precision), 14.0),
    (1.0 + v_promo_exp[v_promo + 1]) * (1.0 + public.ember_effect(v_nodes, 'exp')) * 0.50 * v_kills::double precision
  ));
  v_shard_gain := public.bn_floor(public.bn_mul_float(
    public.bn_norm(floor(v_elapsed::double precision / 1800.0), 0),
    (1.0 + v_luk * 0.005) * (1.0 + public.ember_effect(v_nodes, 'shards'))
  ));

  v_state := jsonb_set(v_state, '{gold}', public.bn_add(public.bn_from(v_state->'gold'), v_gold_gain), true);
  v_state := jsonb_set(v_state, '{shards}', public.bn_add(public.bn_from(v_state->'shards'), v_shard_gain), true);

  v_level := greatest(1, coalesce((v_state->>'level')::integer, 1));
  v_exp_cur := public.bn_add(public.bn_from(v_state->'exp'), v_exp_gain);
  v_exp_req := public.bn_floor(public.bn_mul_float(public.bn_pow_base(1.22, (v_level - 1)::double precision), 45.0));
  while public.bn_cmp(v_exp_cur, v_exp_req) >= 0 and v_levels_gained < 1000 loop
    v_exp_cur := public.bn_sub_clamped(v_exp_cur, v_exp_req);
    v_level := v_level + 1;
    v_levels_gained := v_levels_gained + 1;
    v_exp_req := public.bn_floor(public.bn_mul_float(public.bn_pow_base(1.22, (v_level - 1)::double precision), 45.0));
  end loop;

  v_growth_pts := greatest(0, coalesce((v_state->>'growth_points')::integer, 0)) + v_levels_gained * 3;
  v_state := jsonb_set(v_state, '{level}', to_jsonb(v_level), true);
  v_state := jsonb_set(v_state, '{exp}', v_exp_cur, true);
  v_state := jsonb_set(v_state, '{growth_points}', to_jsonb(v_growth_pts), true);
  v_state := jsonb_set(v_state, '{last_save_unix}', to_jsonb(floor(extract(epoch from v_now))::bigint), true);
  v_state := jsonb_set(v_state, '{last_offline_claim_unix}', to_jsonb(floor(extract(epoch from v_now))::bigint), true);

  perform set_config('app.in_rpc', '1', true);
  perform set_config('app.offline_claim', '1', true);
  update public.player_saves
     set state_json = v_state,
         last_offline_claim_at = v_now,
         last_seen_at = v_now,
         pending_offline_sec = 0
   where user_id = v_uid;

  return jsonb_build_object(
    'ok', true,
    'eligible', true,
    'elapsed_sec', v_elapsed,
    'kills', v_kills,
    'gold', v_gold_gain,
    'exp', v_exp_gain,
    'shards', v_shard_gain,
    'levels_gained', v_levels_gained,
    'state_json', v_state
  );
end;
$$;

revoke all on function public.rpc_ascend(integer) from public, anon;
grant execute on function public.rpc_ascend(integer) to authenticated;

revoke all on function public.rpc_buy_ember_node(text, integer) from public, anon;
grant execute on function public.rpc_buy_ember_node(text, integer) to authenticated;

revoke all on function public.rpc_claim_offline_reward() from public, anon;
grant execute on function public.rpc_claim_offline_reward() to authenticated;
