# Free OTP mode for the presentation

You do not need Twilio for the presentation. Twilio trial accounts still require a verified destination number and are not a permanently free SMS service.

Use the app's local demo OTP:

```sh
cd /Users/pranav/Downloads/mateswrap/code/server
cp .env.example .env
```

In `code/server/.env`, use:

```dotenv
NODE_ENV=development
HOST=0.0.0.0
PORT=4000
DEMO_MODE=false
DEV_ECHO_OTP=true
JWT_SECRET=demo-only-change-me
```

Leave all `TWILIO_*` values blank. Then start from the project root:

```sh
cd /Users/pranav/Downloads/mateswrap
bash scripts/demo.sh
```

When someone enters a phone number, MATES generates a fresh random six-digit demo code and automatically fills it on the next screen. It works for any number and costs nothing, but it is only suitable for a local presentation. Do not deploy this mode publicly or use it for real account security.
