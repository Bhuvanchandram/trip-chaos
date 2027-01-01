# Architecture

## Product constraints

- Rooms support 4–6 active players.
- Guests identify themselves with a nickname; no account or email is required.
- The room creator is the host and owns game/round controls.
- Voting is anonymous to both players and host.
- Mixed content is supported through room-level content categories and a skip/report mechanism.
- The client is a static React PWA. GitHub Pages is not an application server.

## Runtime architecture

```text
Mobile browsers / PWA
        |
        | HTTPS
        v
React + TypeScript + Vite (GitHub Pages)
        |
        | Supabase JS (anon key only)
        v
Supabase Auth (anonymous guest sessions)
  |       |            |
  v       v            v
Postgres Realtime   Edge Functions
  |       |            |
  +-------+------------+
          |
   RLS-protected game state
```

### Identity and room access

Use Supabase anonymous sign-in to establish a per-device guest identity. The player enters a nickname; nickname is display metadata, not an authentication credential. A room membership token must be scoped to a room and player. Do not trust a client-provided player ID or host flag.

### Host authority

Only the room's authenticated host identity can start/end a game, open/close a round, change room settings, or transfer host authority. Host authority is checked in database functions/Edge Functions, never solely in React state.

### Anonymous voting

Do not expose raw vote rows through client-readable tables or Realtime. Accept votes through an Edge Function or tightly scoped Postgres RPC that verifies room membership, open round, eligible target and one ballot per voter. Keep voter-to-ballot linkage inaccessible to clients. After the deadline or host close action, publish only aggregated counts and outcome. Do not send raw vote rows to host clients.

### Realtime

Subscribe only to room-safe events and public game state. Private assignments (Undercover word, secret mission) are fetched through an authorization-checked function for the assigned player. Avoid broadcasting private payloads through a shared room channel.

### Reconnection

Persist a non-secret room/player resume token in session storage, validate it server-side on reconnect, and rehydrate the current room/round. Use server timestamps for deadlines and idempotency keys for submissions.

## Frontend modules

- `features/rooms`: create/join/lobby and room presence
- `features/games`: game registry and per-game UI
- `features/voting`: ballot submission and aggregate reveal
- `features/scoring`: score history and leaderboard
- `services/supabase`: client and typed API wrappers
- `components`: shared UI primitives

## Security baseline

- Never ship service-role credentials to the browser.
- Enable RLS on every exposed table.
- Enforce room capacity, host authorization, voting eligibility and idempotency server-side.
- Rate-limit room creation/join attempts.
- Use expiring rooms and clean up abandoned guest identities.
- Mixed content categories must have clear descriptions and opt-out/skip controls.
