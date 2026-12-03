<<<<<<< HEAD
=======
import { conversationPage, postConversationMessage } from '../services/conversations.js';
>>>>>>> f0b5a70 (Mateswrap hosted demo)
import { Type } from '@sinclair/typebox';
import type { FastifyPluginAsync } from 'fastify';
import { ApiError } from '../lib/errors.js';
import { generateNarrative } from '../services/narrative/index.js';
import {
  blockUser,
  buildDiscoveryFeed,
  getPairCompatibility,
  recycleDiscovery,
  listMatches,
  listMessages,
  recordSwipe,
  reportUser,
  sendMessage,
  unmatch,
} from '../services/social.js';

const PublicUser = Type.Object({
  id: Type.String(),
  name: Type.Union([Type.String(), Type.Null()]),
  age: Type.Union([Type.Integer(), Type.Null()]),
  gender: Type.Union([Type.String(), Type.Null()]),
  city: Type.Union([Type.String(), Type.Null()]),
  bio: Type.Union([Type.String(), Type.Null()]),
  photoUrl: Type.Union([Type.String(), Type.Null()]),
<<<<<<< HEAD
=======
  details: Type.Optional(Type.Record(Type.String(),Type.String())),
  isDemo: Type.Optional(Type.Boolean()),
  musicPower: Type.Optional(Type.Object({score:Type.Union([Type.Integer(),Type.Null()]),artists:Type.Integer(),best:Type.Array(Type.Object({artist:Type.String(),score:Type.Integer()}))})),
>>>>>>> f0b5a70 (Mateswrap hosted demo)
});

const Dna = Type.Object({
  niche: Type.Number(),
  melancholic: Type.Number(),
  contemporary: Type.Number(),
  maximalist: Type.Number(),
  challenging: Type.Number(),
});

const Highlight = Type.Object({ domain: Type.String(), label: Type.String() });

const DiscoveryCard = Type.Object({
  user: PublicUser,
  overallScore: Type.Integer(),
<<<<<<< HEAD
=======
  evidenceItems: Type.Optional(Type.Integer()),
>>>>>>> f0b5a70 (Mateswrap hosted demo)
  music: Type.Union([Type.Integer(), Type.Null()]),
  movie: Type.Union([Type.Integer(), Type.Null()]),
  book: Type.Union([Type.Integer(), Type.Null()]),
  sharedHighlights: Type.Array(Highlight),
  divergenceHighlights: Type.Array(
    Type.Object({ domain: Type.String(), label: Type.String(), heldBy: Type.String() }),
  ),
  tasteDna: Dna,
  yourTasteDna: Dna,
  narrative: Type.Union([Type.String(), Type.Null()]),
});

