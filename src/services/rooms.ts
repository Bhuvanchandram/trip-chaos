import { isSupabaseConfigured, supabase } from '../lib/supabase';

export interface RoomPlayer {
  id: string;
  nickname: string;
  host?: boolean;
}

export interface RoomAccess {
  roomId: string;
  playerId: string;
  roomCode: string;
  players: RoomPlayer[];
  hostPlayerId: string;
}

interface RoomRpcRow {
  room_id: string;
  player_id: string;
  room_code: string;
  host_player_id: string;
}

async function requireGuestSession() {
  if (!isSupabaseConfigured || !supabase) {
    throw new Error('Live rooms are not configured yet. Add the Supabase URL and anon key to the deployment environment.');
  }

  const { data: sessionData, error: sessionError } = await supabase.auth.getSession();
  if (sessionError) throw sessionError;

  if (!sessionData.session) {
    const { error } = await supabase.auth.signInAnonymously();
    if (error) throw new Error(`Guest sign-in failed: ${error.message}`);
  }

  return supabase;
}

async function loadPlayers(client: NonNullable<typeof supabase>, roomId: string, hostPlayerId: string) {
  const { data, error } = await client
    .from('players')
    .select('id,nickname')
    .eq('room_id', roomId)
    .eq('is_active', true)
    .order('joined_at', { ascending: true });

  if (error) throw new Error(`Could not load room players: ${error.message}`);

  return (data ?? []).map((player) => ({
    id: player.id,
    nickname: player.nickname,
    host: player.id === hostPlayerId,
  }));
}

async function parseRoomResult(
  client: NonNullable<typeof supabase>,
  data: RoomRpcRow[] | null,
): Promise<RoomAccess> {
  const row = data?.[0];
  if (!row) throw new Error('The server did not return room details.');

  const players = await loadPlayers(client, row.room_id, row.host_player_id);
  return {
    roomId: row.room_id,
    playerId: row.player_id,
    roomCode: row.room_code,
    players,
    hostPlayerId: row.host_player_id,
  };
}

export async function createRoom(nickname: string, roomName: string, contentMode = 'mixed') {
  const client = await requireGuestSession();
  const { data, error } = await client.rpc('create_room', {
    p_nickname: nickname.trim(),
    p_room_name: roomName.trim(),
    p_content_mode: contentMode,
  });

  if (error) throw new Error(error.message);
  return parseRoomResult(client, data as RoomRpcRow[] | null);
}

export async function joinRoom(roomCode: string, nickname: string) {
  const client = await requireGuestSession();
  const { data, error } = await client.rpc('join_room', {
    p_room_code: roomCode.trim(),
    p_nickname: nickname.trim(),
  });

  if (error) throw new Error(error.message);
  return parseRoomResult(client, data as RoomRpcRow[] | null);
}

export async function refreshRoomPlayers(roomId: string, hostPlayerId: string) {
  const client = await requireGuestSession();
  return loadPlayers(client, roomId, hostPlayerId);
}


export async function startGame(roomId: string, gameKey: string): Promise<string> {
  const client = await requireGuestSession();
  const { data, error } = await client.rpc('start_game', {
    p_room_id: roomId,
    p_game_key: gameKey,
  });

  if (error) throw new Error(error.message);
  if (typeof data !== 'string') throw new Error('The server did not return a game session.');
  return data;
}
