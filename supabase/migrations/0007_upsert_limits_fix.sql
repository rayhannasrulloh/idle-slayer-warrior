-- 0007_upsert_limits_fix.sql
-- Fixes 0006: the client saves with an upsert (INSERT ... ON CONFLICT DO UPDATE).
-- Postgres fires the BEFORE INSERT trigger first even when the row exists, so the
-- first-insert limits (based on account age) wrongly rejected normal progress.
-- First-insert limits now apply only when the player has no save row yet; the
-- following BEFORE UPDATE pass enforces the per-save growth limits as intended.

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
