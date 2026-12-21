-- 0005_offline_fix.sql
-- Fixes found in the v0.2.0 audit:
--   * rpc_claim_offline_reward measured time since the LAST CLAIM, so time spent
--     playing online also paid out offline rewards (up to 8h per claim).
--     The server now tracks `last_seen_at` on every save and banks only gaps of
--     300s or more (longer than the 180s client sync cadence) as offline time.
--   * Minimum offline time is 300s, matching OfflineProgress.MIN_OFFLINE_SEC.
--   * rpc_claim_offline_reward now writes save version 4.
--   * rpc_batch_combine no longer auto-equips a LOWER grade than the equipped weapon.

alter table public.player_saves
  add column if not exists last_seen_at timestamptz,
  add column if not exists pending_offline_sec integer not null default 0;

update public.player_saves
   set last_seen_at = coalesce(last_seen_at, updated_at, now());

-- ---------------------------------------------------------------------------
-- Integrity trigger: server-owned offline timers & basic bounds
-- ---------------------------------------------------------------------------
create or replace function public.enforce_player_saves_integrity()
returns trigger
language plpgsql
as $$
declare
  v_in_rpc boolean := coalesce(current_setting('app.in_rpc', true), '') = '1';
  v_claiming boolean := coalesce(current_setting('app.offline_claim', true), '') = '1';
  v_gap integer;
  v_rank integer;
  v_stage integer;
  v_dia_m double precision;
  v_gold_m double precision;
  v_shard_m double precision;
