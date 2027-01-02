-- TRIP CHAOS playable round engine.
alter table public.rounds
  add column if not exists prompt text,
  add column if not exists game_data jsonb not null default '{}'::jsonb,
  add column if not exists judge_player_id uuid references public.players(id),
  add column if not exists winner_player_id uuid references public.players(id);

create table if not exists public.game_submissions (
  id uuid primary key default gen_random_uuid(),
  round_id uuid not null references public.rounds(id) on delete cascade,
  player_id uuid not null references public.players(id) on delete cascade,
  content text not null check (char_length(btrim(content)) between 1 and 240),
  created_at timestamptz not null default now(),
  unique (round_id, player_id)
);
alter table public.game_submissions enable row level security;
revoke all on public.game_submissions from anon, authenticated;

create table if not exists public.game_scores (
  game_session_id uuid not null references public.game_sessions(id) on delete cascade,
  player_id uuid not null references public.players(id) on delete cascade,
  points integer not null default 0 check (points >= 0),
  updated_at timestamptz not null default now(),
  primary key (game_session_id, player_id)
);
alter table public.game_scores enable row level security;
create policy game_scores_member_read on public.game_scores for select to authenticated using (exists (select 1 from public.game_sessions gs where gs.id = game_scores.game_session_id and public.is_room_member(gs.room_id)));
create index if not exists game_submissions_round_idx on public.game_submissions(round_id);
create index if not exists game_scores_session_points_idx on public.game_scores(game_session_id, points desc);

create or replace function public.start_round(p_game_session_id uuid,p_prompt text,p_duration_seconds integer default 90,p_judge_player_id uuid default null,p_assignments jsonb default '{}'::jsonb)
returns uuid language plpgsql security definer set search_path=public as $$
declare v_room_id uuid; v_round_id uuid; v_round_number integer;
begin
 select gs.room_id into v_room_id from public.game_sessions gs where gs.id=p_game_session_id and gs.status='active' for update;
 if v_room_id is null or not public.is_room_host(v_room_id) then raise exception 'Only the host can open a round for an active game'; end if;
 if char_length(btrim(coalesce(p_prompt,''))) not between 1 and 500 then raise exception 'Round prompt must be 1–500 characters'; end if;
 if p_duration_seconds not between 10 and 3600 then raise exception 'Round duration must be 10–3600 seconds'; end if;
 if p_judge_player_id is not null and not exists(select 1 from public.players p where p.id=p_judge_player_id and p.room_id=v_room_id and p.is_active) then raise exception 'Judge must be an active player in this room'; end if;
 select coalesce(max(rd.round_number),0)+1 into v_round_number from public.rounds rd where rd.game_session_id=p_game_session_id;
 insert into public.rounds(game_session_id,round_number,opens_at,closes_at,prompt,judge_player_id,game_data) values(p_game_session_id,v_round_number,now(),now()+make_interval(secs=>p_duration_seconds),btrim(p_prompt),p_judge_player_id,'{}'::jsonb) returning id into v_round_id;
 if jsonb_typeof(coalesce(p_assignments,'{}'::jsonb))='object' then insert into public.private_assignments(round_id,player_user_id,payload) select v_round_id,p.user_id,a.value from jsonb_each(coalesce(p_assignments,'{}'::jsonb)) a join public.players p on p.id::text=a.key and p.room_id=v_room_id and p.is_active; end if;
 return v_round_id;
end; $$;

