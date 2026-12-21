-- IDLE SLAYER WARRIOR — Phase 6 Anti-Cheat RPCs & Economy Hardening
-- Run after 0001_init.sql in Supabase SQL Editor (or `supabase db push`).
--
-- Scope (honest threat model for MVP v0.1.0):
--   - Server-authoritative (SECURITY DEFINER + FOR UPDATE row lock + server RNG/clock):
--       * public.rpc_summon(p_kind, p_count)       -> Diamond deduction & weighted gacha rolls
--       * public.rpc_batch_combine()               -> 5->1 cascading weapon combine & auto-equip
--       * public.rpc_claim_offline_reward()        -> Server-clock offline idle rewards (50%, cap 8h)
--   - Server-owned column `player_saves.last_offline_claim_at` cannot be rewound via direct REST writes.
--   - Client-simulated idle combat drops / boss clears / quests still sync through `player_saves`
--     until a future phase moves full combat simulation server-side.
--   - Never embed `service_role` in clients.

alter table public.player_saves
  add column if not exists last_offline_claim_at timestamptz;

-- ---------------------------------------------------------------------------
-- Integrity trigger: lock server-owned offline claim timestamp & basic bounds
-- ---------------------------------------------------------------------------
create or replace function public.enforce_player_saves_integrity()
returns trigger
language plpgsql
as $$
declare
  v_in_rpc boolean := coalesce(current_setting('app.in_rpc', true), '') = '1';
  v_rank integer;
  v_stage integer;
  v_dia_m double precision;
  v_gold_m double precision;
  v_shard_m double precision;
begin
  if jsonb_typeof(new.state_json) <> 'object' then
    raise exception 'Invalid state_json: must be a JSON object';
  end if;

  if not v_in_rpc then
    if tg_op = 'INSERT' then
      new.last_offline_claim_at := now();
    elsif tg_op = 'UPDATE' then
      -- Clients cannot rewind or fast-forward the server offline timer.
      new.last_offline_claim_at := coalesce(old.last_offline_claim_at, old.updated_at, now());
    end if;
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

drop trigger if exists trg_player_saves_integrity on public.player_saves;
create trigger trg_player_saves_integrity
  before insert or update on public.player_saves
  for each row execute function public.enforce_player_saves_integrity();

-- ---------------------------------------------------------------------------
-- Pure BigNumber JSONB helpers (mirroring godot/src/core/BigNumber.gd)
-- Format: {"m": float, "e": int} with (m=0,e=0) or (1 <= |m| < 10).
-- ---------------------------------------------------------------------------
create or replace function public.bn_norm(p_m double precision, p_e integer)
returns jsonb
language plpgsql
immutable
as $$
declare
  v_m double precision := coalesce(p_m, 0.0);
  v_e integer := coalesce(p_e, 0);
  v_abs double precision;
  v_shift integer;
begin
  if v_m = 0.0 or v_m::text in ('NaN', 'Infinity', '-Infinity') then
    return jsonb_build_object('m', 0.0, 'e', 0);
  end if;
  v_abs := abs(v_m);
  if v_abs < 1.0 or v_abs >= 10.0 then
    v_shift := floor(log(v_abs))::integer;
    if v_shift <> 0 then
      v_m := v_m / power(10.0::double precision, v_shift::double precision);
      v_e := v_e + v_shift;
    end if;
  end if;
  if abs(v_m) >= 10.0 then
    v_m := v_m * 0.1;
    v_e := v_e + 1;
  elsif abs(v_m) < 1.0 then
    v_m := v_m * 10.0;
    v_e := v_e - 1;
  end if;
  return jsonb_build_object('m', v_m, 'e', v_e);
end;
$$;

