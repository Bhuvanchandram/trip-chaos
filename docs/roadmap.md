# Roadmap

## Foundation (current)

- [x] Public repository and project overview
- [x] React + TypeScript + Vite scaffold
- [x] Responsive landing page and game catalog
- [x] Create-room UI preview
- [x] Join-room UI preview
- [x] Typecheck, lint, unit-test and production-build scripts
- [ ] Verify clean install and CI run in GitHub Actions

## Multiplayer engine

- [x] Supabase browser client and environment validation
- [x] Anonymous guest authentication flow
- [x] Create/join room RPCs with secure room codes
- [x] Host authority and room capacity enforcement in SQL
- [ ] Presence and reconnect handling
- [x] Realtime room roster subscription

## Games

- [ ] Undercover: private word assignment, clue phase, anonymous suspect vote
- [ ] Most Likely To: anonymous nomination and aggregate reveal
- [ ] Truth or Chaos: prompt selection, skip and completion
- [ ] Friends Fight: simultaneous answers and group judging
- [ ] Secret Mission: private assignment and completion reveal
- [ ] Chaos Wheel: deterministic server-selected challenge

## Hardening and launch

- [x] Initial RLS policies and private ballot table baseline
- [x] Vote submission and aggregate-only close-round RPCs
- [ ] Full RLS and Edge Function security review
- [ ] Anonymous ballot privacy integration tests
- [ ] 4–6 player concurrency and duplicate-submit tests
- [ ] Disconnect/reconnect and stale room tests
- [ ] Mobile viewport and accessibility checks
- [ ] PWA offline shell and connection-state UX
- [ ] GitHub Pages production deployment
