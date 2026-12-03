import { Type } from "@sinclair/typebox";
import type { FastifyPluginAsync } from "fastify";
import { newId } from "../lib/ids.js";
import { ApiError } from "../lib/errors.js";
import { assertMatch } from "../services/access.js";
import { authorizeConversation } from "../services/conversations.js";
const idParams = Type.Object({ id: Type.String({ format: "uuid" }) });
const domain = Type.Union([
  Type.Literal("music"),
  Type.Literal("movie"),
  Type.Literal("book"),
]);
export const experienceRoutes: FastifyPluginAsync = async (app) => {
  app.addHook("onRequest", app.authenticate);
  app.get(
    "/matches/:id/participant",
    { schema: { params: idParams } },
    async (req) => {
      const { id } = req.params as { id: string };
      await assertMatch(app.db, id, req.userId);
      const { rows } = await app.db.query(
        `SELECT u.id,u.name FROM matches m JOIN users u ON u.id=CASE WHEN m.user_a_id=$2 THEN m.user_b_id ELSE m.user_a_id END WHERE m.id=$1`,
        [id, req.userId],
      );
      return rows[0];
    },
  );
  app.get(
    "/matches/:id/recommendations",
    { schema: { params: idParams } },
    async (req) => {
      const { id } = req.params as { id: string };
      await assertMatch(app.db, id, req.userId);
      const { rows } = await app.db.query(
        `SELECT r.id,r.domain,r.title,r.note,r.created_at AS "createdAt",u.name AS "addedBy",
    r.added_by=$2 AS mine,COALESCE(m.tried,FALSE) AS tried,COALESCE(m.reflection,'') AS reflection,
    COALESCE((SELECT jsonb_agg(jsonb_build_object('name',p.name,'tried',v.tried,'reflection',v.reflection)) FROM recommendation_responses v JOIN users p ON p.id=v.user_id WHERE v.recommendation_id=r.id),'[]'::jsonb) AS responses
    FROM shared_recommendations r JOIN users u ON u.id=r.added_by
    LEFT JOIN recommendation_responses m ON m.recommendation_id=r.id AND m.user_id=$2
    WHERE r.match_id=$1 ORDER BY r.created_at DESC,r.id DESC`,
        [id, req.userId],
      );
      return { items: rows };
    },
  );
  app.post(
    "/matches/:id/recommendations",
    {
      schema: {
        params: idParams,
        body: Type.Object({
          domain,
          title: Type.String({ minLength: 1, maxLength: 160 }),
          note: Type.Optional(Type.String({ maxLength: 600 })),
        }),
      },
    },
    async (req) => {
      const { id } = req.params as { id: string };
      await assertMatch(app.db, id, req.userId);
      const b = req.body as { domain: string; title: string; note?: string };
      if (!b.title.trim())
        throw ApiError.badRequest("empty_title", "Enter a title.");
      const itemId = newId();
      await app.db.query(
        "INSERT INTO shared_recommendations(id,match_id,added_by,domain,title,note) VALUES($1,$2,$3,$4,$5,$6)",
        [
          itemId,
          id,
          req.userId,
          b.domain,
          b.title.trim(),
          b.note?.trim() ?? "",
        ],
      );
      return { id: itemId };
    },
  );
  app.patch(
    "/recommendations/:id",
    {
      schema: {
        params: idParams,
        body: Type.Object({
          tried: Type.Boolean(),
          reflection: Type.String({ maxLength: 1000 }),
        }),
      },
    },
    async (req) => {
      const { id } = req.params as { id: string };
      const b = req.body as { tried: boolean; reflection: string };
      const item = await app.db.query<{ match_id: string }>(
        "SELECT match_id FROM shared_recommendations WHERE id=$1",
        [id],
      );
      if (!item.rows[0])
        throw ApiError.notFound("not_found", "Recommendation unavailable.");
      await assertMatch(app.db, item.rows[0].match_id, req.userId);
      await app.db.query(
        `INSERT INTO recommendation_responses(recommendation_id,user_id,tried,reflection) VALUES($1,$2,$3,$4)
   ON CONFLICT(recommendation_id,user_id) DO UPDATE SET tried=EXCLUDED.tried,reflection=EXCLUDED.reflection`,
        [id, req.userId, b.tried, b.reflection.trim()],
      );
      return { ok: true };
    },
  );
  app.delete(
    "/recommendations/:id",
    { schema: { params: idParams } },
    async (req) => {
      const { id } = req.params as { id: string };
      const item = await app.db.query<{ match_id: string; added_by: string }>(
        "SELECT match_id,added_by FROM shared_recommendations WHERE id=$1",
        [id],
      );
      if (!item.rows[0])
        throw ApiError.notFound("not_found", "Recommendation unavailable.");
      await assertMatch(app.db, item.rows[0].match_id, req.userId);
      if (item.rows[0].added_by !== req.userId)
        throw ApiError.forbidden(
          "not_yours",
          "Only the author can remove this recommendation.",
        );
      await app.db.query("DELETE FROM shared_recommendations WHERE id=$1", [
        id,
      ]);
      return { ok: true };
    },
  );
  app.get(
    "/communities/:id/events",
    { schema: { params: idParams } },
    async (req) => {
      const { id } = req.params as { id: string };
      await authorizeConversation(app.db, "room", id, req.userId);
      const { rows } = await app.db.query(
        `SELECT e.id,e.title,e.description,e.starts_at AS "startsAt",u.name AS host,e.host_id=$2 AS mine,
   (SELECT count(*)::int FROM event_attendees a WHERE a.event_id=e.id) AS attendees,
   EXISTS(SELECT 1 FROM event_attendees a WHERE a.event_id=e.id AND a.user_id=$2) AS attending
   FROM community_events e JOIN users u ON u.id=e.host_id WHERE e.community_id=$1 AND e.starts_at>now()-interval '1 day'
   ORDER BY e.starts_at,e.id LIMIT 100`,
        [id, req.userId],
      );
      return { items: rows };
    },
  );
  app.post(
    "/communities/:id/events",
    {
      schema: {
        params: idParams,
        body: Type.Object({
          title: Type.String({ minLength: 1, maxLength: 160 }),
          description: Type.String({ maxLength: 1000 }),
          startsAt: Type.String({ format: "date-time" }),
        }),
      },
    },
    async (req) => {
      const { id } = req.params as { id: string };
      await authorizeConversation(app.db, "room", id, req.userId);
      const b = req.body as {
        title: string;
        description: string;
        startsAt: string;
      };
      if (!b.title.trim() || Date.parse(b.startsAt) <= Date.now())
        throw ApiError.badRequest(
          "invalid_event",
          "Choose a title and a future time.",
        );
      const eventId = newId();
      await app.db.query(
        "INSERT INTO community_events(id,community_id,host_id,title,description,starts_at) VALUES($1,$2,$3,$4,$5,$6)",
        [
          eventId,
          id,
          req.userId,
          b.title.trim(),
          b.description.trim(),
          b.startsAt,
        ],
      );
      return { id: eventId };
    },
  );
  app.post(
    "/events/:id/rsvp",
    {
      schema: {
        params: idParams,
        body: Type.Object({ attending: Type.Boolean() }),
      },
    },
    async (req) => {
      const { id } = req.params as { id: string };
      const event = await app.db.query<{ community_id: string }>(
        "SELECT community_id FROM community_events WHERE id=$1",
        [id],
      );
      if (!event.rows[0])
        throw ApiError.notFound("not_found", "Event unavailable.");
      await authorizeConversation(
        app.db,
        "room",
        event.rows[0].community_id,
        req.userId,
      );
      if ((req.body as { attending: boolean }).attending)
        await app.db.query(
          "INSERT INTO event_attendees(event_id,user_id) VALUES($1,$2) ON CONFLICT DO NOTHING",
          [id, req.userId],
        );
      else
        await app.db.query(
          "DELETE FROM event_attendees WHERE event_id=$1 AND user_id=$2",
          [id, req.userId],
        );
      return { ok: true };
    },
  );
  app.delete("/events/:id", { schema: { params: idParams } }, async (req) => {
    const { id } = req.params as { id: string };
    const { rows } = await app.db.query(
      "DELETE FROM community_events WHERE id=$1 AND host_id=$2 RETURNING id",
      [id, req.userId],
    );
    if (!rows.length)
      throw ApiError.forbidden(
        "not_host",
        "Only the host can cancel this event.",
      );
    return { ok: true };
  });
  app.get("/me/recap", async (req) => {
    const { rows } = await app.db.query(
      `SELECT
   (SELECT count(*)::int FROM matches WHERE (user_a_id=$1 OR user_b_id=$1) AND status='active' AND matched_at>now()-interval '7 days') AS connections,
   (SELECT count(*)::int FROM messages WHERE sender_id=$1 AND sent_at>now()-interval '7 days') AS messages,
   (SELECT count(*)::int FROM shared_recommendations WHERE added_by=$1 AND created_at>now()-interval '7 days') AS recommendations,
   (SELECT count(*)::int FROM community_members WHERE user_id=$1) AS rooms`,
      [req.userId],
    );
    return rows[0];
  });
};
