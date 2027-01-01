# TRIP CHAOS

**One trip. Six friends. Unlimited chaos.**

A phone-first multiplayer party-game platform for groups of 4–6. Players join a private room with a nickname; the host controls game selection and round progression. Voting is anonymous, and content can be filtered by room.

## Product decisions (v1)

- 4–6 players per room
- Nickname-only guest identity; no email or password required
- One host controls game selection and round progression
- Anonymous voting; raw ballots are not readable by room clients
- Mixed content with family and spicy modes
- React + TypeScript + Vite frontend
- Supabase Auth, Postgres, RLS and Realtime backend
- GitHub Pages hosting

## Current implementation

- Responsive dark-neon landing page and six-game catalogue
- Create/join room UI wired to Supabase RPCs
- Anonymous guest sign-in flow
- Room membership and six-player capacity enforced in SQL
- Realtime room roster refresh
- Host-only game start and round-control RPC foundation
- Raw vote table has no client read policy; vote submission is one-per-player and close-round returns aggregate counts

The SQL migration is prepared but has **not yet been applied to a live Supabase project**. Live room functionality requires the setup steps below.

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

GitHub Pages is configured to deploy using GitHub Actions. The deployment workflow builds `dist/` from `main`. Add repository Actions variables `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY` before expecting live rooms to work.

## Architecture and plan

- [Architecture](docs/architecture.md)
- [Supabase setup](docs/supabase-setup.md)
- [Roadmap](docs/roadmap.md)

## License

No license has been selected yet. Until one is added, standard copyright restrictions apply.
