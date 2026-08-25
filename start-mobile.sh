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

echo "Starting ngrok tunnel on fixed domain..."
docker exec -it "$CONTAINER" npx ngrok http 8081 \
  --authtoken "$NGROK_AUTHTOKEN" \
  --domain=clergyman-unhinge-slate.ngrok-free.dev
