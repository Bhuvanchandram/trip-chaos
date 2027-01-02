# TRIP CHAOS

**One trip. Six friends. Unlimited chaos.**

A phone-first multiplayer party-game platform for groups of any size. Players join a private room with a nickname; the host controls game selection and round progression. Voting is anonymous, and content can be filtered by room.

## Product decisions (v1)

- No minimum or maximum player count per room
- Nickname-only guest identity; no email or password required
- One host controls game selection and round progression
- Anonymous voting; raw ballots are not readable by room clients
- Mixed content with family and spicy modes
- React + TypeScript + Vite frontend
- Supabase Auth, Postgres, RLS and Realtime backend
- GitHub Pages hosting

## Current implementation

- Responsive dark-neon landing page and seven-game catalogue, including Cards Against Humanity
- Create/join room UI wired to Supabase RPCs
- Anonymous guest sign-in flow
- Room membership with no player-count cap or start threshold
- Realtime room roster refresh
- Host-only game start and round-control RPC foundation
- Raw vote table has no client read policy; vote submission is one-per-player and close-round returns aggregate counts

The live Supabase project is configured for anonymous rooms and realtime lobby updates. Apply any new migrations in order when updating the backend.

## Local development

Requirements: Node.js 20.19+ or 22.12+, npm.

```bash
npm install
npm run dev
```

Quality checks:

```bash
npm run typecheck
npm run lint
npm run test
npm run build
```

Copy `.env.example` to `.env.local` and add your Supabase project URL and browser-safe anon key.

## Supabase setup

Follow [docs/supabase-setup.md](docs/supabase-setup.md). Never put a Supabase service-role key in the frontend or GitHub Actions build variables.

## Deployment

GitHub Pages is configured to deploy using GitHub Actions. The deployment workflow builds `dist/` from `main`. Repository Actions variables `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY` are configured for the live deployment.

## Architecture and plan

- [Architecture](docs/architecture.md)
- [Supabase setup](docs/supabase-setup.md)
- [Roadmap](docs/roadmap.md)

## License

No license has been selected yet. Until one is added, standard copyright restrictions apply.
