import { Type } from "@sinclair/typebox";
import type { FastifyPluginAsync } from "fastify";
import { ApiError } from "../lib/errors.js";
export const accountRoutes: FastifyPluginAsync = async (app) => {
  app.addHook("onRequest", app.authenticate);
  app.get("/me/preferences", async (req) => {
    const { rows } = await app.db.query(
      "SELECT discovery_paused AS paused,notifications_enabled AS notifications,profile_details AS details FROM users WHERE id=$1",
      [req.userId],
    );
    return rows[0];
  });
  app.patch(
    "/me/preferences",
    {
      schema: {
        body: Type.Object({
          paused: Type.Boolean(),
          notifications: Type.Optional(Type.Boolean()),
          details: Type.Object({
            pinned: Type.String({ maxLength: 500 }),
            currently: Type.String({ maxLength: 500 }),
            prompt: Type.String({ maxLength: 500 }),
          }),
        }),
      },
    },
    async (req) => {
      const b = req.body as {
        paused: boolean;
        notifications?: boolean;
        details: unknown;
      };
      await app.db.query(
        "UPDATE users SET discovery_paused=$2,profile_details=$3::jsonb,notifications_enabled=COALESCE($4,notifications_enabled),updated_at=now() WHERE id=$1",
        [
          req.userId,
          b.paused,
          JSON.stringify(b.details),
          b.notifications ?? null,
        ],
      );
      return { ok: true };
    },
  );
  app.post("/me/sessions/revoke", async (req) => {
    await app.db.query(
      "UPDATE users SET session_version=session_version+1 WHERE id=$1",
      [req.userId],
    );
    return { ok: true };
  });
  app.get("/me/blocks", async (req) => {
    const { rows } = await app.db.query(
      "SELECT u.id,u.name FROM blocks b JOIN users u ON u.id=b.blocked_id WHERE b.blocker_id=$1 ORDER BY b.created_at DESC",
      [req.userId],
    );
    return { users: rows };
  });
  app.delete(
    "/me/blocks/:id",
    {
      schema: { params: Type.Object({ id: Type.String({ format: "uuid" }) }) },
    },
    async (req) => {
      await app.db.query(
        "DELETE FROM blocks WHERE blocker_id=$1 AND blocked_id=$2",
        [req.userId, (req.params as { id: string }).id],
      );
      return { ok: true };
    },
  );
  app.get("/me/export", async (req) => {
    const data: Record<string, unknown> = {
      exportedAt: new Date().toISOString(),
    };
    for (const table of [
      "users",
      "music_profile",
      "movie_profile",
      "book_profile",
      "privacy_settings",
      "user_photos",
    ]) {
      data[table] = (
        await app.db.query(
          `SELECT * FROM ${table} WHERE ${table === "users" ? "id" : "user_id"}=$1`,
          [req.userId],
        )
      ).rows;
    }
    for (const [table, column] of [
      ["drops", "user_id"],
      ["messages", "sender_id"],
      ["room_messages", "sender_id"],
      ["shared_recommendations", "added_by"],
      ["recommendation_responses", "user_id"],
      ["community_members", "user_id"],
      ["event_attendees", "user_id"],
      ["reports", "reporter_id"],
      ["blocks", "blocker_id"],
    ] as const) {
      data[table] = (
        await app.db.query(`SELECT * FROM ${table} WHERE ${column}=$1`, [
          req.userId,
        ])
      ).rows;
    }
    for (const table of ['taste_story_settings', 'taste_capsules'] as const) {
      data[table] = (await app.db.query(`SELECT * FROM ${table} WHERE user_id=$1`, [req.userId])).rows;
    }
    data.plot_twist_answers = (await app.db.query('SELECT round_id,answers FROM plot_twist_answers WHERE user_id=$1',[req.userId])).rows;
    data.music_quiz_runs = (await app.db.query('SELECT id,artist_id,artist_name,answers,score,created_at FROM music_quiz_runs WHERE user_id=$1',[req.userId])).rows;
    return data;
  });
  app.delete(
    "/me",
    { schema: { body: Type.Object({ confirmation: Type.Literal("DELETE") }) } },
    async (req) => {
      await app.db.transaction(async (tx) => {
        const { rows } = await tx.query<{
          email: string | null;
          phone: string | null;
        }>("SELECT email,phone FROM users WHERE id=$1", [req.userId]);
        if (!rows[0])
          throw ApiError.notFound("not_found", "Account unavailable.");
        await tx.query(
          "DELETE FROM auth_otp_codes WHERE identifier=$1 OR identifier=$2",
          [rows[0].email, rows[0].phone],
        );
        await tx.query("DELETE FROM users WHERE id=$1", [req.userId]);
      });
      return { ok: true };
    },
  );
};
