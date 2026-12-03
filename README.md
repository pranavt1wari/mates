<<<<<<< HEAD
=======
## MATES Originals update

Taste Wrapped, playful music-taste statuses, Replay Capsules, and The Plot Twist blind conversation game are now included. No music-service linking is needed. See [feature guide](docs/TASTE_WRAPPED_AND_PLOT_TWIST.md) for where to find them and how to run the updated ZIP.

>>>>>>> f0b5a70 (Mateswrap hosted demo)
# MATES

A cross-domain taste-matching app: match people on **music + movies + books**,
and give them a concrete reason to start a conversation.

<<<<<<< HEAD
**Status: proposal complete.** Every component from the UCS503P proposal is built
and working end to end — see [PROPOSAL_COVERAGE.md](PROPOSAL_COVERAGE.md) for the
clause-by-clause mapping.
=======
**Status: local development prototype.** See [implementation status](docs/IMPLEMENTATION_STATUS.md) for tested capabilities, validation limits, and remaining roadmap work.

## Quick local presentation

On your own computer, with Node.js 22+ and Flutter (Dart >=3.13.3) installed:

```bash
bash scripts/demo.sh
```

Wait for Flutter to start serving, then open `http://localhost:8080` in a browser **on that computer**. Select Phone, enter an international number, and verify the code prefilled by the local server. No SMS is sent. Keep the terminal open. This command does not make the app accessible on an iPhone or another computer.

For a two-person demonstration, use a normal browser window and an incognito/private window with different phone numbers. Complete both profiles, select shared favourites, then send/accept a connection request or join the same room.
>>>>>>> f0b5a70 (Mateswrap hosted demo)

## Stack

| Piece | Choice | Note |
| --- | --- | --- |
| Mobile app | Flutter 3.47 / Dart 3.13 | Riverpod (state), go_router (routing), dio (HTTP), fl_chart (Taste DNA radar) |
| Backend | Node 20+, TypeScript, Fastify 5 | REST, TypeBox schemas, OpenAPI generated |
| Database | PostgreSQL | PGlite (embedded WASM Postgres) for local dev, real Postgres via `DATABASE_URL` |
| Auth | Email/phone OTP + JWT | Own implementation, no third-party auth dependency |
<<<<<<< HEAD
| Tests | vitest (server), flutter_test (app) | 38 server + 7 app |
=======
| Tests | vitest (server), flutter_test (app) | see current test output |
>>>>>>> f0b5a70 (Mateswrap hosted demo)

### Taste sources (no API keys required)

| Domain | Primary | Fallback |
| --- | --- | --- |
| Music | MusicBrainz | iTunes (MusicBrainz 503s often) |
| Movies | TMDB *(if `TMDB_API_KEY` set)* | Wikidata SPARQL |
| Books | Open Library | — |

Every domain works with zero configuration. A key only ever upgrades quality,
never unlocks a dead feature.

## Run it

Two terminals.

**Backend** — no database install required; PGlite persists to `server/.pgdata/`:

```bash
<<<<<<< HEAD
cd server && npm install && npm run seed && npm start
```

**App** — talks to `http://172.16.79.195:4000` by default:

```bash
cd app && flutter run
```

On a dev server the OTP is printed to the server log *and* prefilled in the
=======
cd code/server && npm ci && npm start
```

**App** — talks to `http://127.0.0.1:4000` by default:

```bash
cd code/app && flutter run -d web-server --web-hostname 127.0.0.1 --dart-define=WAVELENGTH_API_URL=http://127.0.0.1:4000
```

On the localhost-only dev server the OTP is printed to the server log *and* prefilled in the
>>>>>>> f0b5a70 (Mateswrap hosted demo)
app's code field, so you can complete sign-in with no SMS provider.

### Useful commands

```bash
<<<<<<< HEAD
cd server && npm test          # 59 tests: auth, compatibility, connections, drops, communities
cd server && npm run typecheck # tsc --noEmit
cd server && npm run migrate   # apply migrations
cd server && npm run openapi   # regenerate shared/openapi.json
cd app && flutter analyze      # 0 issues
cd app && flutter test         # widget + API integration tests
=======
cd code/server && npm test          # server regression suite
cd code/server && npm run typecheck # tsc --noEmit
cd code/server && npm run migrate   # apply migrations
cd code/server && npm run openapi   # regenerate shared/openapi.json
cd code/app && flutter analyze      # requires the Flutter SDK
cd code/app && flutter test         # widget + API integration tests
>>>>>>> f0b5a70 (Mateswrap hosted demo)
```

`app/test/api_integration_test.dart` exercises the real Dart client against a
running server. It skips itself when the server is down, so `flutter test`
stays green either way.

## Layout

