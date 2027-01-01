import { useEffect, useState } from 'react';
import { ArrowRight, ArrowUpRight, Check, ChevronRight, Compass, Crown, Gamepad2, LockKeyhole, Plus, Shield, Sparkles, Users, X } from 'lucide-react';
import { games } from './gameCatalog';
import { createRoom as createLiveRoom, joinRoom as joinLiveRoom } from './services/rooms';
import { isSupabaseConfigured, supabase } from './lib/supabase';
import { refreshRoomPlayers } from './services/rooms';

type View = 'home' | 'create' | 'join' | 'lobby';
type Player = { id: string; nickname: string; host?: boolean };

const initials = (name: string) => name.trim().slice(0, 2).toUpperCase();

export default function App() {
  const [view, setView] = useState<View>('home');
  const [nickname, setNickname] = useState('');
  const [roomCode, setRoomCode] = useState('');
  const [roomName, setRoomName] = useState('The usual suspects');
  const [players, setPlayers] = useState<Player[]>([]);
  const [notice, setNotice] = useState('');
  const [busy, setBusy] = useState(false);
  const [roomId, setRoomId] = useState<string | null>(null);
  const [hostPlayerId, setHostPlayerId] = useState<string | null>(null);

  const createRoom = async () => {
    if (!nickname.trim()) return setNotice('Add a nickname first.');
    setBusy(true);
    setNotice('');
    try {
      const room = await createLiveRoom(nickname, roomName);
      setPlayers(room.players);
      setRoomCode(room.roomCode);
      setRoomId(room.roomId);
      setHostPlayerId(room.hostPlayerId);
      setView('lobby');
    } catch (error) {
      setNotice(error instanceof Error ? error.message : 'Could not create the room. Try again.');
    } finally {
      setBusy(false);
    }
  };

  const joinRoom = async () => {
    if (!nickname.trim() || roomCode.trim().length !== 4) return setNotice('Enter a nickname and a 4-digit room code.');
    setBusy(true);
    setNotice('');
    try {
      const room = await joinLiveRoom(roomCode, nickname);
      setPlayers(room.players);
      setRoomCode(room.roomCode);
      setRoomId(room.roomId);
      setHostPlayerId(room.hostPlayerId);
      setView('lobby');
    } catch (error) {
      setNotice(error instanceof Error ? error.message : 'Could not join the room. Check the code and try again.');
    } finally {
      setBusy(false);
    }
  };

  const closeDialog = () => { setView('home'); setNotice(''); setRoomId(null); setHostPlayerId(null); };
  useEffect(() => {
    const client = supabase;
    if (!roomId || !hostPlayerId || !client) return;

    const channel = client
      .channel(`room-players-${roomId}`)
      .on('postgres_changes', {
        event: '*',
        schema: 'public',
        table: 'players',
        filter: `room_id=eq.${roomId}`,
      }, () => {
        void refreshRoomPlayers(roomId, hostPlayerId)
          .then(setPlayers)
          .catch(() => setNotice('Could not refresh the player list. Check your connection.'));
      })
      .subscribe();

    return () => {
      void client.removeChannel(channel);
    };
  }, [roomId, hostPlayerId]);


  return (
    <main className="app-shell">
      <header className="topbar">
        <a className="brand" href="#home" onClick={(event) => { event.preventDefault(); setView('home'); }}>
          <span className="brand-mark"><Gamepad2 size={20} strokeWidth={2.5} /></span>
          <span>TRIP<span className="brand-light">CHAOS</span><i>.</i></span>
        </a>
        <div className="topbar-right"><span className="online-dot" /> THE CREW GAME</div>
      </header>

      {view === 'home' && (
        <>
          <section className="hero">
            <div className="hero-copy">
              <div className="eyebrow"><Sparkles size={14} /> YOUR GROUP CHAT, BUT UNHINGED</div>
              <h1>One trip.<br /><span>Six friends.</span><br />Zero chill.</h1>
              <p className="hero-subtitle">The party game for the people who know a little too much about each other.</p>
              <div className="hero-actions">
                <button className="button button-primary" onClick={() => { setView('create'); setNotice(''); }}>Create a room <ArrowUpRight size={17} /></button>
                <button className="button button-secondary" onClick={() => { setView('join'); setNotice(''); }}>Join a room <ArrowRight size={17} /></button>
              </div>
              <div className="hero-meta"><span><Users size={15} /> 4–6 players</span><span><LockKeyhole size={14} /> Private rooms</span><span><Shield size={14} /> Anonymous votes</span></div>
            </div>
            <div className="hero-art" aria-label="Trip Chaos game artwork">
              <div className="art-orbit orbit-one" /><div className="art-orbit orbit-two" />
              <div className="art-card card-back"><span>WHO DID IT?</span><b>🤨</b><small>NO SNITCHING</small></div>
              <div className="art-card card-front"><span>CHAOS<br />MODE</span><b>✳</b><small>ACT NATURAL.</small></div>
              <div className="art-sticker sticker-top">THE<br />USUALS</div>
              <div className="art-sticker sticker-bottom">100%<br />SUS</div>
              <div className="art-spark spark-a">✦</div><div className="art-spark spark-b">✳</div>
            </div>
          </section>

          <section className="games-section">
            <div className="section-heading"><div><div className="eyebrow">PICK YOUR POISON</div><h2>Six ways to cause <em>trouble.</em></h2></div><span className="section-count">THE STARTER PACK / 06</span></div>
            <div className="game-grid">
              {games.map((game) => (
                <article className={`game-card accent-${game.accent}`} key={game.id}>
                  <div className="game-card-top"><span className="game-number">{game.number} / GAME</span><span className="game-symbol">{game.id === 'undercover' ? '◉' : game.id === 'most-likely' ? '↗' : game.id === 'truth-chaos' ? '✳' : game.id === 'friends-fight' ? '⚡' : game.id === 'secret-mission' ? '⌁' : '◎'}</span></div>
                  <h3>{game.title}</h3><p>{game.description}</p>
                  <div className="game-card-bottom"><span>{game.duration}</span><span>{game.players} PLAYERS</span></div>
                </article>
              ))}
            </div>
          </section>
          <section className="how-strip"><div className="eyebrow">NO APP STORE. NO DRAMA.</div><div className="how-steps"><div><b>01</b><span>Create a room</span></div><ChevronRight /><div><b>02</b><span>Share the code</span></div><ChevronRight /><div><b>03</b><span>Cause chaos</span></div></div></section>
        </>
      )}

      {(view === 'create' || view === 'join') && (
        <section className="dialog-wrap">
          <div className="dialog">
            <button className="icon-button dialog-close" onClick={closeDialog} aria-label="Close"><X size={19} /></button>
            <div className="eyebrow">{view === 'create' ? 'YOU’RE THE BOSS' : 'YOUR CREW IS WAITING'}</div>
            <h2>{view === 'create' ? 'Start the chaos.' : 'Got a room code?'}</h2>
            <p>{view === 'create' ? 'Give yourself a name. You’ll be the host.' : 'Drop your nickname and the four-digit code.'}</p>
            <label htmlFor="nickname">YOUR NICKNAME</label>
            <input id="nickname" maxLength={18} placeholder="e.g. Captain Late" value={nickname} onChange={(event) => setNickname(event.target.value)} autoComplete="nickname" />
            {view === 'create' && <><label htmlFor="room-name">ROOM NAME</label><input id="room-name" maxLength={32} value={roomName} onChange={(event) => setRoomName(event.target.value)} /></>}
            {view === 'join' && <><label htmlFor="room-code">ROOM CODE</label><input id="room-code" inputMode="numeric" maxLength={4} placeholder="0000" value={roomCode} onChange={(event) => setRoomCode(event.target.value.replace(/\D/g, '').slice(0, 4))} /></>}
            {!isSupabaseConfigured && <p className="notice" role="status">Live rooms need Supabase setup. Add the project URL and anon key to the environment before creating or joining.</p>}
            {notice && <p className="notice" role="status">{notice}</p>}
            <button className="button button-primary dialog-submit" onClick={view === 'create' ? createRoom : joinRoom} disabled={busy}>{busy ? 'Connecting…' : view === 'create' ? 'Create private room' : 'Find my crew'} <ArrowRight size={17} /></button>
            <button className="text-button" onClick={() => { setView(view === 'create' ? 'join' : 'create'); setNotice(''); }}>{view === 'create' ? 'Already have a code? Join instead' : 'Need a room? Create one'}</button>
          </div>
        </section>
      )}

      {view === 'lobby' && (
        <section className="dialog-wrap">
          <div className="dialog lobby-dialog">
            <div className="eyebrow"><span className="online-dot" /> ROOM CREATED</div>
            <h2>{roomName || 'The crew'}.</h2>
            <p>Send this code to your people. The room is yours.</p>
            <div className="room-code"><span>{roomCode}</span><button className="icon-button" aria-label="Copy room code" onClick={() => void navigator.clipboard?.writeText(roomCode)}><Plus size={18} /></button></div>
            <div className="lobby-player-heading"><span>THE LINEUP</span><span>{players.length} / 6 PLAYERS</span></div>
            <div className="player-list">{players.map((player) => <div className="player-row" key={player.id}><span className="player-avatar">{initials(player.nickname)}</span><b>{player.nickname}</b>{player.host && <span className="host-label"><Crown size={12} /> HOST</span>}<Check size={16} className="player-ready" /></div>)}</div>
            <div className="lobby-note"><LockKeyhole size={15} /> Nicknames only. Votes stay anonymous.</div>
            {notice && <p className="notice" role="status">{notice}</p>}
            <button className="button button-primary dialog-submit" onClick={() => setNotice(roomId ? 'Game controls will be enabled in the next multiplayer milestone.' : 'Room session is unavailable.')}>Start the games <ArrowRight size={17} /></button>
            <button className="text-button" onClick={closeDialog}>Back to home</button>
          </div>
        </section>
      )}

      <footer className="footer"><span>TRIP CHAOS<i>.</i> <small>MADE FOR THE GROUP CHAT IRL.</small></span><span>NO SNITCHING. JUST VIBES. <Compass size={14} /></span></footer>
    </main>
  );
}
