-- Reproducible follow-up migration for round lifecycle, scoring and mission completion.
create or replace function public.start_game(p_room_id uuid,p_game_key text)
returns uuid language plpgsql security definer set search_path=public as $$
declare v_session_id uuid; v_status text;
begin
 select r.status into v_status from public.rooms r where r.id=p_room_id and r.host_user_id=auth.uid() for update;
 if v_status is null then raise exception 'Only the host can start a game'; end if;
 if v_status<>'lobby' then raise exception 'This room already has an active game'; end if;
 if p_game_key not in ('undercover','most-likely','truth-chaos','friends-fight','secret-mission','chaos-wheel','cards-against-humanity') then raise exception 'Unknown game'; end if;
 insert into public.game_sessions(room_id,game_key,started_by) values(p_room_id,p_game_key,auth.uid()) returning id into v_session_id;
 update public.rooms set status='playing' where id=p_room_id; return v_session_id;
end; $$;

create or replace function public.start_round(p_game_session_id uuid,p_prompt text,p_duration_seconds integer default 900,p_judge_player_id uuid default null,p_assignments jsonb default '{}'::jsonb)
returns uuid language plpgsql security definer set search_path=public as $$
declare v_room_id uuid; v_round_id uuid; v_round_number integer;
begin
 select gs.room_id into v_room_id from public.game_sessions gs where gs.id=p_game_session_id and gs.status='active' for update;
 if v_room_id is null or not public.is_room_host(v_room_id) then raise exception 'Only the host can open a round for an active game'; end if;
 if exists(select 1 from public.rounds rd where rd.game_session_id=p_game_session_id and rd.status='open') then raise exception 'Close the current round before starting another'; end if;
 if char_length(btrim(coalesce(p_prompt,''))) not between 1 and 500 then raise exception 'Round prompt must be 1–500 characters'; end if;
 if p_duration_seconds not between 10 and 3600 then raise exception 'Round duration must be 10–3600 seconds'; end if;
 if p_judge_player_id is not null and not exists(select 1 from public.players p where p.id=p_judge_player_id and p.room_id=v_room_id and p.is_active) then raise exception 'Judge must be an active player in this room'; end if;
 select coalesce(max(rd.round_number),0)+1 into v_round_number from public.rounds rd where rd.game_session_id=p_game_session_id;
 insert into public.rounds(game_session_id,round_number,opens_at,closes_at,prompt,judge_player_id,game_data) values(p_game_session_id,v_round_number,now(),now()+make_interval(secs=>p_duration_seconds),btrim(p_prompt),p_judge_player_id,'{}'::jsonb) returning id into v_round_id;
 if jsonb_typeof(coalesce(p_assignments,'{}'::jsonb))='object' then insert into public.private_assignments(round_id,player_user_id,payload) select v_round_id,p.user_id,a.value from jsonb_each(coalesce(p_assignments,'{}'::jsonb)) a join public.players p on p.id::text=a.key and p.room_id=v_room_id and p.is_active; end if;
 return v_round_id;
end; $$;

create or replace function public.close_round(p_round_id uuid)
returns jsonb language plpgsql security definer set search_path=public as $$
declare v_room_id uuid; v_session_id uuid; v_result jsonb; v_winner uuid; v_status text;
begin
 select gs.room_id,gs.id,rd.status into v_room_id,v_session_id,v_status from public.rounds rd join public.game_sessions gs on gs.id=rd.game_session_id where rd.id=p_round_id for update of rd;
 if v_room_id is null or not public.is_room_host(v_room_id) then raise exception 'Only the host can close this round'; end if;
 if v_status<>'open' then raise exception 'This round is already closed'; end if;
 select coalesce(jsonb_object_agg(target_player_id::text,vote_count),'{}'::jsonb) into v_result from (select target_player_id,count(*)::integer vote_count from public.round_votes where round_id=p_round_id group by target_player_id) counts;
 select target_player_id into v_winner from public.round_votes where round_id=p_round_id group by target_player_id order by count(*) desc,target_player_id limit 1;
 update public.rounds set status='closed',results=v_result,winner_player_id=v_winner where id=p_round_id;
 if v_winner is not null then insert into public.game_scores(game_session_id,player_id,points) values(v_session_id,v_winner,1) on conflict(game_session_id,player_id) do update set points=public.game_scores.points+1,updated_at=now(); end if;
 return v_result;
end; $$;

create or replace function public.complete_secret_mission(p_round_id uuid)
returns boolean language plpgsql security definer set search_path=public as $$
declare v_room_id uuid; v_assignment_id uuid;
begin
 select gs.room_id into v_room_id from public.rounds rd join public.game_sessions gs on gs.id=rd.game_session_id where rd.id=p_round_id and rd.status='open' and gs.game_key='secret-mission' and rd.closes_at>now();
 if v_room_id is null or not public.is_room_member(v_room_id) then raise exception 'Active secret mission round required'; end if;
 select pa.id into v_assignment_id from public.private_assignments pa where pa.round_id=p_round_id and pa.player_user_id=auth.uid() and pa.payload ? 'mission';
 if v_assignment_id is null then raise exception 'No secret mission is assigned to you'; end if;
 update public.private_assignments set payload=payload || jsonb_build_object('completed',true) where id=v_assignment_id and coalesce((payload->>'completed')::boolean,false)=false;
 return true;
end; $$;
revoke all on function public.complete_secret_mission(uuid) from public;
grant execute on function public.complete_secret_mission(uuid) to authenticated;
grant select on public.game_scores to authenticated;
do $$ begin alter publication supabase_realtime add table public.rounds; exception when duplicate_object then null; end; $$;
