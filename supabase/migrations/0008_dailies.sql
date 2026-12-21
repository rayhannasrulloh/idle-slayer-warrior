-- 0008_dailies.sql
-- Daily missions + login streak (v0.3.0, roadmap M3.2).
--   * Days roll over at 00:00 WIB (UTC+7) on the SERVER clock, so changing the
--     device clock cannot claim the same reward twice.
--   * Claims go through rpc_claim_daily, which pays Diamonds inside the RPC
--     (trusted by the 0006/0007 save limits), at most once per mission per day.
--   * Mission progress (kills, skills cast, ...) is counted on the client like
--     every other combat stat; the server bounds the payout, not the progress:
--     the most a modified client can take is one day's rewards (60 + 40 Diamonds).
--   * Rewards mirror godot/data/dailies.json; change both together.

create table if not exists public.daily_claims (
  user_id uuid not null references auth.users(id) on delete cascade,
  day date not null,
  mission text not null,
  reward_dia integer not null check (reward_dia >= 0),
  claimed_at timestamptz not null default now(),
  primary key (user_id, day, mission)
);

create table if not exists public.login_streaks (
  user_id uuid primary key references auth.users(id) on delete cascade,
  streak integer not null default 0 check (streak >= 0),
  last_day date,
  updated_at timestamptz not null default now()
);

alter table public.daily_claims enable row level security;
alter table public.login_streaks enable row level security;

drop policy if exists "daily_claims_select_own" on public.daily_claims;
create policy "daily_claims_select_own"
  on public.daily_claims for select
  to authenticated
  using (auth.uid() = user_id);

drop policy if exists "login_streaks_select_own" on public.login_streaks;
create policy "login_streaks_select_own"
  on public.login_streaks for select
  to authenticated
  using (auth.uid() = user_id);

-- Clients may only read their own rows; every write goes through the RPC.
revoke all on public.daily_claims from anon, authenticated;
revoke all on public.login_streaks from anon, authenticated;
grant select on public.daily_claims to authenticated;
grant select on public.login_streaks to authenticated;

-- Current date in WIB (UTC+7, no daylight saving).
create or replace function public.wib_today()
returns date
language sql
stable
set search_path = public, pg_temp
as $$
  select ((now() at time zone 'UTC') + interval '7 hours')::date;
$$;

-- ---------------------------------------------------------------------------
-- RPC: claim one daily mission (`d_*`) or the login streak reward (`login`)
-- ---------------------------------------------------------------------------
create or replace function public.rpc_claim_daily(p_id text)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
  v_day date := public.wib_today();
  v_state jsonb;
  v_reward integer;
  v_streak integer := 0;
  v_last date;
  v_streak_rewards integer[] := array[10, 10, 15, 15, 20, 20, 40];
begin
  if v_uid is null then
    raise exception 'Unauthorized';
  end if;

  v_reward := case p_id
    when 'd_kills' then 15
    when 'd_skills' then 10
    when 'd_boss_fights' then 15
    when 'd_enhance' then 10
    when 'd_summon' then 10
    else null
  end;
  if p_id is distinct from 'login' and v_reward is null then
    return jsonb_build_object('ok', false, 'error', 'UNKNOWN_ID');
  end if;

  select state_json into v_state
    from public.player_saves
   where user_id = v_uid
     for update;
  if v_state is null then
    return jsonb_build_object('ok', false, 'error', 'SAVE_NOT_FOUND');
  end if;

  if p_id = 'login' then
    select streak, last_day into v_streak, v_last
      from public.login_streaks
     where user_id = v_uid
       for update;
    if v_last = v_day then
      return jsonb_build_object('ok', false, 'error', 'ALREADY_CLAIMED',
                                'id', p_id, 'day', v_day::text, 'streak', v_streak);
    end if;
    v_streak := case when v_last = v_day - 1 then coalesce(v_streak, 0) + 1 else 1 end;
    v_reward := v_streak_rewards[((v_streak - 1) % array_length(v_streak_rewards, 1)) + 1];
    insert into public.login_streaks (user_id, streak, last_day, updated_at)
         values (v_uid, v_streak, v_day, now())
    on conflict (user_id) do update
          set streak = excluded.streak,
              last_day = excluded.last_day,
              updated_at = excluded.updated_at;
  else
    insert into public.daily_claims (user_id, day, mission, reward_dia)
         values (v_uid, v_day, p_id, v_reward)
    on conflict do nothing;
    if not found then
      return jsonb_build_object('ok', false, 'error', 'ALREADY_CLAIMED', 'id', p_id, 'day', v_day::text);
    end if;
  end if;

  v_state := jsonb_set(
    v_state,
    '{diamonds}',
    public.bn_add(public.bn_from(v_state->'diamonds'), public.bn_norm(v_reward::double precision, 0)),
    true
  );
  v_state := jsonb_set(v_state, '{last_save_unix}', to_jsonb(floor(extract(epoch from now()))::bigint), true);

  perform set_config('app.in_rpc', '1', true);
  update public.player_saves
     set state_json = v_state
   where user_id = v_uid;

  return jsonb_build_object(
    'ok', true,
    'id', p_id,
    'reward_dia', v_reward,
    'day', v_day::text,
    'streak', v_streak
  );
end;
$$;

revoke all on function public.rpc_claim_daily(text) from public, anon;
grant execute on function public.rpc_claim_daily(text) to authenticated;

revoke all on function public.wib_today() from public, anon;
grant execute on function public.wib_today() to authenticated;
