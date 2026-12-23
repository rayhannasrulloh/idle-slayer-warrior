-- 0010_skills_v040.sql
-- Six new skills in the summon pool (v0.4.0, roadmap M3). Run this BEFORE
-- deploying the client that has them.
--   * rpc_summon takes p_pool. Older clients do not send it and keep the eight
--     skills they know (pool 1); the v0.4.0 client asks for pool 2.
--   * Weights are the rarity weights of SummonSystem.gd applied to
--     godot/data/skills.json; change them together (CI compares them).
--   * Weapon summons, costs and the Lv.50 cap are unchanged.

-- The old two-argument version must go, or a call without p_pool is ambiguous.
drop function if exists public.rpc_summon(text, integer);

create or replace function public.rpc_summon(p_kind text, p_count integer, p_pool integer default 1)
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
  -- Pool 2 (v0.4.0) adds six skills. Clients that do not know them keep pool 1.
  if p_pool >= 2 then
    v_s_ids := array['ember_arc','frost_lance','cinder_burst','static_chain','gale_tempo','iron_resolve','battle_trance','last_stand','windshear_fan','falling_talon','hoarfrost_ring','storm_brand','still_waters','ember_mending'];
    v_s_wt := array[30.0,30.0,20.0,12.0,20.0,12.0,5.0,2.0,30.0,12.0,20.0,5.0,20.0,12.0];
  end if;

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
    select sum(w) into v_total_w from unnest(v_s_wt) w;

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

  v_state := jsonb_set(v_state, '{last_save_unix}', to_jsonb(floor(extract(epoch from now()))::bigint), true);

  perform set_config('app.in_rpc', '1', true);
  update public.player_saves
     set state_json = v_state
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

revoke all on function public.rpc_summon(text, integer, integer) from public, anon;
grant execute on function public.rpc_summon(text, integer, integer) to authenticated;

-- Make the API see the new signature at once.
notify pgrst, 'reload schema';
