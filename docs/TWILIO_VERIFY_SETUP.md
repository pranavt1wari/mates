# Real phone OTP with Twilio Verify

The app already uses Twilio Verify V2. It sends `POST /Verifications` when a phone code is requested and `POST /VerificationCheck` when the user submits it. Phone numbers are normalized to E.164 format, such as `+919876543210`; Twilio requires that format. Twilio's Verify API uses a Verification Service SID for both calls. [Twilio Verify setup](https://www.twilio.com/docs/verify/api/verification)

## 1. Create the Twilio service

1. Create or sign in to a Twilio account.
2. In the Twilio Console, open **Verify → Services** and create a service, for example `MATES phone login`.
3. Copy the service SID. It starts with `VA`.
4. On a trial account, add and verify every phone number you will use for testing. Trial accounts cannot send to arbitrary unverified numbers. [Trial Verify requirements](https://www.twilio.com/docs/usage/trials/try-out-verify)
5. Copy the Account SID and Auth Token from the Twilio Console. Keep the Auth Token private.

## 2. Configure the server

From the project root:

```sh
cd /Users/pranav/Downloads/mateswrap/code/server
cp .env.example .env
```

Edit `code/server/.env` and set these values:

```dotenv
NODE_ENV=development
HOST=0.0.0.0
PORT=4000
DEMO_MODE=false
DEV_ECHO_OTP=false
JWT_SECRET=replace-with-a-long-random-secret
TWILIO_ACCOUNT_SID=ACxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx
TWILIO_AUTH_TOKEN=your-private-auth-token
TWILIO_VERIFY_SERVICE_SID=VAxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx
```

Do not commit `.env`, print it in a terminal recording, or put these values in Flutter. Twilio credentials belong only on the server.

## 3. Run and test

```sh
cd /Users/pranav/Downloads/mateswrap
bash scripts/demo.sh
```

On the phone, open the LAN URL printed by the script. Enter the phone number with its country code, tap **Send SMS code**, and enter the six-digit code. The API no longer returns or pre-fills a local code when Twilio is configured.

The current server also rate-limits requests and failed attempts. Twilio may return an unavailable-provider error, an invalid destination error, or a trial-account restriction; the app shows a safe generic message and never exposes the Auth Token.

## Production checklist

Use a real `DATABASE_URL`, a strong `JWT_SECRET`, `NODE_ENV=production`, `DEMO_MODE=false`, and `DEV_ECHO_OTP=false`. Run the server behind HTTPS and configure the production web origin/CORS. The server refuses to start in production without Twilio credentials.

