import { afterAll, beforeAll, it, expect } from "vitest";
import { createTestDb, type Db } from "../db/index.js";
import { runMigrations } from "../db/migrate.js";
import { buildApp } from "../app.js";
import { newId, orderPair } from "../lib/ids.js";
import { issueToken, requestOtp, verifyOtp } from "./auth.js";
import { conversationPage, postConversationMessage } from "./conversations.js";
import { getPairCompatibility, blockUser } from "./social.js";
import { requestConnection } from "./connections.js";
import { listStarters } from "./starters.js";
import type { FastifyInstance } from "fastify";
let db: Db,
  app: FastifyInstance,
  a: string,
  b: string,
  c: string,
  room: string,
  match: string,
  token: string;
beforeAll(async () => {
  db = await createTestDb();
  await runMigrations(db);
  app = await buildApp(db);
  await app.ready();
  a = newId();
  b = newId();
  c = newId();
  room = newId();
  match = newId();
  for (const [id, name] of [
    [a, "Ada"],
    [b, "Bo"],
    [c, "Cy"],
  ])
    await db.query(
      "INSERT INTO users(id,email,name,age,intent,taste_profile_completeness,onboarding_stage) VALUES($1,$2,$3,24,'friends',50,'complete')",
      [id, `${id}@test.local`, name],
    );
  await db.query(
    "INSERT INTO communities(id,slug,name) VALUES($1,'test-room','Test room')",
    [room],
  );
  for (const id of [a, b])
    await db.query(
      "INSERT INTO community_members(community_id,user_id) VALUES($1,$2)",
      [room, id],
    );
  await db.query(
    "INSERT INTO matches(id,user_a_id,user_b_id) VALUES($1,$2,$3)",
    [match, ...orderPair(a, b)],
  );
  token = await issueToken(a);
});
afterAll(async () => {
  await app.close();
  await db.close();
});
const auth = () => ({ authorization: `Bearer ${token}` });
it("registers and signs back into the same normalized phone account", async () => {
  const first = await app.inject({
    method: "POST",
    url: "/auth/request-otp",
    payload: { identifier: "+91 98765 43210" },
  });
  expect(first.statusCode).toBe(200);
  expect(first.json().devCode).toMatch(/^\d{6}$/);
  const verify = await app.inject({
    method: "POST",
    url: "/auth/verify-otp",
    payload: { identifier: "+919876543210", code: first.json().devCode },
  });
  expect(verify.statusCode).toBe(200);
  expect(verify.json().isNewUser).toBe(true);
  const next = await requestOtp(db, "+91 (98765) 43210");
  const again = await verifyOtp(db, "+919876543210", next.devCode!);
  expect(again.userId).toBe(verify.json().userId);
  expect(again.isNewUser).toBe(false);
});
it("rejects remote clients and hostile browser origins", async () => {
  for (const options of [
    { remoteAddress: "10.0.0.2" },
    { headers: { origin: "https://untrusted.example" } },
  ])
    expect(
      (
        await app.inject({
          method: "POST",
          url: "/auth/request-otp",
          payload: { identifier: "+14155550123" },
          ...options,
        })
      ).statusCode,
    ).toBe(403);
});
it("allows exactly one concurrent OTP consumption", async () => {
  const otp = await requestOtp(db, "race@example.com");
  const results = await Promise.allSettled([
    verifyOtp(db, "race@example.com", otp.devCode!),
    verifyOtp(db, "race@example.com", otp.devCode!),
  ]);
  expect(results.filter((r) => r.status === "fulfilled")).toHaveLength(1);
});
it("pages over 205 room messages without gaps at equal timestamps and shows newest", async () => {
  await db.query(
    `INSERT INTO room_messages(id,community_id,sender_id,content,sent_at) SELECT gen_random_uuid(),$1,$2,'message '||n,'2026-01-01T00:00:00Z'::timestamptz FROM generate_series(1,205) n`,
    [room, b],
  );
  const page = await conversationPage(db, "room", room, a);
  expect(page.messages).toHaveLength(50);
  const ids = new Set(page.messages.map((m) => m.id));
  let cursor = page.nextCursor;
  while (cursor) {
    const next = await conversationPage(db, "room", room, a, cursor);
    for (const m of next.messages) {
      expect(ids.has(m.id)).toBe(false);
      ids.add(m.id);
    }
    cursor = next.nextCursor;
  }
  expect(ids.size).toBe(205);
  await postConversationMessage(db, "room", room, b, "latest");
  expect(
    (await conversationPage(db, "room", room, a)).messages.at(-1)?.content,
  ).toBe("latest");
});
it("deduplicates sends, rejects retry mismatches and gates membership", async () => {
  const one = await postConversationMessage(
    db,
    "room",
    room,
    a,
    "hello",
    "retry-1",
  );
  const two = await postConversationMessage(
    db,
    "room",
    room,
    a,
    "hello",
    "retry-1",
  );
  expect(two.id).toBe(one.id);
  await expect(
    postConversationMessage(db, "room", room, a, "different", "retry-1"),
  ).rejects.toThrow(/already used/);
  await expect(conversationPage(db, "room", room, c)).rejects.toThrow(/Join/);
  await expect(
    postConversationMessage(db, "room", room, a, "   "),
  ).rejects.toThrow(/between/);
});
it("provides starter choices and enforces hidden and aggregate taste", async () => {
  expect((await listStarters(db, "book")).length).toBeGreaterThan(2);
  for (const id of [a, b])
    await db.query(
      "INSERT INTO music_profile(user_id,top_artists) VALUES($1,$2::jsonb)",
      [
        id,
        JSON.stringify([
          {
            key: "secret",
            label: "Private favourite",
            meta: { genres: ["secret genre"] },
          },
        ]),
      ],
    );
  await db.query(
    "INSERT INTO privacy_settings(user_id,music_visibility) VALUES($1,'hidden')",
    [b],
  );
  const pair = await getPairCompatibility(db, a, b);
  expect(pair?.music).toBeNull();
  expect(JSON.stringify(pair)).not.toContain("Private favourite");
  await db.query(
    "UPDATE privacy_settings SET music_visibility='aggregate' WHERE user_id=$1",
    [b],
  );
  expect(JSON.stringify(await getPairCompatibility(db, a, b))).not.toContain(
    "Private favourite",
  );
});
it("creates a recommendation, records a reflection, excludes outsiders", async () => {
  const create = await app.inject({
    method: "POST",
    url: `/matches/${match}/recommendations`,
    headers: auth(),
    payload: { domain: "movie", title: "Arrival", note: "Discuss the ending." },
  });
  expect(create.statusCode).toBe(200);
  expect(
    (
      await app.inject({
        method: "PATCH",
        url: `/recommendations/${create.json().id}`,
        headers: auth(),
        payload: { tried: true, reflection: "Loved the structure." },
      })
    ).statusCode,
  ).toBe(200);
  const list = await app.inject({
    url: `/matches/${match}/recommendations`,
    headers: auth(),
  });
  expect(list.json().items[0].responses[0].reflection).toBe(
    "Loved the structure.",
  );
  expect(
    (
      await app.inject({
        url: `/matches/${match}/recommendations`,
        headers: { authorization: `Bearer ${await issueToken(c)}` },
      })
    ).statusCode,
  ).toBe(403);
});
it("hosts future events with idempotent RSVPs", async () => {
  const url = `/communities/${room}/events`;
  expect(
    (
      await app.inject({
        method: "POST",
        url,
        headers: auth(),
        payload: {
          title: "Past",
          description: "",
          startsAt: "2020-01-01T00:00:00Z",
        },
      })
    ).statusCode,
  ).toBe(400);
  const event = await app.inject({
    method: "POST",
    url,
    headers: auth(),
    payload: {
      title: "Album club",
      description: "Bring one track.",
      startsAt: new Date(Date.now() + 86400000).toISOString(),
    },
  });
  expect(event.statusCode).toBe(200);
  for (let n = 0; n < 2; n++)
    expect(
      (
        await app.inject({
          method: "POST",
          url: `/events/${event.json().id}/rsvp`,
          headers: auth(),
          payload: { attending: true },
        })
      ).statusCode,
    ).toBe(200);
  expect(
    (await app.inject({ url, headers: auth() })).json().items[0].attendees,
  ).toBe(1);
});
it("serves paginated direct messages and deduplicates API retries", async () => {
  const opts = {
    method: "POST" as const,
    url: `/matches/${match}/messages`,
    headers: auth(),
    payload: { content: "hello", clientId: "direct-retry" },
  };
  const first = await app.inject(opts),
    again = await app.inject(opts);
  expect(first.statusCode).toBe(200);
  expect(again.json().id).toBe(first.json().id);
  const result = await app.inject({
    url: `/matches/${match}/messages`,
    headers: auth(),
  });
  expect(result.json().messages.at(-1).content).toBe("hello");
  expect(result.json()).toHaveProperty("nextCursor");
});
it("enforces blocks in matching, requests and conversations", async () => {
  await blockUser(db, a, b);
  await expect(getPairCompatibility(db, b, a)).rejects.toThrow(/unavailable/);
  await expect(requestConnection(db, b, a)).rejects.toThrow(/unavailable/);
  await expect(
    postConversationMessage(db, "match", match, b, "blocked"),
  ).rejects.toThrow();
  expect(
    (await conversationPage(db, "room", room, a)).messages.every(
      (m) => m.senderId !== b,
    ),
  ).toBe(true);
});
it("exports own data and invalidates tokens after deletion", async () => {
  const headers = { authorization: `Bearer ${await issueToken(c)}` };
  expect((await app.inject({ url: "/me/export", headers })).statusCode).toBe(
    200,
  );
  expect(
    (
      await app.inject({
        method: "DELETE",
        url: "/me",
        headers,
        payload: { confirmation: "DELETE" },
      })
    ).statusCode,
  ).toBe(200);
  expect((await app.inject({ url: "/me", headers })).statusCode).toBe(401);
});

