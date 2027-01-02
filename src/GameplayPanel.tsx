import { useCallback, useEffect, useMemo, useState } from 'react';
import { Check, LockKeyhole, RefreshCw, Send, Sparkles, Trophy } from 'lucide-react';
import { promptDeck, missionDeck, whiteCardDeck } from './gamePrompts';
import {
  chooseCardWinner, closeVotingRound, completeMission, finishGame, getMyAssignment, loadJudgeSubmissions,
  loadLatestRound, loadScores, openGameRound, submitCard, voteForPlayer,
  type CardSubmission, type LiveRound,
} from './services/gameplay';
import { supabase } from './lib/supabase';

interface Player { id: string; nickname: string; host?: boolean }
interface Props {
  gameSessionId: string;
  gameKey: string;
  players: Player[];
  currentPlayerId: string;
  isHost: boolean;
  onFinish: () => void;
}

export default function GameplayPanel({ gameSessionId, gameKey, players, currentPlayerId, isHost, onFinish }: Props) {
  const [round, setRound] = useState<LiveRound | null>(null);
  const [assignment, setAssignment] = useState<Record<string, unknown> | null>(null);
  const [submissions, setSubmissions] = useState<CardSubmission[]>([]);
  const [scores, setScores] = useState<Array<{ player_id: string; points: number }>>([]);
  const [busy, setBusy] = useState(false);
  const [notice, setNotice] = useState('');
  const [voted, setVoted] = useState(false);
  const [submitted, setSubmitted] = useState(false);
  const isCards = gameKey === 'cards-against-humanity';
  const isJudge = Boolean(round?.judge_player_id && round.judge_player_id === currentPlayerId);

  const refresh = useCallback(async () => {
    try {
      const latest = await loadLatestRound(gameSessionId);
      setRound(latest);
      if (latest) {
        const [privateAssignment, latestScores] = await Promise.all([
          getMyAssignment(latest.id),
          loadScores(gameSessionId),
        ]);
        setAssignment(privateAssignment);
        setScores(latestScores);
        if (isCards && latest.judge_player_id === currentPlayerId && latest.status === 'open') {
          setSubmissions(await loadJudgeSubmissions(latest.id));
        } else {
          setSubmissions([]);
        }
      } else {
        setAssignment(null);
        setScores(await loadScores(gameSessionId));
      }
    } catch (error) {
      setNotice(error instanceof Error ? error.message : 'Could not load the current round.');
    }
  }, [gameSessionId, isCards, currentPlayerId]);

  useEffect(() => { void refresh(); }, [refresh]);

  useEffect(() => {
    setVoted(false);
    setSubmitted(false);
  }, [round?.id]);

  useEffect(() => {
    const client = supabase;
    if (!client) return;
    const channel = client.channel(`round-updates-${gameSessionId}`)
      .on('postgres_changes', { event: '*', schema: 'public', table: 'rounds' }, (payload) => {
        const changed = payload.new as { game_session_id?: string };
        if (changed.game_session_id === gameSessionId) void refresh();
      })
      .subscribe();
    return () => { void client.removeChannel(channel); };
  }, [gameSessionId, refresh]);

  const startRound = async () => {
    setBusy(true); setNotice('');
    try {
      const deck = promptDeck[gameKey] ?? promptDeck['most-likely'];
      const prompt = deck[Math.floor(Math.random() * deck.length)];
      const judge = isCards ? players[(round?.round_number ?? 0) % players.length]?.id ?? null : null;
      const assignments: Record<string, unknown> = {};
      if (gameKey === 'undercover' && players.length > 1) {
        const outsider = Math.floor(Math.random() * players.length);
        players.forEach((player, index) => {
          assignments[player.id] = { role: index === outsider ? 'undercover' : 'crew', secret: index === outsider ? 'sunset' : 'sunrise' };
        });
      }
      if (gameKey === 'secret-mission') {
        players.forEach((player, index) => {
          assignments[player.id] = { mission: missionDeck[(index + (round?.round_number ?? 0)) % missionDeck.length] };
        });
      }
      if (isCards) {
        players.forEach((player) => {
          const shuffled = [...whiteCardDeck].sort(() => Math.random() - 0.5);
          assignments[player.id] = { hand: shuffled.slice(0, 5) };
        });
      }
      await openGameRound(gameSessionId, prompt, judge, assignments);
      await refresh();
    } catch (error) {
      setNotice(error instanceof Error ? error.message : 'Could not open the round.');
    } finally { setBusy(false); }
  };

  const castVote = async (targetId: string) => {
    if (!round) return;
    setBusy(true); setNotice('');
    try { await voteForPlayer(round.id, targetId); setVoted(true); setNotice('Your vote is in. It stays anonymous.'); }
    catch (error) { setNotice(error instanceof Error ? error.message : 'Vote could not be submitted.'); }
    finally { setBusy(false); }
  };

  const sendCard = async (content: string) => {
    if (!round) return;
    setBusy(true); setNotice('');
    try { await submitCard(round.id, content); setSubmitted(true); setNotice('Card submitted anonymously.'); }
    catch (error) { setNotice(error instanceof Error ? error.message : 'Card could not be submitted.'); }
    finally { setBusy(false); }
  };

  const pickWinner = async (submissionId: string) => {
    if (!round) return;
    setBusy(true); setNotice('');
    try { await chooseCardWinner(round.id, submissionId); await refresh(); setNotice('Winner selected. One point awarded.'); }
    catch (error) { setNotice(error instanceof Error ? error.message : 'Could not select the winner.'); }
    finally { setBusy(false); }
  };

  const endGame = async () => {
    if (!window.confirm('Finish this game for everyone?')) return;
    setBusy(true); setNotice('');
    try { await finishGame(gameSessionId); onFinish(); }
    catch (error) { setNotice(error instanceof Error ? error.message : 'Could not finish the game.'); }
    finally { setBusy(false); }
  };

  const markMissionComplete = async () => {
    if (!round) return;
    setBusy(true); setNotice('');
    try { await completeMission(round.id); await refresh(); setNotice('Mission marked complete.'); }
    catch (error) { setNotice(error instanceof Error ? error.message : 'Could not complete the mission.'); }
    finally { setBusy(false); }
  };

  const closeRound = async () => {
    if (!round) return;
    setBusy(true); setNotice('');
    try { await closeVotingRound(round.id); await refresh(); setNotice('Voting is closed.'); }
    catch (error) { setNotice(error instanceof Error ? error.message : 'Could not close voting.'); }
    finally { setBusy(false); }
  };

  const hand = useMemo(() => Array.isArray(assignment?.hand) ? assignment.hand.filter((item): item is string => typeof item === 'string') : [], [assignment]);
  const playerName = (id: string) => players.find((player) => player.id === id)?.nickname ?? 'Player';

  return (
    <section className="gameplay-panel">
      <div className="gameplay-topline"><span><Sparkles size={14} /> LIVE ROUND</span><button type="button" className="icon-button" onClick={() => void refresh()} aria-label="Refresh game"><RefreshCw size={15} /></button></div>
      {round ? (
        <>
          <div className="round-meta"><span>ROUND {round.round_number}</span><span className={round.status === 'open' ? 'round-open' : 'round-closed'}>{round.status.toUpperCase()}</span></div>
          <h3 className="round-prompt">{round.prompt}</h3>
          {assignment?.role && <div className="private-role"><LockKeyholeIcon /> Your secret role: <b>{String(assignment.role)}</b> · word: <b>{String(assignment.secret)}</b></div>}
          {assignment?.mission && <div className="private-role"><LockKeyholeIcon /> Your secret mission: <b>{String(assignment.mission)}</b></div>}
          {assignment?.mission && round.status === 'open' && <button className="button button-secondary full-width" disabled={busy || assignment.completed === true} onClick={() => void markMissionComplete()}>{assignment.completed === true ? 'Mission completed ✓' : 'Mark mission complete'}</button>}
          {isCards && round.status === 'open' && (
            isJudge ? (
              <div className="submission-area">
                <p className="gameplay-help">You are the judge. Choose the funniest anonymous card.</p>
                <button className="button button-secondary" onClick={() => void refresh()}><RefreshCw size={14} /> Refresh submissions</button>
                {submissions.length ? submissions.map((submission) => (
                  <button className="submission-card" key={submission.id} disabled={busy} onClick={() => void pickWinner(submission.id)}>{submission.content}<span>Choose winner <Trophy size={13} /></span></button>
                )) : <p className="gameplay-help">Waiting for cards. Refresh when players have submitted.</p>}
              </div>
            ) : (
              <div className="card-hand">
                <p className="gameplay-help">Choose one card to complete the prompt. Your identity stays hidden from the judge.</p>
                {submitted ? <div className="private-role"><Check size={16} /> Card submitted. Wait for the judge.</div> : hand.map((card) => (
                  <button className="hand-card" key={card} disabled={busy} onClick={() => void sendCard(card)}>{card}<Send size={14} /></button>
                ))}
              </div>
            )
          )}
          {!isCards && round.status === 'open' && gameKey !== 'secret-mission' && (
            <div className="vote-area">
              <p className="gameplay-help">{gameKey === 'undercover' ? 'Discuss clues, then vote for the suspected undercover player.' : 'Cast one anonymous vote. You cannot vote for yourself.'}</p>
              {voted ? <div className="private-role"><Check size={16} /> Vote submitted. The host will close the round.</div> : players.filter((player) => player.id !== currentPlayerId).map((player) => (
                <button className="vote-player" key={player.id} disabled={busy} onClick={() => void castVote(player.id)}><span>{player.nickname}</span><span>VOTE <Send size={13} /></span></button>
              ))}
            </div>
          )}
          {round.status === 'closed' && <div className="private-role"><Check size={16} /> Round complete. {round.winner_player_id ? `${playerName(round.winner_player_id)} earned the point.` : 'The host can open the next round.'}</div>}
          {isHost && round.status === 'open' && !isCards && <button className="button button-secondary full-width" disabled={busy} onClick={() => void closeRound()}>Close voting</button>}
        </>
      ) : (
        <div className="empty-round">
          <h3>Ready to play?</h3>
          <p>The host opens a round. Everyone gets the same prompt, with private roles or missions where needed.</p>
          {isHost && <button className="button button-primary full-width" disabled={busy || players.length === 0} onClick={() => void startRound()}>{busy ? 'Opening…' : 'Open first round'} <Send size={15} /></button>}
          {!isHost && <p className="gameplay-help">Waiting for the host to open the first round.</p>}
        </div>
      )}
      {round?.status === 'closed' && isHost && <button className="button button-primary full-width" disabled={busy} onClick={() => void startRound()}>Start next round <Send size={15} /></button>}
      {isHost && <button className="button button-secondary full-width" disabled={busy} onClick={() => void endGame()}>Finish game for everyone</button>}
      {scores.length > 0 && <div className="scoreboard"><div className="scoreboard-title"><Trophy size={15} /> SCOREBOARD</div>{scores.map((score) => <div className="score-row" key={score.player_id}><span>{playerName(score.player_id)}</span><b>{score.points}</b></div>)}</div>}
      {notice && <p className="notice" role="status">{notice}</p>}
    </section>
  );
}

function LockKeyholeIcon() {
  return <LockKeyhole size={15} />;
}