create or replace function public.submit_game_card(p_round_id uuid,p_content text)
returns uuid language plpgsql security definer set search_path=public as $$
declare v_room_id uuid; v_judge_id uuid; v_player_id uuid; v_submission_id uuid; v_closes_at timestamptz; v_status text;
begin
 select gs.room_id,rd.judge_player_id,rd.closes_at,rd.status into v_room_id,v_judge_id,v_closes_at,v_status from public.rounds rd join public.game_sessions gs on gs.id=rd.game_session_id where rd.id=p_round_id;
 if v_room_id is null or not public.is_room_member(v_room_id) then raise exception 'Room membership required'; end if;
 if v_status<>'open' or v_closes_at<=now() then raise exception 'Submissions are closed'; end if;
 select p.id into v_player_id from public.players p where p.room_id=v_room_id and p.user_id=auth.uid() and p.is_active;
 if v_player_id is null then raise exception 'Active player membership required'; end if;
 if v_player_id=v_judge_id then raise exception 'The judge cannot submit a card'; end if;
 if char_length(btrim(coalesce(p_content,''))) not between 1 and 240 then raise exception 'Card must be 1–240 characters'; end if;
 insert into public.game_submissions(round_id,player_id,content) values(p_round_id,v_player_id,btrim(p_content)) returning id into v_submission_id; return v_submission_id;
exception when unique_violation then raise exception 'You already submitted a card this round'; end; $$;

create or replace function public.get_judge_submissions(p_round_id uuid)
returns jsonb language plpgsql security definer set search_path=public as $$
declare v_judge_id uuid; v_room_id uuid; v_current_player uuid; v_result jsonb;
begin
 select gs.room_id,rd.judge_player_id into v_room_id,v_judge_id from public.rounds rd join public.game_sessions gs on gs.id=rd.game_session_id where rd.id=p_round_id;
 if v_room_id is null then raise exception 'Round not found'; end if;
 select p.id into v_current_player from public.players p where p.room_id=v_room_id and p.user_id=auth.uid() and p.is_active;
 if v_current_player is null or v_current_player<>v_judge_id then raise exception 'Only the round judge can view submissions'; end if;
 select coalesce(jsonb_agg(jsonb_build_object('id',s.id,'content',s.content) order by s.created_at),'[]'::jsonb) into v_result from public.game_submissions s where s.round_id=p_round_id; return v_result;
end; $$;

create or replace function public.choose_game_winner(p_round_id uuid,p_submission_id uuid)
returns uuid language plpgsql security definer set search_path=public as $$
declare v_room_id uuid; v_session_id uuid; v_judge_id uuid; v_winner_id uuid; v_current_player uuid;
begin
 select gs.room_id,gs.id,rd.judge_player_id into v_room_id,v_session_id,v_judge_id from public.rounds rd join public.game_sessions gs on gs.id=rd.game_session_id where rd.id=p_round_id and rd.status='open' for update of rd;
 if v_room_id is null then raise exception 'Open round not found'; end if;
 select p.id into v_current_player from public.players p where p.room_id=v_room_id and p.user_id=auth.uid() and p.is_active;
 if v_current_player is null or v_current_player<>v_judge_id then raise exception 'Only the judge can choose the winner'; end if;
 select s.player_id into v_winner_id from public.game_submissions s where s.id=p_submission_id and s.round_id=p_round_id;
 if v_winner_id is null then raise exception 'Submission not found'; end if;
 update public.rounds set status='closed',winner_player_id=v_winner_id,results=jsonb_build_object('winner_player_id',v_winner_id,'winning_submission_id',p_submission_id) where id=p_round_id;
 insert into public.game_scores(game_session_id,player_id,points) values(v_session_id,v_winner_id,1) on conflict(game_session_id,player_id) do update set points=public.game_scores.points+1,updated_at=now(); return v_winner_id;
end; $$;

revoke all on function public.start_round(uuid,text,integer,uuid,jsonb) from public;
revoke all on function public.submit_game_card(uuid,text) from public;
revoke all on function public.get_judge_submissions(uuid) from public;
revoke all on function public.choose_game_winner(uuid,uuid) from public;
grant execute on function public.start_round(uuid,text,integer,uuid,jsonb) to authenticated;
grant execute on function public.submit_game_card(uuid,text) to authenticated;
grant execute on function public.get_judge_submissions(uuid) to authenticated;
grant execute on function public.choose_game_winner(uuid,uuid) to authenticated;
