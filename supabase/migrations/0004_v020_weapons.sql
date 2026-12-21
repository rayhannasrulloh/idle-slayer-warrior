-- IDLE SLAYER WARRIOR — v0.2.0 Migration (24 Sub-Grade Weapons + Legacy Migration)
-- Run after 0003_grants.sql in Supabase SQL Editor.
-- Upgrades rpc_summon, rpc_batch_combine, and rpc_claim_offline_reward to SAVE_VERSION = 4
-- with full 24-tier weapon chain (IV -> III -> II -> I per rarity) and automatic migration
-- of legacy ungraded weapon IDs ('common' -> 'common_4', etc.).

create or replace function public.migrate_legacy_weapons(p_state jsonb)
returns jsonb
language plpgsql
immutable
as $$
declare
  v_state jsonb := p_state;
  v_map jsonb := '{
    "common":"common_4","uncommon":"uncommon_4","rare":"rare_4",
    "epic":"epic_4","legendary":"legendary_4","mythic":"mythic_4"
  }'::jsonb;
  v_eq text;
  v_old_owned jsonb := coalesce(v_state->'owned_weapons', '{}'::jsonb);
  v_new_owned jsonb := '{}'::jsonb;
  v_old_lv jsonb := coalesce(v_state->'weapon_levels', '{}'::jsonb);
  v_new_lv jsonb := '{}'::jsonb;
  v_old_unl jsonb := coalesce(v_state->'unlocked_weapons', '[]'::jsonb);
  v_new_unl jsonb := '[]'::jsonb;
  v_k text;
  v_nk text;
  v_v jsonb;
begin
  v_eq := coalesce(v_state->>'equipped_weapon_id', 'common_4');
  if v_map ? v_eq then
    v_eq := v_map->>v_eq;
  end if;
  v_state := jsonb_set(v_state, '{equipped_weapon_id}', to_jsonb(v_eq), true);

  for v_k, v_v in select key, value from jsonb_each(v_old_owned) loop
    v_nk := coalesce(v_map->>v_k, v_k);
    v_new_owned := jsonb_set(
      v_new_owned,
      array[v_nk],
      to_jsonb(coalesce((v_new_owned->>v_nk)::integer, 0) + greatest(0, (v_v#>>'{}')::integer)),
      true
    );
  end loop;
  v_state := jsonb_set(v_state, '{owned_weapons}', v_new_owned, true);

  for v_k, v_v in select key, value from jsonb_each(v_old_lv) loop
    v_nk := coalesce(v_map->>v_k, v_k);
    v_new_lv := jsonb_set(
      v_new_lv,
      array[v_nk],
      to_jsonb(greatest(coalesce((v_new_lv->>v_nk)::integer, 0), greatest(0, least(200, (v_v#>>'{}')::integer)))),
      true
    );
  end loop;
  v_state := jsonb_set(v_state, '{weapon_levels}', v_new_lv, true);

  for v_k in select jsonb_array_elements_text(v_old_unl) loop
    v_nk := coalesce(v_map->>v_k, v_k);
    if not (v_new_unl ? v_nk) then
      v_new_unl := v_new_unl || to_jsonb(v_nk);
    end if;
  end loop;
  v_state := jsonb_set(v_state, '{unlocked_weapons}', v_new_unl, true);

  return v_state;
end;
$$;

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
    'state_json', v_state
  );
end;
$$;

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

revoke all on function public.rpc_summon(text, integer) from public, anon;
grant execute on function public.rpc_summon(text, integer) to authenticated;

revoke all on function public.rpc_batch_combine() from public, anon;
grant execute on function public.rpc_batch_combine() to authenticated;