it("revokes sessions, preserves notification preferences, and imports taste atomically", async () => {
  const id = newId();
  await db.query("INSERT INTO users(id,email) VALUES($1,$2)", [
    id,
    `${id}@test.local`,
  ]);
  const headers = { authorization: `Bearer ${await issueToken(id)}` };
  const preferences = await app.inject({
    method: "PATCH",
    url: "/me/preferences",
    headers,
    payload: {
      paused: true,
      notifications: false,
      details: { pinned: "Dune", currently: "Arrival", prompt: "A favourite" },
    },
  });
  expect(preferences.statusCode).toBe(200);
  expect(
    (await app.inject({ url: "/me/preferences", headers })).json(),
  ).toMatchObject({ paused: true, notifications: false });
  const items = [
    { domain: "movie", key: "manual:movie:arrival", label: "Arrival" },
    { domain: "book", key: "manual:book:dune", label: "Dune" },
  ];
  expect(
    (
      await app.inject({
        method: "POST",
        url: "/me/taste/import",
        headers,
        payload: { items },
      })
    ).statusCode,
  ).toBe(200);
  const profile = (await app.inject({ url: "/me/taste", headers })).json();
  expect(profile.domains.movie.items[0].label).toBe("Arrival");
  expect(profile.domains.book.items[0].label).toBe("Dune");
  const invalid = await app.inject({
    method: "POST",
    url: "/me/taste/import",
    headers,
    payload: {
      items: [...items, { domain: "invalid", key: "bad", label: "Bad" }],
    },
  });
  expect(invalid.statusCode).toBe(400);
  expect(
    (await app.inject({ method: "POST", url: "/me/sessions/revoke", headers }))
      .statusCode,
  ).toBe(200);
  expect(
    (await app.inject({ url: "/me/preferences", headers })).statusCode,
  ).toBe(401);
});

