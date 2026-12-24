-- 0012_offline_12h.sql
-- Offline rewards count up to 12 hours (was 8), plus 1 hour per level of the
-- Banked Coals Ember node (up to 16 hours). Run this BEFORE deploying the client
-- that shows 12 hours; older clients keep working and simply receive more.
-- The save trigger and rpc_claim_offline_reward (0009) both read the cap from
-- this function. It mirrors OfflineProgress.MAX_OFFLINE_SEC; change them together.

create or replace function public.max_offline_sec(p_nodes jsonb)
returns integer
language sql
immutable
set search_path = public, pg_temp
as $$
  select 43200 + (public.ember_effect(p_nodes, 'offline_hours') * 3600)::integer;
$$;

revoke all on function public.max_offline_sec(jsonb) from public, anon;
grant execute on function public.max_offline_sec(jsonb) to authenticated;
