-- 0006_design_rules.sql
-- Resolves the ambiguous rules found in the v0.2.0 audit:
--   * Plausibility limits on direct client writes to player_saves: max_stage_reached
--     and diamonds may only grow at a bounded rate (per second since the last save,
--     or since account creation for the first insert). This blocks blatant edits such
--     as "diamonds = 1e9"; it is a mitigation, not full server authority.
--   * Leaderboard entries can never exceed the player's own saved progress.
--   * Skills cap at Lv.50 in rpc_summon; duplicates past the cap give 5 Shards.
--   * rpc_batch_combine auto-equips the best newly forged weapon only when it
--     outranks the equipped weapon (0-copy weapons stay collected and equippable).

-- ---------------------------------------------------------------------------
-- Helpers
-- ---------------------------------------------------------------------------
create or replace function public.bn_to_float(p_val jsonb)
returns double precision
language plpgsql
immutable
set search_path = public, pg_temp
as $$
declare
  v_m double precision := coalesce((p_val->>'m')::double precision, 0.0);
  v_e integer := coalesce((p_val->>'e')::integer, 0);
begin
  if jsonb_typeof(p_val) = 'number' then
    return (p_val #>> '{}')::double precision;
  end if;
  if v_m = 0.0 then
    return 0.0;
  end if;
  -- Clamp the exponent so huge numbers compare as huge instead of overflowing.
  return v_m * power(10.0::double precision, least(300, greatest(-300, v_e)));
end;
$$;

-- Seconds since the calling user's account was created (0 if unknown).
create or replace function public.current_account_age_sec()
returns integer
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select coalesce(greatest(0, floor(extract(epoch from (now() - u.created_at))))::integer, 0)
    from auth.users u
   where u.id = auth.uid();
$$;

revoke all on function public.current_account_age_sec() from public, anon;
grant execute on function public.current_account_age_sec() to authenticated;

-- ---------------------------------------------------------------------------
-- player_saves integrity trigger (0005 offline timers + plausibility limits)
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
begin
  if jsonb_typeof(new.state_json) <> 'object' then
    raise exception 'Invalid state_json: must be a JSON object';
  end if;

  -- Plausibility limits for direct client writes (RPCs and offline claims are trusted).
  -- These cap how fast progress can grow; they do not make the client authoritative-free.
  if not v_in_rpc and not v_claiming then
    v_new_dia := public.bn_to_float(new.state_json->'diamonds');
    if tg_op = 'INSERT' then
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
-- Leaderboard entries cannot exceed the player's saved progress
-- ---------------------------------------------------------------------------
create or replace function public.enforce_leaderboard_integrity()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_state jsonb;
begin
  select state_json into v_state
    from public.player_saves
   where user_id = new.user_id;

  if v_state is null then
    raise exception 'Leaderboard entry requires a cloud save';
  end if;

  if new.max_stage_reached > greatest(1, coalesce((v_state->>'max_stage_reached')::integer, 1))
     or new.level > greatest(1, coalesce((v_state->>'level')::integer, 1))
     or new.bosses_defeated > greatest(0, coalesce((v_state->>'bosses_defeated')::integer, 0)) then
    raise exception 'Leaderboard entry exceeds saved progress';
  end if;

  return new;
end;
$$;

drop trigger if exists trg_leaderboard_integrity on public.leaderboard_entries;
create trigger trg_leaderboard_integrity
  before insert or update on public.leaderboard_entries
  for each row execute function public.enforce_leaderboard_integrity();

-- ---------------------------------------------------------------------------
-- RPC: Summon (skill level cap 50 + overflow Shards)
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
  v_w_ids text[] := array[
    'common_4','common_3','common_2','common_1',
    'uncommon_4','uncommon_3','uncommon_2','uncommon_1',
    'rare_4','rare_3','rare_2','rare_1',
    'epic_4','epic_3','epic_2','epic_1',
    'legendary_4','legendary_3','legendary_2','legendary_1',
    'mythic_4','mythic_3','mythic_2','mythic_1'
  ];
  v_w_wt double precision[] := array[
    30.0,15.0,9.0,6.0,
    12.5,6.25,3.75,2.5,
    5.0,2.5,1.5,1.0,
    1.9,0.95,0.57,0.38,
    0.5,0.25,0.15,0.1,
    0.1,0.05,0.03,0.02
  ];
  v_s_ids text[] := array['ember_arc','frost_lance','cinder_burst','static_chain','gale_tempo','iron_resolve','battle_trance','last_stand'];
  v_s_wt double precision[] := array[30.0,30.0,20.0,12.0,20.0,12.0,5.0,2.0];
  v_total_w double precision;
  v_overflow integer := 0;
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

  v_state := public.migrate_legacy_weapons(v_state);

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
      v_picked := 'common_4';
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
      -- Skills cap at Lv.50; duplicates past the cap convert into 5 Shards each.
      if coalesce((v_skills->>v_picked)::integer, 0) >= 50 then
        v_overflow := v_overflow + 5;
      else
        v_skills := jsonb_set(v_skills, array[v_picked], to_jsonb(coalesce((v_skills->>v_picked)::integer, 0) + 1), true);
      end if;
      v_results := jsonb_set(v_results, array[v_picked], to_jsonb(coalesce((v_results->>v_picked)::integer, 0) + 1), true);
    end loop;

    v_state := jsonb_set(v_state, '{skill_levels}', v_skills, true);
    if v_overflow > 0 then
      v_state := jsonb_set(v_state, '{shards}', public.bn_add(public.bn_from(v_state->'shards'), public.bn_norm(v_overflow::double precision, 0)), true);
    end if;
    v_state := jsonb_set(
      v_state,
      '{skill_summons}',
      to_jsonb(coalesce((v_state->>'skill_summons')::integer, 0) + p_count),
      true
    );
  end if;

  v_state := jsonb_set(v_state, '{version}', to_jsonb(4), true);
  v_state := jsonb_set(v_state, '{last_save_unix}', to_jsonb(floor(extract(epoch from now()))::bigint), true);

  perform set_config('app.in_rpc', '1', true);
  update public.player_saves
     set state_json = v_state,
         save_version = 4
   where user_id = v_uid;

  return jsonb_build_object(
    'ok', true,
    'kind', p_kind,
    'count', p_count,
    'cost', v_cost,
    'results', v_results,
    'overflow_shards', v_overflow,
    'state_json', v_state
  );
end;
$$;

-- ---------------------------------------------------------------------------
-- RPC: Batch combine (collection auto-equip rule)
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

  -- Collection rule: auto-equip the best newly forged weapon only if it outranks
  -- the equipped one (0-copy weapons stay equippable, so copies do not matter).
  for v_i in reverse array_length(v_chain, 1)..1 loop
    exit when v_i <= coalesce(array_position(v_chain, v_prev_eq), 0);
    if v_gained ? v_chain[v_i] then
      v_auto_eq := v_chain[v_i];
      v_state := jsonb_set(v_state, '{equipped_weapon_id}', to_jsonb(v_auto_eq), true);
      exit;
    end if;
  end loop;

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

revoke all on function public.rpc_summon(text, integer) from public, anon;
grant execute on function public.rpc_summon(text, integer) to authenticated;

revoke all on function public.rpc_batch_combine() from public, anon;
grant execute on function public.rpc_batch_combine() to authenticated;
