-- TRIP CHAOS v1 room and round foundation.
-- Apply with Supabase CLI or the SQL editor after creating a Supabase project.

create extension if not exists pgcrypto;

create table if not exists public.rooms (
  id uuid primary key default gen_random_uuid(),
  code text not null unique check (code ~ '^[0-9]{4}$'),
  name text not null default 'The usual suspects' check (char_length(name) between 1 and 32),
  host_user_id uuid not null references auth.users(id) on delete cascade,
  content_mode text not null default 'mixed' check (content_mode in ('mixed', 'family', 'spicy')),
  status text not null default 'lobby' check (status in ('lobby', 'playing', 'finished', 'expired')),
  max_players smallint not null default 6 check (max_players = 6),
  created_at timestamptz not null default now(),
  expires_at timestamptz not null default now() + interval '12 hours'
);

create table if not exists public.players (
  id uuid primary key default gen_random_uuid(),
  room_id uuid not null references public.rooms(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  nickname text not null check (char_length(btrim(nickname)) between 1 and 18),
  joined_at timestamptz not null default now(),
  last_seen_at timestamptz not null default now(),
  is_active boolean not null default true,
  unique (room_id, user_id)
);

create unique index if not exists players_room_nickname_unique
  on public.players (room_id, lower(nickname));
create index if not exists players_room_active_idx
  on public.players (room_id, is_active);

create table if not exists public.game_sessions (
  id uuid primary key default gen_random_uuid(),
  room_id uuid not null references public.rooms(id) on delete cascade,
  game_key text not null check (game_key in ('undercover', 'most-likely', 'truth-chaos', 'friends-fight', 'secret-mission', 'chaos-wheel')),
  status text not null default 'active' check (status in ('active', 'completed', 'cancelled')),
  started_by uuid not null references auth.users(id),
  started_at timestamptz not null default now(),
  ended_at timestamptz
);
create index if not exists game_sessions_room_idx on public.game_sessions (room_id, started_at desc);

create table if not exists public.rounds (
  id uuid primary key default gen_random_uuid(),
  game_session_id uuid not null references public.game_sessions(id) on delete cascade,
  round_number integer not null check (round_number > 0),
  status text not null default 'open' check (status in ('open', 'closed', 'cancelled')),
  opens_at timestamptz not null default now(),
  closes_at timestamptz not null,
  results jsonb,
  unique (game_session_id, round_number),
  check (closes_at > opens_at)
);
create index if not exists rounds_session_idx on public.rounds (game_session_id, round_number);

-- Raw ballots are intentionally never readable by authenticated clients.
create table if not exists public.round_votes (
  id uuid primary key default gen_random_uuid(),
  round_id uuid not null references public.rounds(id) on delete cascade,
  voter_player_id uuid not null references public.players(id) on delete cascade,
  target_player_id uuid not null references public.players(id) on delete cascade,
  created_at timestamptz not null default now(),
  unique (round_id, voter_player_id),
  check (voter_player_id <> target_player_id)
);

-- Private assignments (Undercover words, Secret Missions) are readable only
-- by the assigned guest. Writes are reserved for trusted server functions.
create table if not exists public.private_assignments (
  id uuid primary key default gen_random_uuid(),
  round_id uuid not null references public.rounds(id) on delete cascade,
  player_user_id uuid not null references auth.users(id) on delete cascade,
  payload jsonb not null,
  created_at timestamptz not null default now(),
  unique (round_id, player_user_id)
);

create or replace function public.is_room_member(p_room_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.players p
    where p.room_id = p_room_id
      and p.user_id = auth.uid()
      and p.is_active
  );
$$;

create or replace function public.is_room_host(p_room_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.rooms r
    where r.id = p_room_id
      and r.host_user_id = auth.uid()
      and r.status in ('lobby', 'playing')
  );
$$;

revoke all on function public.is_room_member(uuid) from public;
revoke all on function public.is_room_host(uuid) from public;
grant execute on function public.is_room_member(uuid) to authenticated;
grant execute on function public.is_room_host(uuid) to authenticated;

alter table public.rooms enable row level security;
alter table public.players enable row level security;
alter table public.game_sessions enable row level security;
alter table public.rounds enable row level security;
alter table public.round_votes enable row level security;
alter table public.private_assignments enable row level security;

drop policy if exists rooms_member_read on public.rooms;
create policy rooms_member_read on public.rooms
  for select to authenticated using (public.is_room_member(id));

drop policy if exists players_member_read on public.players;
create policy players_member_read on public.players
  for select to authenticated using (public.is_room_member(room_id));

drop policy if exists game_sessions_member_read on public.game_sessions;
create policy game_sessions_member_read on public.game_sessions
  for select to authenticated using (public.is_room_member(room_id));

drop policy if exists rounds_member_read on public.rounds;
create policy rounds_member_read on public.rounds
  for select to authenticated using (
    exists (
      select 1 from public.game_sessions gs
      where gs.id = game_session_id
        and public.is_room_member(gs.room_id)
    )
  );

drop policy if exists private_assignments_owner_read on public.private_assignments;
create policy private_assignments_owner_read on public.private_assignments
  for select to authenticated using (player_user_id = auth.uid());

-- No SELECT/INSERT/UPDATE/DELETE policy is intentionally created for round_votes.
-- All ballot writes and aggregate reveals go through SECURITY DEFINER RPCs.

revoke all on public.rooms, public.players, public.game_sessions, public.rounds,
  public.round_votes, public.private_assignments from anon, authenticated;
grant select on public.rooms, public.players, public.game_sessions, public.rounds,
  public.private_assignments to authenticated;

create or replace function public.create_room(
  p_nickname text,
  p_room_name text default 'The usual suspects',
  p_content_mode text default 'mixed'
)
returns table (room_id uuid, player_id uuid, room_code text, host_player_id uuid)
language plpgsql
security definer
set search_path = public
as $$
declare
  v_room_id uuid;
  v_player_id uuid;
  v_code text;
  v_attempt integer;
begin
  if auth.uid() is null then raise exception 'Guest authentication required'; end if;
  if char_length(btrim(coalesce(p_nickname, ''))) not between 1 and 18 then
    raise exception 'Nickname must be 1–18 characters';
  end if;
  if char_length(btrim(coalesce(p_room_name, ''))) not between 1 and 32 then
    raise exception 'Room name must be 1–32 characters';
  end if;
  if p_content_mode not in ('mixed', 'family', 'spicy') then
    raise exception 'Invalid content mode';
  end if;

  for v_attempt in 1..20 loop
    v_code := lpad((floor(random() * 10000))::integer::text, 4, '0');
    begin
      insert into public.rooms (code, name, host_user_id, content_mode)
      values (v_code, btrim(p_room_name), auth.uid(), p_content_mode)
      returning id into v_room_id;
      exit;
    exception when unique_violation then
      if v_attempt = 20 then raise exception 'Could not allocate a room code. Try again.'; end if;
    end;
  end loop;

  insert into public.players (room_id, user_id, nickname)
  values (v_room_id, auth.uid(), btrim(p_nickname))
  returning id into v_player_id;

  return query select v_room_id, v_player_id, v_code, v_player_id;
end;
$$;

create or replace function public.join_room(p_room_code text, p_nickname text)
returns table (room_id uuid, player_id uuid, room_code text, host_player_id uuid)
language plpgsql
security definer
set search_path = public
as $$
declare
  v_room public.rooms%rowtype;
  v_player_id uuid;
  v_host_player_id uuid;
  v_count integer;
begin
  if auth.uid() is null then raise exception 'Guest authentication required'; end if;
  if char_length(btrim(coalesce(p_nickname, ''))) not between 1 and 18 then
    raise exception 'Nickname must be 1–18 characters';
  end if;

  select * into v_room
  from public.rooms r
  where r.code = upper(btrim(coalesce(p_room_code, '')))
  for update;

  if not found then raise exception 'Room not found'; end if;
  if v_room.status <> 'lobby' or v_room.expires_at <= now() then
    raise exception 'This room is no longer accepting players';
  end if;

  -- Reuse the existing guest membership on reconnect instead of consuming a slot.
  select p.id into v_player_id
  from public.players p
  where p.room_id = v_room.id and p.user_id = auth.uid();

  if v_player_id is not null then
    update public.players
    set nickname = btrim(p_nickname), is_active = true, last_seen_at = now()
    where id = v_player_id;

    select p.id into v_host_player_id from public.players p
    where p.room_id = v_room.id and p.user_id = v_room.host_user_id;

    return query select v_room.id, v_player_id, v_room.code, v_host_player_id;
    return;
  end if;

  select count(*) into v_count
  from public.players p
  where p.room_id = v_room.id and p.is_active;

  if v_count >= v_room.max_players then raise exception 'This room is full (6 players maximum)'; end if;

  insert into public.players (room_id, user_id, nickname)
  values (v_room.id, auth.uid(), btrim(p_nickname))
  returning id into v_player_id;

  select p.id into v_host_player_id from public.players p
  where p.room_id = v_room.id and p.user_id = v_room.host_user_id;

  return query select v_room.id, v_player_id, v_room.code, v_host_player_id;
exception
  when unique_violation then
    raise exception 'That nickname is already in use in this room, or you already joined';
end;
$$;

create or replace function public.start_game(p_room_id uuid, p_game_key text)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_session_id uuid;
  v_count integer;
begin
  perform 1 from public.rooms r
  where r.id = p_room_id
  for update;

  if not public.is_room_host(p_room_id) then raise exception 'Only the host can start a game'; end if;
  if p_game_key not in ('undercover', 'most-likely', 'truth-chaos', 'friends-fight', 'secret-mission', 'chaos-wheel') then
    raise exception 'Unknown game';
  end if;

  select count(*) into v_count from public.players p
  where p.room_id = p_room_id and p.is_active;
  if v_count < 4 or v_count > 6 then raise exception 'A game requires 4–6 active players'; end if;

  insert into public.game_sessions (room_id, game_key, started_by)
  values (p_room_id, p_game_key, auth.uid())
  returning id into v_session_id;

  update public.rooms set status = 'playing' where id = p_room_id;
  return v_session_id;
end;
$$;

create or replace function public.open_round(
  p_game_session_id uuid,
  p_round_number integer,
  p_duration_seconds integer default 90
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_room_id uuid;
  v_round_id uuid;
begin
  select gs.room_id into v_room_id
  from public.game_sessions gs
  where gs.id = p_game_session_id and gs.status = 'active';

  if v_room_id is null or not public.is_room_host(v_room_id) then
    raise exception 'Only the host can open a round for an active game';
  end if;
  if p_round_number < 1 or p_duration_seconds not between 10 and 3600 then
    raise exception 'Invalid round number or duration';
  end if;

  insert into public.rounds (game_session_id, round_number, opens_at, closes_at)
  values (p_game_session_id, p_round_number, now(), now() + make_interval(secs => p_duration_seconds))
  returning id into v_round_id;

  return v_round_id;
end;
$$;

create or replace function public.submit_vote(p_round_id uuid, p_target_player_id uuid)
returns boolean
language plpgsql
security definer
set search_path = public
as $$
declare
  v_room_id uuid;
  v_voter_id uuid;
  v_target_room_id uuid;
  v_status text;
  v_closes_at timestamptz;
begin
  select gs.room_id, rd.status, rd.closes_at
    into v_room_id, v_status, v_closes_at
  from public.rounds rd
  join public.game_sessions gs on gs.id = rd.game_session_id
  where rd.id = p_round_id;

  if v_room_id is null or not public.is_room_member(v_room_id) then
    raise exception 'You are not a member of this room';
  end if;
  if v_status <> 'open' or v_closes_at <= now() then
    raise exception 'Voting is closed';
  end if;

  select p.id into v_voter_id from public.players p
  where p.room_id = v_room_id and p.user_id = auth.uid() and p.is_active;

  select p.room_id into v_target_room_id from public.players p
  where p.id = p_target_player_id and p.is_active;

  if v_voter_id is null or v_target_room_id is distinct from v_room_id then
    raise exception 'Invalid voter or target';
  end if;
  if v_voter_id = p_target_player_id then raise exception 'You cannot vote for yourself'; end if;

  insert into public.round_votes (round_id, voter_player_id, target_player_id)
  values (p_round_id, v_voter_id, p_target_player_id);

  return true;
exception
  when unique_violation then raise exception 'You have already voted in this round';
end;
$$;

create or replace function public.close_round(p_round_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_room_id uuid;
  v_result jsonb;
begin
  select gs.room_id into v_room_id
  from public.rounds rd
  join public.game_sessions gs on gs.id = rd.game_session_id
  where rd.id = p_round_id
  for update of rd;

  if v_room_id is null or not public.is_room_host(v_room_id) then
    raise exception 'Only the host can close this round';
  end if;

  select coalesce(jsonb_object_agg(target_player_id::text, vote_count), '{}'::jsonb)
  into v_result
  from (
    select target_player_id, count(*)::integer as vote_count
    from public.round_votes
    where round_id = p_round_id
    group by target_player_id
  ) counts;

  update public.rounds set status = 'closed', results = v_result
  where id = p_round_id and status = 'open';

  return v_result;
end;
$$;

revoke all on function public.create_room(text, text, text) from public;
revoke all on function public.join_room(text, text) from public;
revoke all on function public.start_game(uuid, text) from public;
revoke all on function public.open_round(uuid, integer, integer) from public;
revoke all on function public.submit_vote(uuid, uuid) from public;
revoke all on function public.close_round(uuid) from public;

grant execute on function public.create_room(text, text, text) to authenticated;
grant execute on function public.join_room(text, text) to authenticated;
grant execute on function public.start_game(uuid, text) to authenticated;
grant execute on function public.open_round(uuid, integer, integer) to authenticated;
grant execute on function public.submit_vote(uuid, uuid) to authenticated;
grant execute on function public.close_round(uuid) to authenticated;

-- Enable Realtime delivery for room roster changes. RLS still controls visibility.
do $$
begin
  alter publication supabase_realtime add table public.players;
exception
  when duplicate_object then null;
end;
$$;
