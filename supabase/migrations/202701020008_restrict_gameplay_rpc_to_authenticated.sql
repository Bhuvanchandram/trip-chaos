-- Anonymous visitors must authenticate with Supabase guest auth before calling game RPCs.
revoke all on function public.start_round(uuid,text,integer,uuid,jsonb) from anon;
revoke all on function public.submit_game_card(uuid,text) from anon;
revoke all on function public.get_judge_submissions(uuid) from anon;
revoke all on function public.choose_game_winner(uuid,uuid) from anon;
revoke all on function public.complete_secret_mission(uuid) from anon;
revoke all on function public.finish_game(uuid) from anon;
grant execute on function public.start_round(uuid,text,integer,uuid,jsonb) to authenticated;
grant execute on function public.submit_game_card(uuid,text) to authenticated;
grant execute on function public.get_judge_submissions(uuid) to authenticated;
grant execute on function public.choose_game_winner(uuid,uuid) to authenticated;
grant execute on function public.complete_secret_mission(uuid) to authenticated;
grant execute on function public.finish_game(uuid) to authenticated;
