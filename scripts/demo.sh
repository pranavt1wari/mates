#!/usr/bin/env bash
set -euo pipefail
project_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
for command in node npm flutter curl; do
  if ! command -v "$command" >/dev/null 2>&1; then
    printf 'Missing %s. Install Node.js 22+ and Flutter supporting Dart >=3.13.3, then rerun this script.\n' "$command" >&2
    exit 1
  fi
done
cd "$project_root/code/server"
npm ci --no-audit --no-fund
cd "$project_root/code/app"
flutter pub get --enforce-lockfile
cd "$project_root/code/server"
# Refuse to use an unrelated server already listening on the demo port.
node --input-type=module -e "import net from 'node:net'; const s=net.createServer(); s.once('error',()=>{console.error('Port 4000 is occupied. Stop the existing backend first.');process.exit(1)});s.listen(4000,'127.0.0.1',()=>s.close());"
NODE_ENV=development HOST=0.0.0.0 PORT=4000 DEV_ECHO_OTP=true DEMO_MODE=false node --import tsx src/index.ts &
api_pid=$!
cleanup() { kill -TERM "$api_pid" 2>/dev/null || true; wait "$api_pid" 2>/dev/null || true; }
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
ready=false
for attempt in $(seq 1 30); do
  if ! kill -0 "$api_pid" 2>/dev/null; then
    echo 'The backend exited during startup.' >&2
    exit 1
  fi
  if curl --fail --silent --max-time 1 http://127.0.0.1:4000/health >/dev/null; then
    ready=true
    break
  fi
  sleep 1
done
if [[ "$ready" != true ]]; then echo 'Backend did not become ready.' >&2; exit 1; fi
LAN_IP="$(ipconfig getifaddr en0 2>/dev/null || ipconfig getifaddr en1 2>/dev/null || printf 'YOUR-MAC-IP')"
printf '\nOpen http://localhost:8080 on this Mac.\nOn phones connected to the same Wi‑Fi, open http://%s:8080\nChoose Phone, enter a number with country code, and verify the prefilled local code.\nKeep this terminal open; Ctrl+C stops the demo.\n\n' "$LAN_IP"
cd "$project_root/code/app"
# Debug web-server mode uses the Dart snapshots already installed locally.
# It is reliable for the same-Wi-Fi presentation; DevHandler WebSocket lines
# in the terminal are harmless and do not affect the phone's app connection.
flutter run -d web-server --web-hostname 0.0.0.0 --web-port 8080 --dart-define=WAVELENGTH_API_URL=http://$LAN_IP:4000
