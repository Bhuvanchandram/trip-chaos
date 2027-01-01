-- Harden RPC privileges: anonymous users must authenticate anonymously before invoking room RPCs.
revoke all on function public.create_room(text, text, text) from anon;
revoke all on function public.join_room(text, text) from anon;
revoke all on function public.start_game(uuid, text) from anon;
revoke all on function public.open_round(uuid, integer, integer) from anon;
revoke all on function public.submit_vote(uuid, uuid) from anon;
revoke all on function public.close_round(uuid) from anon;
revoke all on function public.is_room_member(uuid) from anon;
revoke all on function public.is_room_host(uuid) from anon;

grant execute on function public.create_room(text, text, text) to authenticated;
grant execute on function public.join_room(text, text) to authenticated;
grant execute on function public.start_game(uuid, text) to authenticated;
grant execute on function public.open_round(uuid, integer, integer) to authenticated;
grant execute on function public.submit_vote(uuid, uuid) to authenticated;
grant execute on function public.close_round(uuid) to authenticated;
grant execute on function public.is_room_member(uuid) to authenticated;
grant execute on function public.is_room_host(uuid) to authenticated;

drop policy if exists private_assignments_owner_read on public.private_assignments;
create policy private_assignments_owner_read on public.private_assignments
  for select to authenticated using (player_user_id = (select auth.uid()));

create index if not exists rooms_host_user_idx on public.rooms (host_user_id);
create index if not exists players_user_id_idx on public.players (user_id);
create index if not exists game_sessions_started_by_idx on public.game_sessions (started_by);
create index if not exists private_assignments_player_user_idx on public.private_assignments (player_user_id);
create index if not exists round_votes_target_idx on public.round_votes (target_player_id);
create index if not exists round_votes_voter_idx on public.round_votes (voter_player_id);
