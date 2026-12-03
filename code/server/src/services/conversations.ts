import type { Db } from "../db/index.js";
import { ApiError } from "../lib/errors.js";
import { newId } from "../lib/ids.js";
import { assertMatch } from "./access.js";
export type ConversationKind = "room" | "match";
export async function authorizeConversation(
  db: Db,
  kind: ConversationKind,
  id: string,
  user: string,
) {
  if (kind === "match") return assertMatch(db, id, user);
  const { rows } = await db.query(
    "SELECT 1 FROM community_members WHERE community_id=$1 AND user_id=$2",
    [id, user],
  );
  if (!rows.length)
    throw ApiError.forbidden(
      "not_a_member",
      "Join the room to see the conversation.",
    );
}
function tables(kind: ConversationKind) {
  return kind === "room"
    ? { table: "room_messages", column: "community_id" }
    : { table: "messages", column: "match_id" };
}
export async function conversationPage(
  db: Db,
  kind: ConversationKind,
  id: string,
  user: string,
  before?: string,
) {
  await authorizeConversation(db, kind, id, user);
  const { table, column } = tables(kind);
  if (before) {
    const cursor = await db.query(
      `SELECT id FROM ${table} WHERE id=$1 AND ${column}=$2`,
      [before, id],
    );
    if (!cursor.rows.length)
      throw ApiError.badRequest(
        "invalid_cursor",
        "That message page is unavailable.",
      );
  }
  const { rows } = await db.query<Record<string, any>>(
    `SELECT m.*,u.name,u.photo_url FROM ${table} m JOIN users u ON u.id=m.sender_id
 WHERE m.${column}=$1 AND ($3::uuid IS NULL OR (m.sent_at,m.id)<(SELECT sent_at,id FROM ${table} WHERE id=$3 AND ${column}=$1))
 AND NOT EXISTS(SELECT 1 FROM blocks b WHERE (b.blocker_id=$2 AND b.blocked_id=m.sender_id) OR (b.blocker_id=m.sender_id AND b.blocked_id=$2))
 ORDER BY m.sent_at DESC,m.id DESC LIMIT 51`,
    [id, user, before ?? null],
  );
  const hasMore = rows.length > 50;
  const page = rows.slice(0, 50);
  if (kind === "match" && page.length)
    await db.query(
      "UPDATE messages SET read_at=now() WHERE id=ANY($1::uuid[]) AND sender_id<>$2 AND read_at IS NULL",
      [page.map((r) => r.id), user],
    );
  return {
    messages: page.reverse().map((r) => ({
      id: r.id,
      content: r.content,
      sentAt: new Date(r.sent_at).toISOString(),
      mine: r.sender_id === user,
      senderId: r.sender_id,
      sender: { id: r.sender_id, name: r.name, photoUrl: r.photo_url },
    })),
    nextCursor: hasMore ? page[0]!.id : null,
  };
}
export async function postConversationMessage(
  db: Db,
  kind: ConversationKind,
  id: string,
  user: string,
  content: string,
  clientId?: string,
) {
  await authorizeConversation(db, kind, id, user);
  const text = content.trim();
  if (!text || text.length > 2000)
    throw ApiError.badRequest(
      "invalid_message",
      "Write between 1 and 2000 characters.",
    );
  const { table, column } = tables(kind);
  const messageId = newId();
  const { rows } = await db.query<Record<string, any>>(
    `INSERT INTO ${table}(id,${column},sender_id,content,client_id) VALUES($1,$2,$3,$4,$5)
 ON CONFLICT(${column},sender_id,client_id) DO UPDATE SET client_id=EXCLUDED.client_id RETURNING *`,
    [messageId, id, user, text, clientId ?? null],
  );
  const r = rows[0]!;
  if (r.content !== text)
    throw ApiError.badRequest(
      "retry_mismatch",
      "This send identifier was already used for another message.",
    );
  if (kind === "match" && r.id === messageId) {
    const other = await db.query<{ other_id: string }>(
      `SELECT CASE WHEN user_a_id=$2 THEN user_b_id ELSE user_a_id END AS other_id FROM matches WHERE id=$1`,
      [id, user],
    );
    const { emit, nameOf } = await import("./notifications.js");
    await emit(db, {
      userId: other.rows[0]!.other_id,
      kind: "message",
      actorId: user,
      target: `/chat/${id}`,
      body: `${await nameOf(db, user)} sent a message`,
    });
  }
  const sender = await db.query<{ name: string; photo_url: string }>(
    "SELECT name,photo_url FROM users WHERE id=$1",
    [user],
  );
  return {
    id: r.id,
    content: r.content,
    sentAt: new Date(r.sent_at).toISOString(),
    mine: true,
    senderId: user,
    sender: {
      id: user,
      name: sender.rows[0]?.name ?? null,
      photoUrl: sender.rows[0]?.photo_url ?? null,
    },
  };
}