export const socialRoutes: FastifyPluginAsync = async (app) => {
  app.get(
    '/discovery',
    {
      onRequest: [app.authenticate],
      schema: {
        tags: ['discovery'],
        summary: 'Compatibility-ranked candidates for the signed-in user.',
        security: [{ bearerAuth: [] }],
        querystring: Type.Object({
          minScore: Type.Optional(Type.Integer({ minimum: 0, maximum: 100 })),
          minAge: Type.Optional(Type.Integer({ minimum: 18, maximum: 120 })),
          maxAge: Type.Optional(Type.Integer({ minimum: 18, maximum: 120 })),
        }),
        response: { 200: Type.Object({ cards: Type.Array(DiscoveryCard) }) },
      },
    },
    async (req) => {
      const q = req.query as { minScore?: number; minAge?: number; maxAge?: number };
      return { cards: await buildDiscoveryFeed(app.db, req.userId, 20, q) };
    },
  );

  app.get(
    '/discovery/:userId/narrative',
    {
      onRequest: [app.authenticate],
      schema: {
        tags: ['discovery'],
        summary: 'The AI compatibility narrative for one pairing (spec 3.5).',
        security: [{ bearerAuth: [] }],
        params: Type.Object({ userId: Type.String() }),
        response: { 200: Type.Object({ narrative: Type.String() }) },
      },
    },
    async (req) => {
      const { userId } = req.params as { userId: string };
      const pair = await getPairCompatibility(app.db, req.userId, userId);
      if (!pair) throw ApiError.notFound('user_not_found', 'That person is no longer available.');

      const { rows } = await app.db.query<{ name: string | null }>(
        'SELECT name FROM users WHERE id = $1',
        [req.userId],
      );

      const narrative = await generateNarrative({
        viewerName: rows[0]?.name ?? null,
        otherName: pair.user.name,
        overallScore: pair.overallScore,
        shared: pair.sharedHighlights,
        divergences: pair.divergenceHighlights.map((d) => ({
          domain: d.domain,
          label: d.label,
          heldByOther: d.heldBy === userId,
        })),
      });
      return { narrative };
    },
  );

  app.post(
    '/discovery/recycle',
    {
      onRequest: [app.authenticate],
      schema: {
        tags: ['discovery'],
        summary: 'Clear your passes so the queue can be worked again.',
        security: [{ bearerAuth: [] }],
        response: { 200: Type.Object({ restored: Type.Integer() }) },
      },
    },
    async (req) => ({ restored: await recycleDiscovery(app.db, req.userId) }),
  );

  app.get(
    '/compatibility/:userId',
    {
      onRequest: [app.authenticate],
      schema: {
        tags: ['discovery'],
        summary: 'Full compatibility breakdown for one pairing.',
        security: [{ bearerAuth: [] }],
        params: Type.Object({ userId: Type.String() }),
        response: {
          200: Type.Object({
            user: PublicUser,
            overallScore: Type.Integer(),
<<<<<<< HEAD
=======
            evidenceItems: Type.Optional(Type.Integer()),
>>>>>>> f0b5a70 (Mateswrap hosted demo)
            music: Type.Union([Type.Integer(), Type.Null()]),
            movie: Type.Union([Type.Integer(), Type.Null()]),
            book: Type.Union([Type.Integer(), Type.Null()]),
            sharedHighlights: Type.Array(Highlight),
            divergenceHighlights: Type.Array(
              Type.Object({ domain: Type.String(), label: Type.String(), heldBy: Type.String() }),
            ),
            tasteDna: Dna,
            yourTasteDna: Dna,
          }),
        },
      },
    },
    async (req) => {
      const { userId } = req.params as { userId: string };
      const pair = await getPairCompatibility(app.db, req.userId, userId);
      if (!pair) throw ApiError.notFound('user_not_found', 'That person is no longer available.');
      return pair;
    },
  );

  app.post(
    '/swipe',
    {
      onRequest: [app.authenticate],
      schema: {
        tags: ['discovery'],
        summary: 'Like or pass on a candidate. A mutual like creates a match.',
        security: [{ bearerAuth: [] }],
        body: Type.Object({
<<<<<<< HEAD
          targetId: Type.String(),
=======
          targetId: Type.String({format:'uuid'}),
          message: Type.Optional(Type.String({maxLength:400})),
>>>>>>> f0b5a70 (Mateswrap hosted demo)
          direction: Type.Union([Type.Literal('like'), Type.Literal('pass')]),
        }),
        response: {
          200: Type.Object({
            matched: Type.Boolean(),
            matchId: Type.Union([Type.String(), Type.Null()]),
            requested: Type.Boolean(),
          }),
        },
      },
    },
    async (req) => {
<<<<<<< HEAD
      const { targetId, direction } = req.body as {
        targetId: string;
        direction: 'like' | 'pass';
      };
      return recordSwipe(app.db, req.userId, targetId, direction);
=======
      const { targetId, direction, message } = req.body as {
        message?: string;
        targetId: string;
        direction: 'like' | 'pass';
      };
      return recordSwipe(app.db, req.userId, targetId, direction, message);
>>>>>>> f0b5a70 (Mateswrap hosted demo)
    },
  );

  app.get(
    '/matches',
    {
      onRequest: [app.authenticate],
      schema: {
        tags: ['matches'],
        security: [{ bearerAuth: [] }],
        response: {
          200: Type.Object({
            matches: Type.Array(
              Type.Object({
                matchId: Type.String(),
                user: PublicUser,
                overallScore: Type.Integer(),
                lastMessage: Type.Union([Type.String(), Type.Null()]),
                lastMessageAt: Type.Union([Type.String(), Type.Null()]),
                unread: Type.Boolean(),
              }),
            ),
          }),
        },
      },
    },
    async (req) => ({ matches: await listMatches(app.db, req.userId) }),
  );

  const MessageSchema = Type.Object({
    id: Type.String(),
    senderId: Type.String(),
    content: Type.String(),
    sentAt: Type.String(),
    mine: Type.Boolean(),
  });

  app.get(
    '/matches/:matchId/messages',
    {
      onRequest: [app.authenticate],
      schema: {
        tags: ['matches'],
        security: [{ bearerAuth: [] }],
        params: Type.Object({ matchId: Type.String() }),
<<<<<<< HEAD
        response: { 200: Type.Object({ messages: Type.Array(MessageSchema) }) },
=======
        querystring: Type.Object({before:Type.Optional(Type.String({format:'uuid'}))}),
        response: { 200: Type.Object({ messages: Type.Array(MessageSchema), nextCursor:Type.Union([Type.String(),Type.Null()]) }) },
>>>>>>> f0b5a70 (Mateswrap hosted demo)
      },
    },
    async (req) => {
      const { matchId } = req.params as { matchId: string };
<<<<<<< HEAD
      return { messages: await listMessages(app.db, matchId, req.userId) };
=======
      return conversationPage(app.db, 'match', matchId, req.userId, (req.query as {before?:string}).before);
>>>>>>> f0b5a70 (Mateswrap hosted demo)
    },
  );

  app.post(
    '/matches/:matchId/messages',
    {
      onRequest: [app.authenticate],
      schema: {
        tags: ['matches'],
        security: [{ bearerAuth: [] }],
        params: Type.Object({ matchId: Type.String() }),
<<<<<<< HEAD
        body: Type.Object({ content: Type.String({ minLength: 1, maxLength: 2000 }) }),
=======
        body: Type.Object({ content: Type.String({ minLength: 1, maxLength: 2000 }), clientId:Type.Optional(Type.String({minLength:1,maxLength:80})) }),
>>>>>>> f0b5a70 (Mateswrap hosted demo)
        response: { 200: MessageSchema },
      },
    },
    async (req) => {
      const { matchId } = req.params as { matchId: string };
<<<<<<< HEAD
      const { content } = req.body as { content: string };
      return sendMessage(app.db, matchId, req.userId, content);
=======
      const { content, clientId } = req.body as { content: string; clientId?:string };
      return postConversationMessage(app.db, 'match', matchId, req.userId, content, clientId);
>>>>>>> f0b5a70 (Mateswrap hosted demo)
    },
  );

  app.post(
    '/matches/:matchId/unmatch',
    {
      onRequest: [app.authenticate],
      schema: {
        tags: ['matches'],
        security: [{ bearerAuth: [] }],
        params: Type.Object({ matchId: Type.String() }),
        response: { 200: Type.Object({ ok: Type.Boolean() }) },
      },
    },
    async (req) => {
      const { matchId } = req.params as { matchId: string };
      await unmatch(app.db, matchId, req.userId);
      return { ok: true };
    },
  );

  app.post(
    '/users/:userId/block',
    {
      onRequest: [app.authenticate],
      schema: {
        tags: ['safety'],
        security: [{ bearerAuth: [] }],
        params: Type.Object({ userId: Type.String() }),
        response: { 200: Type.Object({ ok: Type.Boolean() }) },
      },
    },
    async (req) => {
      const { userId } = req.params as { userId: string };
      await blockUser(app.db, req.userId, userId);
      return { ok: true };
    },
  );

  app.post(
    '/users/:userId/report',
    {
      onRequest: [app.authenticate],
      schema: {
        tags: ['safety'],
        security: [{ bearerAuth: [] }],
        params: Type.Object({ userId: Type.String() }),
        body: Type.Object({
          reason: Type.String({ minLength: 1, maxLength: 100 }),
          detail: Type.Optional(Type.String({ maxLength: 1000 })),
        }),
        response: { 200: Type.Object({ ok: Type.Boolean() }) },
      },
    },
    async (req) => {
      const { userId } = req.params as { userId: string };
      const { reason, detail } = req.body as { reason: string; detail?: string };
      await reportUser(app.db, req.userId, userId, reason, detail);
      return { ok: true };
    },
  );
};