it("creates spoiler-marked comments, enforces deletion ownership, and undoes only passes", async () => {
  const id = newId();
  await db.query("INSERT INTO users(id,email) VALUES($1,$2)", [
    id,
    `${id}@test.local`,
  ]);
  const headers = { authorization: `Bearer ${await issueToken(id)}` };
  const drop = await app.inject({
    method: "POST",
    url: "/drops",
    headers,
    payload: { domain: "book", itemKey: "dune", itemLabel: "Dune" },
  });
  expect(drop.statusCode).toBe(200);
  const comment = await app.inject({
    method: "POST",
    url: `/drops/${drop.json().id}/comments`,
    headers,
    payload: { content: "The ending surprised me.", spoiler: true },
  });
  expect(comment.statusCode).toBe(200);
  expect(
    (
      await app.inject({ url: `/drops/${drop.json().id}/comments`, headers })
    ).json().comments[0].spoiler,
  ).toBe(true);
  expect(
    (
      await app.inject({
        method: "DELETE",
        url: `/comments/${comment.json().id}`,
        headers: auth(),
      })
    ).statusCode,
  ).toBe(403);
  expect(
    (
      await app.inject({
        method: "DELETE",
        url: `/comments/${comment.json().id}`,
        headers,
      })
    ).statusCode,
  ).toBe(200);
  await app.inject({
    method: "POST",
    url: "/swipe",
    headers,
    payload: { targetId: a, direction: "pass" },
  });
  expect(
    (
      await app.inject({
        method: "DELETE",
        url: `/discovery/pass/${a}`,
        headers,
      })
    ).statusCode,
  ).toBe(200);
  expect(
    (
      await db.query(
        "SELECT id FROM swipes WHERE actor_id=$1 AND target_id=$2",
        [id, a],
      )
    ).rows,
  ).toHaveLength(0);
  await app.inject({
    method: "POST",
    url: "/swipe",
    headers,
    payload: {
      targetId: a,
      direction: "like",
      message: "Trade recommendations?",
    },
  });
  await app.inject({ method: "DELETE", url: `/discovery/pass/${a}`, headers });
  expect(
    (
      await db.query(
        "SELECT direction FROM swipes WHERE actor_id=$1 AND target_id=$2",
        [id, a],
      )
    ).rows,
  ).toHaveLength(1);
});

