# MATES implementation status

This change implements a substantial local-development release. It does **not** complete every item in the product review or establish production readiness.

## Available now

- Local phone/email registration: choose Phone, enter an international number including country code, generate the OTP on the local API, and verify it. First verification registers the account; subsequent verification signs into the same normalized identifier. No SMS/email is sent. The development code is prefilled and printed by the local server. Authentication routes reject non-loopback clients and foreign browser origins and are unavailable in production.
- Atomic OTP consumption, identifier/IP request limits, account existence checks, and revoke-all-session support.
- Shared room/direct conversation UI: newest-first pages, older history, automatic three-second foreground refresh, draft persistence scoped to account and conversation, client send identifiers for retry deduplication, safety actions, and server-side membership/block checks. This is polling, not WebSockets or background push.
- Shared recommendation queue per connection: music/film/book suggestions, notes, participant-specific tried state and reflections, and author removal.
- Member-hosted room discussions: future local-date/time scheduling converted to UTC, RSVP/cancel RSVP, host cancellation.
- Drop discussions: comments, spoiler reveal, author deletion and blocked-author checks.
- Contextual connection request notes, undo-pass, rollback on failed swipes and deterministic discovery order. Reciprocal dating preference eligibility is checked by discovery.
- Fresh-account onboarding visits basics first. Offline starter choices and custom favourites work without creating fake people. Taste selections save in one transaction. A bounded batch import API is available at `/me/taste/import`.
- Profile prompts, pinned/current favourites, discovery pause, weekly activity recap, in-app notification preference, visibility settings, blocked-account management, account export, delete account and sign out all sessions.
- Hidden taste is removed from public comparisons. Aggregate visibility exposes broad genres/eras but suppresses favourite titles and creator identifiers. These settings apply to comparisons, not explicitly published drops or freeform profile text.
- Synthetic accounts are disabled by default, optional through `DEMO_MODE=true`, and labelled in the public-user model. Public popularity statistics exclude synthetic and nonpublic favourites.
- Similarity scores renormalize over available metadata, and the compatibility screen shows how many favourites support the comparison. Evidence labels are heuristics, not calibrated probabilities.
- Default rooms are created at API startup without generating members or activity.
- CI repository paths and API contract generation are corrected. Flutter CI starts a real local backend and requires API integration tests to reach it.

## Local commands

Run from the repository root in separate terminals:

```sh
cd code/server
npm ci
npm start
```

```sh
cd code/app
flutter pub get --enforce-lockfile
flutter run -d web-server --web-hostname 127.0.0.1 --web-port 8080 --dart-define=WAVELENGTH_API_URL=http://127.0.0.1:4000
```

Use the browser on the same machine as the API. Local OTP endpoints intentionally reject remote clients, including physical phones or emulator connections that do not arrive from loopback. Do not expose the development OTP flow publicly. The API binds to `127.0.0.1` by default and applies migrations automatically. Run one server process per PGlite data directory.

Checks:

```sh
cd code/server
npm run typecheck
npm test -- --maxWorkers=2
npm run openapi
```

```sh
cd code/app
flutter analyze
flutter test --dart-define=REQUIRE_API=true
flutter build web --dart-define=WAVELENGTH_API_URL=http://127.0.0.1:4000
```

## Verified in this environment

- Backend type checking and 80 tests pass, including 14 new integration/regression tests.
- Live server smoke test: two local phone accounts, basic profiles, taste onboarding, room membership, cross-account room messages, connection acceptance, and shared recommendations.
- Every Dart source/test file parses with the Dart tree-sitter grammar.
- Flutter analysis, widget tests, web build and visual/device checks have **not run**. Flutter is absent, and the active network policy denies `storage.googleapis.com`. The required domain addition was previously saved in environment configuration; it must be applied to install the SDK. Syntax parsing does not replace Flutter validation.
- PostgreSQL-specific concurrency/load testing and production deployments have not run; API tests use PGlite.

## Remaining roadmap work

The review also proposed work that is not included in this implementation:

- Verified media uploads and moderation, richer structured profile previews, native sharing, social-provider imports and cross-provider canonical catalogue IDs.
- Real-time transport/background push, per-thread muting, delivery acknowledgments beyond successful API sends, and offline send queues surviving an app restart.
- Full moderator tooling/roles, case management, age verification, report resolution notifications and evidence retention policy.
- Measured accessibility/contrast and large-text audit, responsive visual refinement, screen-reader testing, alternate discovery layouts and additional filters.
- Saved onboarding drafts, searchable catalogue onboarding, advanced preference/rating models, calibrated confidence, ranking experiments and scalable candidate retrieval.
- Full cursor pagination for comments/events/other long feeds; comments currently return the latest 100, events the next 100.
- Private-room invitation/visibility controls, hosted recurring sessions, local cultural events and external calendar integrations.
- Analytics instrumentation, operational dashboards, background jobs, production backups/restore drills, deployment/rollback and production account delivery. Current authentication intentionally supports localhost only.
- Growth experiments, monetization, billing, blind introductions, and measured product validation with real users.

These remain explicit follow-up work; the current changes should be compiled and exercised in Flutter before expanding the client further.

## Chat visibility correction

Accepting a connection and mutual likes now open the conversation directly, including when accepting/removing the final card causes that widget to disappear. Matches and requests refresh while their screens are visible, on foreground resume, and through the refresh button. Chat resolves its participant without requiring navigation extras, and exposes labelled Recommendations, Why you matched, and Safety controls with editable starter prompts.

The API regression test verifies that a newly accepted match appears for both accounts before messages exist, and both accounts can open messages, recommendations, and participant details. A Flutter widget regression test covers accepting a request whose card disappears; it is added but unrun here because Flutter is unavailable. All 51 Dart source/test files pass syntax parsing.

## MATES Originals — December 3, 2026

Built on the latest chat-fix ZIP. Added Taste Wrapped, user-selected playful music-taste statuses, PNG/text recap export, private Replay Capsules with change comparisons, and The Plot Twist blind two-person conversation game. The game enforces active-match membership, blocking, answer locking, and current taste-domain privacy. Reveal prompts populate an editable chat draft; they never auto-send. Spotify/Apple Music linking is not included.

Validation: TypeScript typecheck and 87 backend tests pass. Four new Flutter tests cover narrow layouts, saving the playful status, blind answer locking, returning the editable opener, and rendering a PNG. Three existing Flutter chat-navigation/sign-in widget tests also pass. Flutter analysis reports no errors or warnings (informational style lints only). Full browser/release verification remains outstanding: the installed Flutter release compiler was rejected by macOS code-signature policy, and available disk space prevented a complete demo build during this session.
