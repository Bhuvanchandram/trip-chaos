-- Allow a returning player to rejoin a live session and let the host finish it.
create or replace function public.join_room(p_room_code text,p_nickname text)
returns table(room_id uuid,player_id uuid,room_code text,host_player_id uuid)
language plpgsql security definer set search_path=public as $$
declare v_room public.rooms%rowtype; v_player_id uuid; v_host_player_id uuid;
begin
 if auth.uid() is null then raise exception 'Guest authentication required'; end if;
 if char_length(btrim(coalesce(p_nickname,''))) not between 1 and 18 then raise exception 'Nickname must be 1–18 characters'; end if;
 select * into v_room from public.rooms r where r.code=upper(btrim(coalesce(p_room_code,''))) for update;
 if not found then raise exception 'Room not found'; end if;
 if v_room.status not in ('lobby','playing') or v_room.expires_at<=now() then raise exception 'This room is no longer accepting players'; end if;
 select p.id into v_player_id from public.players p where p.room_id=v_room.id and p.user_id=auth.uid();
 if v_player_id is not null then
  update public.players set nickname=btrim(p_nickname),is_active=true,last_seen_at=now() where id=v_player_id;
 else
  insert into public.players(room_id,user_id,nickname) values(v_room.id,auth.uid(),btrim(p_nickname)) returning id into v_player_id;
 end if;
 select p.id into v_host_player_id from public.players p where p.room_id=v_room.id and p.user_id=v_room.host_user_id;
 return query select v_room.id,v_player_id,v_room.code,v_host_player_id;
exception when unique_violation then raise exception 'That nickname is already in use in this room, or you already joined';
end; $$;

create or replace function public.finish_game(p_game_session_id uuid)
returns boolean language plpgsql security definer set search_path=public as $$
declare v_room_id uuid;
begin
 select gs.room_id into v_room_id from public.game_sessions gs where gs.id=p_game_session_id and gs.status='active' for update;
 if v_room_id is null or not public.is_room_host(v_room_id) then raise exception 'Only the host can finish this game'; end if;
 update public.game_sessions set status='completed',ended_at=now() where id=p_game_session_id;
 update public.rooms set status='lobby' where id=v_room_id;
 return true;
end; $$;
revoke all on function public.finish_game(uuid) from public;
grant execute on function public.finish_game(uuid) to authenticated;