begin
  if jsonb_typeof(new.state_json) <> 'object' then
    raise exception 'Invalid state_json: must be a JSON object';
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
      28800,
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
-- RPC: Server-clock Offline Idle Reward Claim (50% efficiency, 300s..8h)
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

  -- Offline time = gaps already banked by the save trigger + the current gap since
  -- the last save. Gaps shorter than 300s are normal online sync cadence, not offline.
  v_gap := greatest(0, floor(extract(epoch from (v_now - coalesce(v_last_seen, v_updated_at, v_now))))::integer);
  v_elapsed := least(28800, greatest(0, coalesce(v_pending, 0)) + case when v_gap >= 300 then v_gap else 0 end);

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
    (1.0 + v_luk * 0.005) * (1.0 + v_promo_gold[v_promo + 1]) * 0.50 * v_kills::double precision
  ));
  v_exp_gain := public.bn_floor(public.bn_mul_float(
    public.bn_mul_float(public.bn_pow_base(1.16, (v_stage - 1)::double precision), 14.0),
    (1.0 + v_promo_exp[v_promo + 1]) * 0.50 * v_kills::double precision
  ));
  v_shard_gain := public.bn_floor(public.bn_mul_float(
    public.bn_norm(floor(v_elapsed::double precision / 1800.0), 0),
    (1.0 + v_luk * 0.005)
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
  v_state := jsonb_set(v_state, '{version}', to_jsonb(4), true);
  v_state := jsonb_set(v_state, '{last_save_unix}', to_jsonb(floor(extract(epoch from v_now))::bigint), true);
  v_state := jsonb_set(v_state, '{last_offline_claim_unix}', to_jsonb(floor(extract(epoch from v_now))::bigint), true);

  perform set_config('app.in_rpc', '1', true);
  perform set_config('app.offline_claim', '1', true);
  update public.player_saves
     set state_json = v_state,
         save_version = 4,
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

-- ---------------------------------------------------------------------------
-- RPC: Batch combine (no auto-equip downgrade)
-- ---------------------------------------------------------------------------
create or replace function public.rpc_batch_combine()
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
  v_state jsonb;
  v_owned jsonb;
  v_unlocked jsonb;
  v_gained jsonb := '{}'::jsonb;
  v_chain text[] := array[
    'common_4','common_3','common_2','common_1',
    'uncommon_4','uncommon_3','uncommon_2','uncommon_1',
    'rare_4','rare_3','rare_2','rare_1',
    'epic_4','epic_3','epic_2','epic_1',
    'legendary_4','legendary_3','legendary_2','legendary_1',
    'mythic_4','mythic_3','mythic_2','mythic_1'
  ];
  v_prev_eq text;
  v_auto_eq text := '';
  v_total integer := 0;
  v_i integer;
  v_id text;
  v_next text;
  v_cnt integer;
  v_batches integer;
begin
  if v_uid is null then
    raise exception 'Unauthorized';
  end if;

  select state_json into v_state
    from public.player_saves
   where user_id = v_uid
     for update;

  if v_state is null then
    return jsonb_build_object('ok', false, 'error', 'SAVE_NOT_FOUND', 'total_combines', 0);
  end if;

  v_state := public.migrate_legacy_weapons(v_state);
  v_owned := coalesce(v_state->'owned_weapons', '{}'::jsonb);
  v_unlocked := coalesce(v_state->'unlocked_weapons', '[]'::jsonb);
  v_prev_eq := coalesce(v_state->>'equipped_weapon_id', 'common_4');

  for v_i in 1..(array_length(v_chain, 1) - 1) loop
    v_id := v_chain[v_i];
    v_next := v_chain[v_i + 1];
    v_cnt := greatest(0, coalesce((v_owned->>v_id)::integer, 0));
    v_batches := v_cnt / 5;
    if v_batches <= 0 then
      continue;
    end if;
    v_owned := jsonb_set(v_owned, array[v_id], to_jsonb(v_cnt - v_batches * 5), true);
    v_owned := jsonb_set(v_owned, array[v_next], to_jsonb(coalesce((v_owned->>v_next)::integer, 0) + v_batches), true);
    if not (v_unlocked ? v_id) then
      v_unlocked := v_unlocked || to_jsonb(v_id);
    end if;
    if not (v_unlocked ? v_next) then
      v_unlocked := v_unlocked || to_jsonb(v_next);
    end if;
    v_gained := jsonb_set(v_gained, array[v_next], to_jsonb(coalesce((v_gained->>v_next)::integer, 0) + v_batches), true);
    v_total := v_total + v_batches;
  end loop;

  if v_total = 0 then
    return jsonb_build_object('ok', false, 'error', 'NOTHING_TO_COMBINE', 'total_combines', 0);
  end if;

  if coalesce((v_owned->>v_prev_eq)::integer, 0) <= 0 then
    for v_i in reverse array_length(v_chain, 1)..1 loop
      -- Never downgrade: only switch to a grade above the (0-copy) equipped weapon.
      exit when v_i <= coalesce(array_position(v_chain, v_prev_eq), 0);
      v_id := v_chain[v_i];
      if coalesce((v_owned->>v_id)::integer, 0) > 0 then
        v_auto_eq := v_id;
        v_state := jsonb_set(v_state, '{equipped_weapon_id}', to_jsonb(v_id), true);
        exit;
      end if;
    end loop;
  end if;

  v_state := jsonb_set(v_state, '{owned_weapons}', v_owned, true);
  v_state := jsonb_set(v_state, '{unlocked_weapons}', v_unlocked, true);
  v_state := jsonb_set(
    v_state,
    '{combines_done}',
    to_jsonb(coalesce((v_state->>'combines_done')::integer, 0) + v_total),
    true
  );
  v_state := jsonb_set(v_state, '{version}', to_jsonb(4), true);
  v_state := jsonb_set(v_state, '{last_save_unix}', to_jsonb(floor(extract(epoch from now()))::bigint), true);

  perform set_config('app.in_rpc', '1', true);
  update public.player_saves
     set state_json = v_state,
         save_version = 4
   where user_id = v_uid;

  return jsonb_build_object(
    'ok', true,
    'total_combines', v_total,
    'gained', v_gained,
    'auto_equipped_id', v_auto_eq,
    'state_json', v_state
  );
end;
$$;

revoke all on function public.rpc_batch_combine() from public, anon;
grant execute on function public.rpc_batch_combine() to authenticated;

revoke all on function public.rpc_claim_offline_reward() from public, anon;
grant execute on function public.rpc_claim_offline_reward() to authenticated;
