-- TRIP CHAOS: unrestricted room sizes and Cards Against Humanity game key.
-- Rooms can contain any number of active players; hosts can start with any crew size.

alter table public.rooms
  drop constraint if exists rooms_max_players_check;

alter table public.game_sessions
  drop constraint if exists game_sessions_game_key_check;

alter table public.game_sessions
  add constraint game_sessions_game_key_check
  check (game_key in (
    'undercover',
    'most-likely',
    'truth-chaos',
    'friends-fight',
    'secret-mission',
    'chaos-wheel',
    'cards-against-humanity'
  ));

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

  -- Reuse existing guest membership on reconnect.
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
begin
  perform 1 from public.rooms r
  where r.id = p_room_id
  for update;

  if not public.is_room_host(p_room_id) then
    raise exception 'Only the host can start a game';
  end if;

  if p_game_key not in (
    'undercover',
    'most-likely',
    'truth-chaos',
    'friends-fight',
    'secret-mission',
    'chaos-wheel',
    'cards-against-humanity'
  ) then
    raise exception 'Unknown game';
  end if;

  insert into public.game_sessions (room_id, game_key, started_by)
  values (p_room_id, p_game_key, auth.uid())
  returning id into v_session_id;

  update public.rooms set status = 'playing' where id = p_room_id;
  return v_session_id;
end;
$$;

revoke all on function public.join_room(text, text) from public;
revoke all on function public.start_game(uuid, text) from public;
grant execute on function public.join_room(text, text) to authenticated;
grant execute on function public.start_game(uuid, text) to authenticated;