```
app/                      Flutter app
  lib/core/               theme, router, API client
  lib/features/auth/      sign-in, OTP verify, auth state
  lib/features/onboarding/home shell (Phase 0 placeholder)
server/
  src/routes/             HTTP surface
  src/services/
    compatibility/        the matching engine - pure, isolated, unit tested
    narrative/            (Phase 2) Claude API narratives
    integrations/         (Phase 1+) spotify, tmdb, googleBooks, trakt
  src/jobs/               (Phase 2) nightly recompute, weekly recap
  src/db/migrations/      SQL schema
shared/openapi.json       app <-> server contract (generated)
```

## The compatibility engine

`server/src/services/compatibility/` is deliberately dependency-free — no DB,
no HTTP, no framework — so the algorithm can be iterated and tested on its own.

It implements the spec's scoring model:

- `0.45 × cosine` (taste *shape*) + `0.35 × weighted Jaccard` (literal shared
  favourites) + `0.20 × style alignment` (era/mood overlap)
- Shared items are weighted by **inverse popularity**, so two people who both
  love an obscure film score far higher than two who both love a blockbuster.
- Domain weights are **not** fixed at a third each: a domain counts only when
  both users have it, scaled by data depth and each user's stated priority. An
  unconnected domain can't silently drag a score toward zero.
- Every score carries the concrete items that produced it, plus divergence
  highlights — the distinctive things one person loves and the other has never
  touched — for conversation prompts.

## Decisions taken (flagged as assumptions)

1. **Flutter, not React Native.** Requested. `fl_chart`'s `RadarChart` replaces
   `victory-native` for the Taste DNA visualization.
2. **No shared TypeScript package.** The spec assumed a JS app could import
   `/shared`. Dart can't, so the contract is a generated OpenAPI document and
   the Dart models are written against it. They're hand-written for now; worth
   generating once the API surface settles.
3. **Own OTP auth rather than Supabase Auth.** Keeps the stack runnable with
   zero third-party accounts or keys. Swappable later.
4. **PGlite for local dev.** No Postgres or Docker on the dev machine; PGlite is
   real Postgres compiled to WASM, and the same SQL runs against a real server.
5. **Pairs stored canonically ordered** (`user_a_id < user_b_id`, enforced by
   CHECK constraints) so precomputed compatibility is stored once, not twice.
6. **Web target added to the Flutter project** purely so the UI can be verified
   on this machine. iOS and Android remain the product targets.

## The five tabs

| Tab | What it is |
| --- | --- |
| **Discover** | "Find My People" — compatibility-ranked cards, each naming the shared favourites behind its score. Filters for minimum match and age |
| **Drops** | Content Drops — share something from your taste, like and save others', post into a community |
| **Rooms** | Communities — 12 tag-based groups, suggested from your own taste vector with the matching tags shown |
| **Matches** | Conversations, with pending connection requests surfaced on top |
| **Taste** | Your Taste Signature across music, movies and books |

## What's built

- **Auth** — email/phone OTP, JWT, replay + brute-force protection
- **Onboarding** — name, age, city, bio, intent (dating / friends / both)
- **Taste import** — live search and add across all three domains
- **Compatibility engine** — spec section 5 in full, unit tested
- **Discovery** — draggable card stack, compatibility-ranked, intent-aware
- **Breakdown** — score ring, per-domain scores, Taste DNA radar, narrative,
  and a share/differ toggle
- **Taste DNA** — five axes derived from the data, never self-reported
- **Narrative + icebreakers** — Claude API when `ANTHROPIC_API_KEY` is set,
  otherwise a written-in-code fallback that still names real titles
- **Connections** — opt-in request/accept. A like sends a request; chat unlocks
  only when the other person accepts. A mutual like accepts instantly
- **Content Drops** — post from your taste, like/save, optional community, and a
  "you have this too" flag when a drop matches your own profile
- **Communities** — join/leave, suggestions ranked by your taste tags, member
  list and per-community drop feed
- **Chat** — threaded messages, read receipts, taste-based icebreakers, and
  demo profiles that reply instantly
- **Add a profile** — build people by hand; they join the matching pool at once
- **Appearance** — dark, light and system, persisted
- **Safety** — block, report, unmatch
- **Privacy** — per-domain visibility (full / aggregate / hidden)

## Known gaps / what's next

- **Toolchain:** iOS and Android builds aren't possible on this machine yet —
  Xcode is incomplete and the Android SDK is missing. See below.
- **Spotify OAuth** — would bring listening history and audio features, which
  the sonic-fingerprint half of the music vector is still missing.
- **Photo upload** — cards currently render a per-user gradient; the schema and
  moderation columns exist.
- **Taste Rooms, Blind Taste Mode, Collaborative Blends, Weekly Recap** —
  spec section 4, not started. Schema is in place for rooms and blends.
- **OTP delivery** is a `console.log`; no SMS/email provider is wired up.
- **Compatibility precompute job** — scores are computed per discovery request
  and cached; spec NFR 9 wants a nightly job once the user count justifies it.

### To build for real devices

```bash
sudo xcode-select --switch /Applications/Xcode.app/Contents/Developer
sudo xcodebuild -runFirstLaunch
```

…plus Android Studio for the Android SDK. Both need your password, so they
weren't run automatically.
