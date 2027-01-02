import { supabase } from '../lib/supabase';

export interface LiveRound {
  id: string;
  round_number: number;
  status: 'open' | 'closed' | 'cancelled';
  prompt: string | null;
  judge_player_id: string | null;
  closes_at: string;
  winner_player_id?: string | null;
}

export interface CardSubmission {
  id: string;
  content: string;
}

export async function loadLatestRound(gameSessionId: string): Promise<LiveRound | null> {
  if (!supabase) throw new Error('Supabase is not configured.');
  const { data, error } = await supabase
    .from('rounds')
    .select('id,round_number,status,prompt,judge_player_id,closes_at,winner_player_id')
    .eq('game_session_id', gameSessionId)
    .order('round_number', { ascending: false })
    .limit(1)
    .maybeSingle();
  if (error) throw error;
  return data as LiveRound | null;
}

export async function openGameRound(
  gameSessionId: string,
  prompt: string,
  judgePlayerId: string | null,
  assignments: Record<string, unknown> = {},
) {
  if (!supabase) throw new Error('Supabase is not configured.');
  const { data, error } = await supabase.rpc('start_round', {
    p_game_session_id: gameSessionId,
    p_prompt: prompt,
    p_duration_seconds: 900,
    p_judge_player_id: judgePlayerId,
    p_assignments: assignments,
  });
  if (error) throw error;
  return data as string;
}

export async function getMyAssignment(roundId: string) {
  if (!supabase) throw new Error('Supabase is not configured.');
  const { data, error } = await supabase
    .from('private_assignments')
    .select('payload')
    .eq('round_id', roundId)
    .maybeSingle();
  if (error) throw error;
  return data?.payload as Record<string, unknown> | null;
}

export async function voteForPlayer(roundId: string, playerId: string) {
  if (!supabase) throw new Error('Supabase is not configured.');
  const { error } = await supabase.rpc('submit_vote', {
    p_round_id: roundId,
    p_target_player_id: playerId,
  });
  if (error) throw error;
}

export async function submitCard(roundId: string, content: string) {
  if (!supabase) throw new Error('Supabase is not configured.');
  const { error } = await supabase.rpc('submit_game_card', {
    p_round_id: roundId,
    p_content: content,
  });
  if (error) throw error;
}

export async function loadJudgeSubmissions(roundId: string): Promise<CardSubmission[]> {
  if (!supabase) throw new Error('Supabase is not configured.');
  const { data, error } = await supabase.rpc('get_judge_submissions', { p_round_id: roundId });
  if (error) throw error;
  return (data ?? []) as CardSubmission[];
}

export async function chooseCardWinner(roundId: string, submissionId: string) {
  if (!supabase) throw new Error('Supabase is not configured.');
  const { error } = await supabase.rpc('choose_game_winner', {
    p_round_id: roundId,
    p_submission_id: submissionId,
  });
  if (error) throw error;
}

export async function loadScores(gameSessionId: string) {
  if (!supabase) throw new Error('Supabase is not configured.');
  const { data, error } = await supabase
    .from('game_scores')
    .select('player_id,points')
    .eq('game_session_id', gameSessionId)
    .order('points', { ascending: false });
  if (error) throw error;
  return (data ?? []) as Array<{ player_id: string; points: number }>;
}

export async function closeVotingRound(roundId: string) {
  if (!supabase) throw new Error('Supabase is not configured.');
  const { error } = await supabase.rpc('close_round', { p_round_id: roundId });
  if (error) throw error;
}

export async function completeMission(roundId: string) {
  if (!supabase) throw new Error('Supabase is not configured.');
  const { error } = await supabase.rpc('complete_secret_mission', { p_round_id: roundId });
  if (error) throw error;
}

export async function finishGame(gameSessionId: string) {
  if (!supabase) throw new Error('Supabase is not configured.');
  const { error } = await supabase.rpc('finish_game', { p_game_session_id: gameSessionId });
  if (error) throw error;
}