create or replace function public.bn_from(p_val jsonb)
returns jsonb
language plpgsql
immutable
as $$
begin
  if p_val is null then
    return jsonb_build_object('m', 0.0, 'e', 0);
  elsif jsonb_typeof(p_val) = 'object' then
    return public.bn_norm(
      coalesce((p_val->>'m')::double precision, 0.0),
      coalesce((p_val->>'e')::integer, 0)
    );
  elsif jsonb_typeof(p_val) = 'number' then
    return public.bn_norm((p_val#>>'{}')::double precision, 0);
  end if;
  return jsonb_build_object('m', 0.0, 'e', 0);
end;
$$;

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
    return (case when ae > be then 1 else -1 end) * sa;
  end if;
  if abs(am - bm) <= 1e-12 then
    return 0;
  end if;
  return case when am > bm then 1 else -1 end;
end;
$$;

create or replace function public.bn_add(p_a jsonb, p_b jsonb)
returns jsonb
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
  diff integer;
begin
  if bm = 0.0 then return a; end if;
  if am = 0.0 then return b; end if;
  diff := ae - be;
  if diff > 15 then return a; end if;
  if diff < -15 then return b; end if;
  if diff >= 0 then
    return public.bn_norm(am + bm * power(10.0::double precision, (-diff)::double precision), ae);
  end if;
  return public.bn_norm(am * power(10.0::double precision, diff::double precision) + bm, be);
end;
$$;

create or replace function public.bn_sub_clamped(p_a jsonb, p_b jsonb)
returns jsonb
language plpgsql
immutable
as $$
declare
  neg_b jsonb := public.bn_from(p_b);
  res jsonb;
begin
  neg_b := jsonb_build_object('m', -((neg_b->>'m')::double precision), 'e', (neg_b->>'e')::integer);
  res := public.bn_add(p_a, neg_b);
  if (res->>'m')::double precision < 0.0 then
    return jsonb_build_object('m', 0.0, 'e', 0);
  end if;
  return res;
end;
$$;

create or replace function public.bn_mul_float(p_a jsonb, p_f double precision)
returns jsonb
language plpgsql
immutable
as $$
declare
  a jsonb := public.bn_from(p_a);
  b jsonb := public.bn_norm(p_f, 0);
begin
  if (a->>'m')::double precision = 0.0 or (b->>'m')::double precision = 0.0 then
    return jsonb_build_object('m', 0.0, 'e', 0);
  end if;
  return public.bn_norm(
    (a->>'m')::double precision * (b->>'m')::double precision,
    (a->>'e')::integer + (b->>'e')::integer
  );
end;
$$;

create or replace function public.bn_pow_base(p_base double precision, p_power double precision)
returns jsonb
language plpgsql
immutable
as $$
declare
  v_log10 double precision;
  v_exp integer;
begin
  if p_base is null or p_base <= 0.0 then
    return jsonb_build_object('m', 0.0, 'e', 0);
  end if;
  v_log10 := p_power * log(p_base);
  v_exp := floor(v_log10)::integer;
  return public.bn_norm(power(10.0::double precision, v_log10 - v_exp::double precision), v_exp);
end;
$$;

create or replace function public.bn_floor(p_a jsonb)
returns jsonb
language plpgsql
immutable
as $$
declare
  a jsonb := public.bn_from(p_a);
  am double precision := (a->>'m')::double precision;
  ae integer := (a->>'e')::integer;
begin
  if am = 0.0 then return a; end if;
  if ae < 0 then
    return case when am > 0.0 then jsonb_build_object('m', 0.0, 'e', 0)
                else jsonb_build_object('m', -1.0, 'e', 0) end;
  end if;
  if ae > 15 then return a; end if;
  return public.bn_norm(floor(am * power(10.0::double precision, ae::double precision)), 0);
end;
$$;

-- ---------------------------------------------------------------------------
-- RPC 1: Server-authoritative Weapon / Skill Summon
-- ---------------------------------------------------------------------------
create or replace function public.rpc_summon(p_kind text, p_count integer)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
  v_state jsonb;
  v_cost_num double precision;
  v_cost jsonb;
  v_diamonds jsonb;
  v_results jsonb := '{}'::jsonb;
  v_owned jsonb;
  v_unlocked jsonb;
  v_skills jsonb;
  v_roll double precision;
  v_picked text;
  v_i integer;
  v_j integer;
  v_accum double precision;
  v_w_ids text[] := array['common', 'uncommon', 'rare', 'epic', 'legendary', 'mythic'];
  v_w_wt double precision[] := array[60.0, 25.0, 10.0, 3.8, 1.0, 0.2];
  v_s_ids text[] := array['ember_arc', 'frost_lance', 'cinder_burst', 'static_chain', 'gale_tempo', 'iron_resolve', 'battle_trance', 'last_stand'];
  v_s_wt double precision[] := array[30.0, 30.0, 20.0, 12.0, 20.0, 12.0, 5.0, 2.0];
  v_total_w double precision;
begin
  if v_uid is null then
    raise exception 'Unauthorized';
  end if;
  if p_kind not in ('weapon', 'skill') then
    return jsonb_build_object('ok', false, 'error', 'INVALID_KIND');
  end if;
  if p_count not in (1, 10) then
    return jsonb_build_object('ok', false, 'error', 'INVALID_COUNT');
  end if;

  select state_json into v_state
    from public.player_saves
   where user_id = v_uid
     for update;

  if v_state is null then
    return jsonb_build_object('ok', false, 'error', 'SAVE_NOT_FOUND');
  end if;

  if p_kind = 'weapon' then
    v_cost_num := case when p_count = 10 then 90.0 else 10.0 end;
  else
    v_cost_num := case when p_count = 10 then 135.0 else 15.0 end;
  end if;
  v_cost := public.bn_norm(v_cost_num, 0);
  v_diamonds := public.bn_from(v_state->'diamonds');

  if public.bn_cmp(v_diamonds, v_cost) < 0 then
    return jsonb_build_object('ok', false, 'error', 'INSUFFICIENT_DIAMONDS', 'cost', v_cost);
  end if;

  v_state := jsonb_set(v_state, '{diamonds}', public.bn_sub_clamped(v_diamonds, v_cost), true);

  if p_kind = 'weapon' then
    v_owned := coalesce(v_state->'owned_weapons', '{}'::jsonb);
    v_unlocked := coalesce(v_state->'unlocked_weapons', '[]'::jsonb);
    v_total_w := 100.0;

    for v_i in 1..p_count loop
      v_roll := random() * v_total_w;
      v_accum := 0.0;
      v_picked := 'common';
      for v_j in 1..array_length(v_w_ids, 1) loop
        v_accum := v_accum + v_w_wt[v_j];
        if v_roll <= v_accum then
          v_picked := v_w_ids[v_j];
          exit;
        end if;
      end loop;
      v_owned := jsonb_set(v_owned, array[v_picked], to_jsonb(coalesce((v_owned->>v_picked)::integer, 0) + 1), true);
      if not (v_unlocked ? v_picked) then
        v_unlocked := v_unlocked || to_jsonb(v_picked);
      end if;
      v_results := jsonb_set(v_results, array[v_picked], to_jsonb(coalesce((v_results->>v_picked)::integer, 0) + 1), true);
    end loop;

    v_state := jsonb_set(v_state, '{owned_weapons}', v_owned, true);
    v_state := jsonb_set(v_state, '{unlocked_weapons}', v_unlocked, true);
    v_state := jsonb_set(
      v_state,
      '{weapon_summons}',
      to_jsonb(coalesce((v_state->>'weapon_summons')::integer, 0) + p_count),
      true
    );
  else
    v_skills := coalesce(v_state->'skill_levels', '{}'::jsonb);
    v_total_w := 131.0;

    for v_i in 1..p_count loop
      v_roll := random() * v_total_w;
      v_accum := 0.0;
      v_picked := 'ember_arc';
      for v_j in 1..array_length(v_s_ids, 1) loop
        v_accum := v_accum + v_s_wt[v_j];
        if v_roll <= v_accum then
          v_picked := v_s_ids[v_j];
          exit;
        end if;
      end loop;
      v_skills := jsonb_set(v_skills, array[v_picked], to_jsonb(coalesce((v_skills->>v_picked)::integer, 0) + 1), true);
      v_results := jsonb_set(v_results, array[v_picked], to_jsonb(coalesce((v_results->>v_picked)::integer, 0) + 1), true);
    end loop;

    v_state := jsonb_set(v_state, '{skill_levels}', v_skills, true);
    v_state := jsonb_set(
      v_state,
      '{skill_summons}',
      to_jsonb(coalesce((v_state->>'skill_summons')::integer, 0) + p_count),
      true
    );
  end if;

  v_state := jsonb_set(v_state, '{version}', to_jsonb(3), true);
  v_state := jsonb_set(v_state, '{last_save_unix}', to_jsonb(floor(extract(epoch from now()))::bigint), true);

  perform set_config('app.in_rpc', '1', true);
  update public.player_saves
     set state_json = v_state,
         save_version = 3
   where user_id = v_uid;

  return jsonb_build_object(
    'ok', true,
    'kind', p_kind,
    'count', p_count,
    'cost', v_cost,
    'results', v_results,
    'state_json', v_state
  );
end;
$$;

-- ---------------------------------------------------------------------------
-- RPC 2: Server-authoritative Cascading Batch Combine (5 -> 1)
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
  v_chain text[] := array['common', 'uncommon', 'rare', 'epic', 'legendary', 'mythic'];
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

  v_owned := coalesce(v_state->'owned_weapons', '{}'::jsonb);
  v_unlocked := coalesce(v_state->'unlocked_weapons', '[]'::jsonb);
  v_prev_eq := coalesce(v_state->>'equipped_weapon_id', 'common');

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
  v_state := jsonb_set(v_state, '{version}', to_jsonb(3), true);
  v_state := jsonb_set(v_state, '{last_save_unix}', to_jsonb(floor(extract(epoch from now()))::bigint), true);

  perform set_config('app.in_rpc', '1', true);
  update public.player_saves
     set state_json = v_state,
         save_version = 3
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

-- ---------------------------------------------------------------------------
-- RPC 3: Server-clock Offline Idle Reward Claim (50% efficiency, max 8 hours)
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
  v_ref_at timestamptz;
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

  select state_json, updated_at, last_offline_claim_at
    into v_state, v_updated_at, v_last_claim
    from public.player_saves
   where user_id = v_uid
     for update;

  if v_state is null then
    return jsonb_build_object('ok', false, 'eligible', false, 'error', 'SAVE_NOT_FOUND');
  end if;

  v_ref_at := coalesce(v_last_claim, v_updated_at, v_now);
  v_elapsed := greatest(0, least(28800, floor(extract(epoch from (v_now - v_ref_at)))::integer));

  if v_elapsed < 60 then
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
  v_state := jsonb_set(v_state, '{version}', to_jsonb(3), true);
  v_state := jsonb_set(v_state, '{last_save_unix}', to_jsonb(floor(extract(epoch from v_now))::bigint), true);
  v_state := jsonb_set(v_state, '{last_offline_claim_unix}', to_jsonb(floor(extract(epoch from v_now))::bigint), true);

  perform set_config('app.in_rpc', '1', true);
  update public.player_saves
     set state_json = v_state,
         save_version = 3,
         last_offline_claim_at = v_now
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

-- Restrict SECURITY DEFINER RPCs to authenticated players only
revoke all on function public.rpc_summon(text, integer) from public, anon;
grant execute on function public.rpc_summon(text, integer) to authenticated;

revoke all on function public.rpc_batch_combine() from public, anon;
grant execute on function public.rpc_batch_combine() to authenticated;

revoke all on function public.rpc_claim_offline_reward() from public, anon;
grant execute on function public.rpc_claim_offline_reward() to authenticated;
