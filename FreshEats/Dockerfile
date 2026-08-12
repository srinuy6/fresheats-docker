# FreshEats backend — multi-stage build
#
# CONFIRMED from package.json (2026-08-10):
#   - Entry point is apptest.js — package.json's "main": "index.js" does NOT
#     match this; every file actually edited/run in this project is
#     apptest.js. CMD below targets apptest.js directly, bypassing "main"
#     and npm scripts entirely, since scripts only contains "test": "test" —
#     there is no "start" or "dev" script to rely on.
#   - No nodemon in dependencies or devDependencies — installed globally in
#     the dev stage below instead of assuming a package.json script exists.
#   - bcrypt is a real dependency here (not a guess) — the python3/make/g++
#     build stage is required, not optional; bcrypt won't install without it.
#   - Server listens on $PORT, default 3000 (unverified — confirm against
#     apptest.js's app.listen(...) call)

ARG NODE_VERSION=20

# ---------- deps: install once, shared by dev & prod ----------
FROM node:${NODE_VERSION}-bookworm-slim AS deps
WORKDIR /app
# build tools required for bcrypt's native binding
RUN apt-get update && apt-get install -y --no-install-recommends \
    python3 make g++ \
    && rm -rf /var/lib/apt/lists/*
COPY package.json package-lock.json* ./
RUN npm ci

# ---------- dev: full deps + nodemon (installed globally, not a project script) ----------
FROM deps AS dev
WORKDIR /app
ENV NODE_ENV=development
RUN npm install -g nodemon
COPY . .
EXPOSE 3000
CMD ["nodemon", "apptest.js"]

# ---------- prod-deps: production-only node_modules ----------
FROM node:${NODE_VERSION}-bookworm-slim AS prod-deps
WORKDIR /app
COPY package.json package-lock.json* ./
RUN npm ci --omit=dev

# ---------- prod: slim runtime, non-root user ----------
FROM node:${NODE_VERSION}-bookworm-slim AS prod
WORKDIR /app
ENV NODE_ENV=production
RUN groupadd -r fresheats && useradd -r -g fresheats fresheats
COPY --from=prod-deps /app/node_modules ./node_modules
COPY . .
RUN chown -R fresheats:fresheats /app
USER fresheats
EXPOSE 3000
CMD ["node", "apptest.js"]
