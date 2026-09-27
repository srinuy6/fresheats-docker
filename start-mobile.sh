#!/bin/bash
# Starts the FreshEats mobile Expo dev server + a stable ngrok tunnel
# on the fixed dev domain, so the QR code never changes between runs.
#
# Usage: ./start-mobile.sh
set -e

cd "$(dirname "$0")"

# Load secrets from .env
set -a
source .env
set +a

echo "Stopping any existing mobile container..."
docker compose --profile mobile stop mobile 2>/dev/null || true
docker compose --profile mobile rm -f mobile 2>/dev/null || true

echo "Starting Metro in the background..."
docker compose --profile mobile up -d mobile

CONTAINER=$(docker compose --profile mobile ps -q mobile)
echo "Container: $CONTAINER"

echo "Waiting for Metro to boot..."
sleep 6

echo "Ensuring ngrok v3 is installed in the container..."
# The Dockerfile installs ngrok@latest globally, but `up -d` without `--build`
# reuses the old image which may not have it (or the layer was skipped). The
# bundled copies in node_modules are v2.3.41 — they reject the v3-only
# `--url=` flag, so the QR code goes 404 if we use them. Make sure the
# global v3 binary exists before we start the tunnel.
docker exec "$CONTAINER" bash -c '
  if ! command -v ngrok >/dev/null || ! ngrok --help 2>&1 | grep -q -- "--url"; then
    echo "Installing ngrok v3 globally..."
    npm install -g ngrok@latest
  fi
'

NGROK_BIN=$(docker exec "$CONTAINER" bash -c 'command -v ngrok')
echo "Using ngrok: $NGROK_BIN"

echo "Starting ngrok tunnel on fixed domain..."
# ngrok v3 syntax: --url= for a reserved domain (v2 used --hostname=,
# and ngrok now refuses v2 agents on free accounts with
# ERR_NGROK_121 "version too old").
# Run detached (-d) so the tunnel survives this script exiting; the QR code
# URL stays stable as long as this container lives.
docker exec -d "$CONTAINER" "$NGROK_BIN" http 8081 \
  --authtoken "$NGROK_AUTHTOKEN" \
  --url=clergyman-unhinge-slate.ngrok-free.dev

# Give ngrok a couple seconds to come up, then verify the public URL.
sleep 3
echo "Tunnel status:"
docker exec "$CONTAINER" curl -s http://localhost:4040/api/tunnels 2>/dev/null \
  | python3 -c "import sys,json; t=json.load(sys.stdin).get('tunnels',[]); print(t[0]['public_url'] if t else 'NO TUNNEL — check container logs')" 2>/dev/null \
  || echo "  (could not query ngrok API — tunnel may still be starting)"
