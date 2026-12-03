<<<<<<< HEAD
=======
import { config } from '../config.js';
import { ApiError } from '../lib/errors.js';
>>>>>>> f0b5a70 (Mateswrap hosted demo)
import { Type } from '@sinclair/typebox';
import type { FastifyPluginAsync } from 'fastify';
import { requestOtp, verifyOtp } from '../services/auth.js';

export const authRoutes: FastifyPluginAsync = async (app) => {
<<<<<<< HEAD
=======
  const windows=new Map<string,{count:number;until:number}>();
  // The local OTP flow deliberately does not claim to send SMS or email.
  app.addHook('onRequest', async (req) => {
    const realPhoneAuth = Boolean(config.twilioAccountSid && config.twilioAuthToken && config.twilioVerifyServiceSid);
    if (config.env === 'production' && !realPhoneAuth) {
      throw ApiError.forbidden('local_auth_only', 'Phone verification is not configured yet.');
    }
    const now=Date.now();
    for(const [key,value] of windows)if(value.until<=now)windows.delete(key);
    const window=windows.get(req.ip)??{count:0,until:now+60_000};
    window.count++;windows.set(req.ip,window);
    if(window.count>60)throw ApiError.tooMany('auth_rate_limited','Too many sign-in attempts. Try again in a minute.');
    const local = ['127.0.0.1', '::1', '::ffff:127.0.0.1'].includes(req.ip) ||
      /^(10\.|192\.168\.|172\.(1[6-9]|2\d|3[0-1])\.)/.test(req.ip);
    let originLocal = true;
    if (req.headers.origin) {
      try {
        const host = new URL(req.headers.origin).hostname;
        originLocal = ['localhost', '127.0.0.1', '[::1]'].includes(host) ||
          /^(10\.|192\.168\.|172\.(1[6-9]|2\d|3[0-1])\.)/.test(host);
      }
      catch { originLocal = false; }
    }
    const loopback = ['127.0.0.1', '::1', '::ffff:127.0.0.1'].includes(req.ip);
    if (config.env !== 'production' && (!local || !originLocal || (!loopback && !req.headers.origin))) {
      throw ApiError.forbidden('lan_required', 'Use the demo from the same Wi‑Fi network as the host Mac.');
    }
  });
>>>>>>> f0b5a70 (Mateswrap hosted demo)
  app.post(
    '/auth/request-otp',
    {
      schema: {
        tags: ['auth'],
        summary: 'Send a one-time code to an email address or phone number.',
        body: Type.Object({
<<<<<<< HEAD
          identifier: Type.String({ minLength: 3, description: 'Email or E.164 phone number' }),
=======
          identifier: Type.String({ minLength: 3, maxLength:254, description: 'Email or E.164 phone number' }),
>>>>>>> f0b5a70 (Mateswrap hosted demo)
        }),
        response: {
          200: Type.Object({
            channel: Type.Union([Type.Literal('email'), Type.Literal('phone')]),
            expiresInSeconds: Type.Integer(),
<<<<<<< HEAD
=======
            delivery: Type.Union([Type.Literal('sms'), Type.Literal('local')]),
>>>>>>> f0b5a70 (Mateswrap hosted demo)
            devCode: Type.Optional(Type.String()),
          }),
        },
      },
    },
    async (req) => {
      const { identifier } = req.body as { identifier: string };
      return requestOtp(app.db, identifier);
    },
  );

  app.post(
    '/auth/verify-otp',
    {
      schema: {
        tags: ['auth'],
        summary: 'Exchange a one-time code for an access token.',
        body: Type.Object({
<<<<<<< HEAD
          identifier: Type.String({ minLength: 3 }),
=======
          identifier: Type.String({ minLength: 3, maxLength:254 }),
>>>>>>> f0b5a70 (Mateswrap hosted demo)
          code: Type.String({ minLength: 6, maxLength: 6 }),
        }),
        response: {
          200: Type.Object({
            token: Type.String(),
            userId: Type.String(),
            isNewUser: Type.Boolean(),
            onboardingStage: Type.String(),
          }),
        },
      },
    },
    async (req) => {
      const { identifier, code } = req.body as { identifier: string; code: string };
      return verifyOtp(app.db, identifier, code);
    },
  );
};
