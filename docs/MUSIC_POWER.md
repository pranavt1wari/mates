# Music Power update

The artist quiz now uses live catalog song titles and release relationships. Five questions, 25 seconds each. Options are shuffled; each correct answer earns 20 points. Timed-out answers earn zero. Answers are checked on the server, retries are idempotent, and a completed round is saved to the signed-in account.

Music Power is the average of the best completed score for each tested artist. It is a music-knowledge score, not listening history, listening minutes, a percentile, or an official Spotify metric. Lyrics and audio previews are not included.

Open Your taste profile → Music Power → tap a saved artist or the lightning button beside a search result. Results include answer notes and a copyable challenge. Other people's profile detail pages show earned scores; music visibility hidden suppresses the card, and aggregate visibility hides artist names. Empty profiles are not assigned invented scores.

Artist resolution uses Apple's iTunes catalog, including catalog searches to resolve duplicate artist names. Coverage varies; sparse or unavailable catalogs show a retry/unsupported message rather than fabricated trivia. No Spotify connection or new API key is required. Internet access is required to load an uncached artist.

## Restart the updated app

Stop the previous demo terminal with Ctrl+C, then:

```sh
cd /Users/pranav/Downloads/mateswrap
bash scripts/demo.sh
```

The backend applies migration 009 automatically on startup. Refresh the app after restart. Do not delete .pgdata: it contains profiles and saved scores.

## Validation

90 backend tests passed, including grading, owner checks, retry handling, expiry, account export, and hidden-profile scores. After catalog refinements the 3 focused quiz tests passed again. Flutter phone-layout/timeout/completion and profile-parsing tests passed. Flutter analysis has no errors or warnings; existing style notices remain. Live catalog generation checked for Taylor Swift and Arijit Singh.
