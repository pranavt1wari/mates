<<<<<<< HEAD
=======
import { tasteStoryRoutes } from './routes/tasteStories.js';
import { musicQuizRoutes } from './routes/musicQuiz.js';
import {discussionRoutes} from './routes/discussions.js';
import { experienceRoutes } from './routes/experiences.js';
import { accountRoutes } from './routes/account.js';
>>>>>>> f0b5a70 (Mateswrap hosted demo)
import cors from '@fastify/cors';
import swagger from '@fastify/swagger';
import Fastify, { type FastifyInstance } from 'fastify';
import { config } from './config.js';
import type { Db } from './db/index.js';
import { ApiError } from './lib/errors.js';
import { authRoutes } from './routes/auth.js';
import { meRoutes } from './routes/me.js';
import { graphRoutes } from './routes/graph.js';
import { notificationRoutes } from './routes/notifications.js';
import { onboardingRoutes } from './routes/onboarding.js';
import { profileRoutes } from './routes/profile.js';
import { profileRoutes as syntheticProfileRoutes } from './routes/profiles.js';
import { socialRoutes } from './routes/social.js';
import { tasteRoutes } from './routes/taste.js';
import { verifyToken } from './services/auth.js';

declare module 'fastify' {
  interface FastifyInstance {
    db: Db;
    authenticate: (req: FastifyRequest, reply: FastifyReply) => Promise<void>;
  }
  interface FastifyRequest {
    userId: string;
  }
}
import type { FastifyReply, FastifyRequest } from 'fastify';

export async function buildApp(db: Db): Promise<FastifyInstance> {
  const app = Fastify({
<<<<<<< HEAD
=======
    bodyLimit: 5 * 1024 * 1024,
>>>>>>> f0b5a70 (Mateswrap hosted demo)
    logger: config.env === 'test' ? false : { level: config.env === 'production' ? 'info' : 'debug' },
  });

  app.decorate('db', db);
  app.decorateRequest('userId', '');

<<<<<<< HEAD
  await app.register(cors, { origin: true });
=======
  await app.register(cors, { origin: (origin, cb) => {
    if (!origin) return cb(null, true);
    try {
      const host = new URL(origin).hostname;
      // The demo may be opened by several phones on the same Wi‑Fi network.
      // Keep production strict; development accepts private IPv4 LAN hosts.
      const privateLan = /^(10\.|192\.168\.|172\.(1[6-9]|2\d|3[0-1])\.)/.test(host);
      cb(null, config.env !== 'production' && (['localhost','127.0.0.1','[::1]'].includes(host) || privateLan));
    }
    catch { cb(null, false); }
  } });
>>>>>>> f0b5a70 (Mateswrap hosted demo)
  await app.register(swagger, {
    openapi: {
      info: { title: 'Wavelength API', version: '0.1.0' },
      components: {
        securitySchemes: {
          bearerAuth: { type: 'http', scheme: 'bearer', bearerFormat: 'JWT' },
        },
      },
    },
  });

  app.decorate('authenticate', async (req: FastifyRequest, _reply: FastifyReply) => {
    const header = req.headers.authorization;
    if (!header?.startsWith('Bearer ')) {
      throw ApiError.unauthorized('missing_token', 'Sign in to continue.');
    }
<<<<<<< HEAD
    req.userId = await verifyToken(header.slice('Bearer '.length));
=======
    req.userId = await verifyToken(header.slice('Bearer '.length),db);
>>>>>>> f0b5a70 (Mateswrap hosted demo)
  });

  app.setErrorHandler((err, req, reply) => {
    if (err instanceof ApiError) {
      return reply.status(err.statusCode).send({ error: { code: err.code, message: err.message } });
    }
    if ((err as { validation?: unknown }).validation) {
      return reply
        .status(400)
        .send({ error: { code: 'validation_failed', message: (err as Error).message } });
    }
    req.log.error({ err }, 'unhandled error');
    return reply
      .status(500)
      .send({ error: { code: 'internal_error', message: 'Something went wrong.' } });
  });

  app.get('/health', { schema: { tags: ['meta'] } }, async () => ({
    status: 'ok',
    driver: db.driver,
  }));

  await app.register(authRoutes);
  await app.register(meRoutes);
  await app.register(tasteRoutes);
<<<<<<< HEAD
  await app.register(profileRoutes);
  await app.register(socialRoutes);
  await app.register(syntheticProfileRoutes);
  await app.register(graphRoutes);
  await app.register(onboardingRoutes);
  await app.register(notificationRoutes);
=======
  await app.register(tasteStoryRoutes);
  await app.register(musicQuizRoutes);
  await app.register(profileRoutes);
  await app.register(socialRoutes);
  if (config.demoMode) await app.register(syntheticProfileRoutes);
  await app.register(graphRoutes);
  await app.register(onboardingRoutes);
  await app.register(notificationRoutes);
  await app.register(experienceRoutes);
  await app.register(accountRoutes);
  await app.register(discussionRoutes);
>>>>>>> f0b5a70 (Mateswrap hosted demo)

  return app;
}
