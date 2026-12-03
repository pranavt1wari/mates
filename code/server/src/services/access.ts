import type { Db } from "../db/index.js";
import { ApiError } from "../lib/errors.js";
export async function assertUnblocked(
  db: Db,
  a: string,
  b: string,
): Promise<void> {
  const { rows } = await db.query(
    `SELECT 1 FROM blocks WHERE
    (blocker_id=$1 AND blocked_id=$2) OR (blocker_id=$2 AND blocked_id=$1)`,
    [a, b],
  );
  if (rows.length)
    throw ApiError.forbidden("blocked", "This interaction is unavailable.");
}
export async function assertMatch(
  db: Db,
  matchId: string,
  userId: string,
): Promise<void> {
  const { rows } = await db.query<{ user_a_id: string; user_b_id: string }>(
    `SELECT user_a_id,user_b_id FROM matches WHERE id=$1 AND status='active'
      AND (user_a_id=$2 OR user_b_id=$2)`,
    [matchId, userId],
  );
  if (!rows[0])
    throw ApiError.forbidden(
      "not_your_match",
      "That conversation is not available.",
    );
  await assertUnblocked(db, rows[0].user_a_id, rows[0].user_b_id);
}
