# MATES Originals: Taste Wrapped, Replay Capsules, and The Plot Twist

Built on the latest `mates-chat-fix.zip`, preserving the chat visibility fix and existing features. No Spotify or Apple Music account, API key, or subscription is required.

## What makes this version different

**Your taste gets the conversation started.** A conventional match score tells you that you have things in common. The Plot Twist gives two people something specific to discover, disagree about, and do together.

## Taste Wrapped

Open **Taste → Your taste has lore**.

- A bold recap card based on the music, films and books saved in MATES.
- A playful music-taste status: Married to repeat, Open relationship with genres, Situationship, Heartbreak era, or Ready for a new obsession. Select one or use Surprise me.
- A personality headline and affectionate roast based on the shape of the saved collection.
- Actual favourite counts, represented genre tags, creator counts and recent additions.
- **Save card as PNG** downloads the recap in the browser. **Copy recap** copies a text version on every platform.

The status describes music taste, not real relationship status. Suggested statuses use saved music favourites; they do not infer listening behaviour. These are rule-based editorial labels, not psychological assessments. No streaming minutes, listening streaks or global rankings are invented.

## Replay Capsules

Inside Taste Wrapped, tap **Save this era**. After adding or removing favourites, reopen Wrapped to see new obsessions and retired favourites compared with the latest capsule.

- The latest 12 snapshots are kept privately for that account.
- Tap an older capsule to view its original card.
- Use its delete button to remove it.
- Saving a new capsule establishes a new comparison baseline.
- This tracks manually saved snapshots, not streaming history or automatic year-end analytics.

## The Plot Twist — the core USP

Open **Matches → Chat → The Plot Twist**.

1. Either participant taps **Start the plot**.
2. Both participants open the game from the same conversation.
3. Each chooses three answers and taps **Lock my three picks**.
4. Neither can see the other's answers until both submit. Locked answers cannot be changed.
5. The reveal shows shared instincts, differences worth discussing, visible shared favourites and each person's wildcard.
6. A side quest turns the result into a specific conversation prompt.
7. **Use this as a chat opener** returns to chat with an editable draft. Nothing sends automatically.
8. **Start the next round** switches to the next question set. The two curated sets alternate.

This is a conversation game, not a compatibility prediction. Only active, unblocked match participants can play. Only favourites whose taste-domain visibility is Full appear in shared lore and wildcards. Hidden and Aggregate settings are respected on every read. A block disables game access for both users. Waiting screens refresh every three seconds while the app is active.

## Install on your Mac

Stop the old demo with Ctrl+C. Download `mates-wrapped.zip`, then:

```bash
unzip -o ~/Downloads/mates-wrapped.zip -d ~/Projects/mates-presentation
cd ~/Projects/mates-presentation/mates-demo
bash scripts/demo.sh
```

Open http://localhost:8080. Extracting over the same project folder retains `.pgdata` and `.env` because neither is included in this ZIP. Migration `008_taste_stories.sql` runs automatically at startup and adds new tables without replacing existing data.

## Suggested demo

Use two MATES accounts in a regular and private browser window. Add a few shared favourites and a few different ones. Show Wrapped, change the playful status, save a capsule, add another favourite and show Replay. Match the accounts, open the game on both, lock one person's answers to show the blind state, then reveal together and use the side quest as a chat opener.

## Data and implementation

All features use the existing Flutter app and Fastify/Postgres/PGlite backend. No new package dependencies are required. Saved stories and capsules are included in the account data export and removed by account deletion; game answers are scoped to the owning account in exports. Shared-favourite comparisons use existing provider keys, so differently sourced versions of the same favourite may not register as an exact overlap.

## Verification

87 backend tests and seven Flutter widget tests pass. TypeScript typechecking passes. Flutter static analysis reports no errors or warnings. Full browser/release testing remains unverified because of local disk-space and installed Flutter compiler-signature limitations.
