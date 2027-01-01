# TRIP CHAOS

**One trip. Six friends. Unlimited chaos.**

A phone-first multiplayer party-game platform for groups of 4–6. Players join a private room with a nickname; the host controls game selection and round progression. Voting is anonymous, and content is organized into family-friendly, spicy-but-safe, and custom categories.

## Product decisions (v1)

- 4–6 players per room
- Nickname-only guest identity (no account required)
- One host controls the room
- Anonymous voting with server-enforced ballot privacy
- Mixed content categories with per-room content filtering
- React + TypeScript + Vite PWA frontend
- Supabase Postgres, Realtime, RLS and Edge Functions
- GitHub Pages hosting for the static frontend

## Project status

Foundation repository created. Multiplayer functionality is not yet implemented. See [docs/architecture.md](docs/architecture.md) and [docs/roadmap.md](docs/roadmap.md).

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

Copy `.env.example` to `.env.local` when Supabase is configured. Never put a Supabase service-role key in the browser.

## Deployment

GitHub Actions builds the app and deploys `dist/` to GitHub Pages. Configure Pages to use **GitHub Actions** in repository Settings → Pages.

## License

No license has been selected yet. Until one is added, standard copyright restrictions apply.