it('shows a newly accepted match to both people before any messages and opens all chat features', async () => {
  const first = newId(), second = newId();
  for (const id of [first, second]) {
    await db.query("INSERT INTO users(id,email,name,age,intent,onboarding_stage) VALUES($1,$2,'Chat tester',24,'friends','complete')", [id, `${id}@test.local`]);
  }
  const firstHeaders = {authorization:`Bearer ${await issueToken(first)}`};
  const secondHeaders = {authorization:`Bearer ${await issueToken(second)}`};
  expect((await app.inject({method:'POST',url:'/swipe',headers:firstHeaders,payload:{targetId:second,direction:'like'}})).json().requested).toBe(true);
  const incoming = await app.inject({url:'/connections/requests',headers:secondHeaders});
  const accepted = await app.inject({method:'POST',url:`/connections/requests/${incoming.json().requests[0].id}/accept`,headers:secondHeaders,payload:{}});
  expect(accepted.statusCode).toBe(200);
  const matchId = accepted.json().matchId;
  for (const headers of [firstHeaders, secondHeaders]) {
    const matches = await app.inject({url:'/matches',headers});
    expect(matches.statusCode).toBe(200);
    expect(matches.json().matches.some((m:{matchId:string})=>m.matchId===matchId)).toBe(true);
    const messages=await app.inject({url:`/matches/${matchId}/messages`,headers});
    expect(messages.statusCode).toBe(200);
    expect(messages.json().messages).toEqual([]);
    expect((await app.inject({url:`/matches/${matchId}/participant`,headers})).statusCode).toBe(200);
    expect((await app.inject({url:`/matches/${matchId}/recommendations`,headers})).statusCode).toBe(200);
  }
  await app.inject({method:'POST',url:`/matches/${matchId}/messages`,headers:firstHeaders,payload:{content:'Hello after matching!',clientId:'new-match-message'}});
  const received=await app.inject({url:`/matches/${matchId}/messages`,headers:secondHeaders});
  expect(received.json().messages[0]).toMatchObject({content:'Hello after matching!',mine:false});
});
