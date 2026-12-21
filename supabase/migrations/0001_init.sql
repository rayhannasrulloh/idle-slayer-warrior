-- IDLE SLAYER WARRIOR — Initial Supabase Schema & RLS (Phase 5)
-- Run in Supabase SQL Editor (or `supabase db push`).
-- Enable Anonymous Sign-Ins in: Authentication -> Providers -> Anonymous Sign-Ins.
-- Security: Every table enforces Row Level Security (RLS). Never ship `service_role` in clients.

create table if not exists public.player_saves (
  user_id uuid primary key references auth.users(id) on delete cascade,
  save_version integer not null default 2,
  state_json jsonb not null,
  updated_at timestamptz not null default now()
);

create table if not exists public.leaderboard_entries (
  user_id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null default 'Slayer'
    check (char_length(display_name) between 2 and 20),
  max_stage_reached integer not null default 1 check (max_stage_reached >= 1),
  level integer not null default 1 check (level >= 1),
  bosses_defeated integer not null default 0 check (bosses_defeated >= 0),
  updated_at timestamptz not null default now()
);

create index if not exists idx_leaderboard_rank
  on public.leaderboard_entries (max_stage_reached desc, level desc, updated_at asc);

create or replace function public.set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists trg_player_saves_updated_at on public.player_saves;
create trigger trg_player_saves_updated_at
  before update on public.player_saves
  for each row execute function public.set_updated_at();

drop trigger if exists trg_leaderboard_updated_at on public.leaderboard_entries;
create trigger trg_leaderboard_updated_at
  before update on public.leaderboard_entries
  for each row execute function public.set_updated_at();

-- Enable RLS on every table
alter table public.player_saves enable row level security;
alter table public.leaderboard_entries enable row level security;

-- player_saves: strictly private to the owning authenticated user
drop policy if exists "player_saves_select_own" on public.player_saves;
create policy "player_saves_select_own"
  on public.player_saves for select
  to authenticated
  using (auth.uid() = user_id);

drop policy if exists "player_saves_insert_own" on public.player_saves;
create policy "player_saves_insert_own"
  on public.player_saves for insert
  to authenticated
  with check (auth.uid() = user_id);

drop policy if exists "player_saves_update_own" on public.player_saves;
create policy "player_saves_update_own"
  on public.player_saves for update
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

drop policy if exists "player_saves_delete_own" on public.player_saves;
create policy "player_saves_delete_own"
  on public.player_saves for delete
  to authenticated
  using (auth.uid() = user_id);

-- leaderboard_entries: public read (non-sensitive summary only), owner-only write
drop policy if exists "leaderboard_select_public" on public.leaderboard_entries;
create policy "leaderboard_select_public"
  on public.leaderboard_entries for select
  to anon, authenticated
  using (true);

drop policy if exists "leaderboard_insert_own" on public.leaderboard_entries;
create policy "leaderboard_insert_own"
  on public.leaderboard_entries for insert
  to authenticated
  with check (auth.uid() = user_id);

drop policy if exists "leaderboard_update_own" on public.leaderboard_entries;
create policy "leaderboard_update_own"
  on public.leaderboard_entries for update
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

drop policy if exists "leaderboard_delete_own" on public.leaderboard_entries;
create policy "leaderboard_delete_own"
  on public.leaderboard_entries for delete
  to authenticated
  using (auth.uid() = user_id);
