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
docker rm -f fresheats-mobile-dev 2>/dev/null || true

echo "Starting Metro in the background (clearing Metro/Expo cache)..."
# Use `run` (not `up`) so we can pass --clear. `up` would use the Dockerfile
# CMD (`npx expo start`) and reuse stale Metro cache, which makes Expo Go show
# old bundles even after a refresh.
CONTAINER=$(docker compose --profile mobile run -d --service-ports --name fresheats-mobile-dev mobile npx expo start --clear)
echo "Container: $CONTAINER"

echo "Waiting for Metro to boot (cache clear can take longer)..."
for i in $(seq 1 60); do
  if docker exec "$CONTAINER" curl -fsS http://localhost:8081/status >/dev/null 2>&1; then
    echo "Metro is up."
    break
  fi
  if [ "$i" -eq 60 ]; then
    echo "Metro did not respond on :8081 after 120s — check: docker logs $CONTAINER"
    exit 1
  fi
  sleep 2
done

echo "Ensuring ngrok v3 is installed in the container..."
# The Dockerfile installs ngrok@latest globally, but `up -d` without `--build`
# reuses the old image which may not have it (or the layer was skipped). The
# bundled copies in node_modules are v2.3.41 — they reject the v3-only
# `--url=` flag, so the QR code goes 404 if we use them. Make sure the
# global v3 binary exists before we start the tunnel.
docker exec "$CONTAINER" bash -c '
  if ! command -v ngrok >/dev/null || ! ngrok --version 2>&1 | grep -qE "^ngrok version 3" || ! ngrok --help 2>&1 | grep -q -- "--url"; then
    # The npm package can ship a segfaulting binary; take the official build.
    ARCH=$(uname -m)
    case "$ARCH" in
      aarch64|arm64) NGARCH=arm64 ;;
      *) NGARCH=amd64 ;;
    esac
    echo "Installing official ngrok v3 ($NGARCH)..."
    curl -k -sSL "https://bin.equinox.io/c/bNyj1mQVY4c/ngrok-v3-stable-linux-$NGARCH.tgz" -o /tmp/ngrok.tgz
    tar -xzf /tmp/ngrok.tgz -C /usr/local/bin
  fi
  ngrok --version
'

NGROK_BIN=$(docker exec "$CONTAINER" bash -c 'command -v ngrok')
echo "Using ngrok: $NGROK_BIN"

echo "Starting ngrok tunnel on fixed domain..."
# ngrok v3 syntax: --url= for a reserved domain (v2 used --hostname=,
# and ngrok now refuses v2 agents on free accounts with
# ERR_NGROK_121 "version too old").
# Run detached (-d) so the tunnel survives this script exiting; the QR code
# URL stays stable as long as this container lives. Output goes to a log file
# because `docker exec -d` is not captured by `docker logs`.
docker exec -d "$CONTAINER" bash -lc \
  "$NGROK_BIN http 8081 --authtoken \"\$NGROK_AUTHTOKEN\" --url=clergyman-unhinge-slate.ngrok-free.dev --log=stdout > /tmp/ngrok.log 2>&1"

# Verify the reserved-domain tunnel actually came up before claiming success.
echo "Waiting for the ngrok tunnel..."
TUNNEL_URL=""
for i in $(seq 1 15); do
  TUNNEL_URL=$(docker exec "$CONTAINER" curl -s http://localhost:4040/api/tunnels 2>/dev/null \
    | python3 -c "import sys,json; t=json.load(sys.stdin).get('tunnels',[]); print(t[0]['public_url'] if t else '')" 2>/dev/null || true)
  [ -n "$TUNNEL_URL" ] && break
  sleep 2
done
if [ -n "$TUNNEL_URL" ]; then
  echo "Tunnel up: $TUNNEL_URL"
else
  echo "NO TUNNEL on the reserved domain."
  echo "--- ngrok log ---"
  docker exec "$CONTAINER" cat /tmp/ngrok.log 2>/dev/null || echo "(no log written)"
  echo "-----------------"
  echo "Usually an invalid/expired NGROK_AUTHTOKEN, or the domain is reserved by another account."
  exit 1
fi
