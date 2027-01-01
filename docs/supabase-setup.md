# Supabase setup

The repository now contains the initial room-engine migration and browser-side RPC client.

## 1. Create a Supabase project

Create a project in the Supabase dashboard. In **Authentication → Sign In / Providers**, enable **Anonymous Sign-Ins**. Anonymous auth is required for nickname-only guests.

## 2. Apply the migration

Run the SQL in:

`supabase/migrations/202701020001_initial_room_engine.sql`

Use the Supabase SQL editor or Supabase CLI. Review the migration before applying it to a production project.

## 3. Configure the frontend

Copy `.env.example` to `.env.local` and set:

- `VITE_SUPABASE_URL`: Project URL
- `VITE_SUPABASE_ANON_KEY`: Publishable/anon browser key

Only the browser-safe anon key belongs in Vite variables. Never add a service-role key to the frontend or GitHub Pages build.

For GitHub Pages, add the same values as repository Actions variables (or secrets if preferred), then pass them into the build step as `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY`. Vite embeds these values into the static client bundle, so they must be public anon credentials protected by RLS.

## 4. Security model

- Guest users authenticate through Supabase anonymous auth.
- Room creation and joining happen through SECURITY DEFINER RPCs.
- Room membership is checked server-side and in RLS.
- Room capacity is serialized by locking the room row during join.
- Raw ballots have RLS enabled and no client read policy.
- Vote submission is a one-vote-per-player RPC; the host receives only aggregated results from the close-round RPC.
- Private assignments are readable only by the assigned guest.

## Current limitation

The migration is prepared but has not been applied to a live Supabase project. Realtime presence, private assignment delivery, automated room expiry and end-to-end multiplayer tests require a configured project and are tracked in the roadmap.
