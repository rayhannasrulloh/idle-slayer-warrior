-- IDLE SLAYER WARRIOR — Explicit Data API Table Grants (Phase 6 fix)
-- Run after 0001_init.sql and 0002_rpc_anticheat.sql in Supabase SQL Editor.
-- Required on newer Supabase projects where newly created `public` tables do not
-- automatically grant SELECT/INSERT/UPDATE/DELETE to `anon` or `authenticated`.
-- Row Level Security (RLS) policies from 0001_init.sql still filter every row.

grant usage on schema public to anon, authenticated;

-- player_saves: strictly authenticated owners only (filtered by auth.uid() = user_id RLS)
revoke all on table public.player_saves from anon;
grant select, insert, update, delete on table public.player_saves to authenticated;

-- leaderboard_entries: public read, authenticated owner-only write (filtered by RLS)
grant select on table public.leaderboard_entries to anon, authenticated;
grant insert, update, delete on table public.leaderboard_entries to authenticated;
