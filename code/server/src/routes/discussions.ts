import { Type } from "@sinclair/typebox";
import type { FastifyPluginAsync } from "fastify";
import { newId } from "../lib/ids.js";
import { ApiError } from "../lib/errors.js";
import { assertUnblocked } from "../services/access.js";
export const discussionRoutes: FastifyPluginAsync = async (app) => {
  app.addHook("onRequest", app.authenticate);
  const params = Type.Object({ id: Type.String({ format: "uuid" }) });
  async function access(id: string, user: string) {
    const { rows } = await app.db.query<{ user_id: string }>(
      "SELECT user_id FROM drops WHERE id=$1",
      [id],
    );
    if (!rows[0]) throw ApiError.notFound("not_found", "Drop unavailable.");
    await assertUnblocked(app.db, user, rows[0].user_id);
  }
  app.get("/drops/:id/comments", { schema: { params } }, async (req) => {
    const { id } = req.params as { id: string };
    await access(id, req.userId);
    const { rows } = await app.db.query(
      `SELECT c.id,c.content,c.spoiler,c.created_at AS "createdAt",u.name,c.user_id=$2 AS mine FROM drop_comments c JOIN users u ON u.id=c.user_id
   WHERE c.drop_id=$1 AND NOT EXISTS(SELECT 1 FROM blocks b WHERE (b.blocker_id=$2 AND b.blocked_id=c.user_id) OR (b.blocker_id=c.user_id AND b.blocked_id=$2)) ORDER BY c.created_at DESC,c.id DESC LIMIT 100`,
      [id, req.userId],
    );
    return { comments: rows };
  });
  app.post(
    "/drops/:id/comments",
    {
      schema: {
        params,
        body: Type.Object({
          content: Type.String({ minLength: 1, maxLength: 2000 }),
          spoiler: Type.Boolean(),
        }),
      },
    },
    async (req) => {
      const { id } = req.params as { id: string };
      await access(id, req.userId);
      const b = req.body as { content: string; spoiler: boolean };
      if (!b.content.trim())
        throw ApiError.badRequest("empty_comment", "Write something first.");
      const commentId = newId();
      await app.db.query(
        "INSERT INTO drop_comments(id,drop_id,user_id,content,spoiler) VALUES($1,$2,$3,$4,$5)",
        [commentId, id, req.userId, b.content.trim(), b.spoiler],
      );
      return { id: commentId };
    },
  );
  app.delete("/comments/:id", { schema: { params } }, async (req) => {
    const { rows } = await app.db.query(
      "DELETE FROM drop_comments WHERE id=$1 AND user_id=$2 RETURNING id",
      [(req.params as { id: string }).id, req.userId],
    );
    if (!rows.length)
      throw ApiError.forbidden(
        "not_yours",
        "Only the author can remove this comment.",
      );
    return { ok: true };
  });
  app.delete("/discovery/pass/:id", { schema: { params } }, async (req) => {
    await app.db.query(
      "DELETE FROM swipes WHERE actor_id=$1 AND target_id=$2 AND direction='pass'",
      [req.userId, (req.params as { id: string }).id],
    );
    return { ok: true };
  });
};
