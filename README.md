# FreshEats containerization scaffold

This is a starting point, not a drop-in — it's built from what's visible in
`apptest.js`, the `.ejs` views, `searchlogic.js`, and the mobile `index.tsx`,
not your actual `package.json` or full repo tree. Check the ASSUMPTIONS
comment at the top of each file before running.

## Layout expected

```
.
├── docker-compose.yml
├── docker-compose.prod.yml
├── FreshEats/            # backend — apptest.js, views/, public/js/searchlogic.js, etc.
│   ├── Dockerfile
│   ├── .dockerignore
│   └── .env.example      # copy to .env and fill in
└── FreshEatsMobile/       # Expo app
    ├── Dockerfile.dev
    └── .dockerignore
```

If your two projects live in separate repos/folders elsewhere, either move
this compose file to a parent directory that contains both, or edit the
`context:` paths in `docker-compose.yml`.

## Setting this up from the downloaded zip

You already have `FreshEats/` and `FreshEatsMobile/` as your real project
folders. This zip is just the Docker scaffolding, not a full project — merge
it in rather than nesting it:

1. Unzip this download somewhere temporary.
2. Copy `docker-compose.yml`, `docker-compose.prod.yml`, and `README.md` into
   the **parent** directory that contains both `FreshEats/` and
   `FreshEatsMobile/` (i.e. they sit alongside those two folders, not inside
   either one).
3. From the zip's `FreshEats/` folder, copy `Dockerfile`, `.dockerignore`,
   and `.env.example` **into your real `FreshEats/` folder** (the one with
   `apptest.js` in it) — not as a nested subfolder.
4. Same for `FreshEatsMobile/`: copy `Dockerfile.dev` and `.dockerignore`
   into your real `FreshEatsMobile/` folder, alongside its `package.json`.
5. In `FreshEats/`, copy `.env.example` to `.env` and fill in real values.

End state: `docker-compose.yml` sits next to `FreshEats/` and
`FreshEatsMobile/`, and each of those folders now has a `Dockerfile` mixed in
with your actual source files.

## Running it

**Dev (backend + MySQL):**
```
cd FreshEats && cp .env.example .env   # fill in real values
cd ..
docker compose up --build
```

**Dev with the mobile Metro bundler too:**
```
docker compose --profile mobile up --build
```

**Prod:**
```
docker compose -f docker-compose.yml -f docker-compose.prod.yml up --build -d
```

## Three things worth fixing before you containerize, not after

1. **Hardcoded LAN IP in the mobile app.** From the earlier debugging session,
   `API_URL` in the mobile app points at a literal `192.168.0.55:3000`. That
   breaks the moment the backend moves into a container on a different host
   or a different dev's machine. Pull it into an env var
   (`API_URL=http://host.docker.internal:3000` for the Docker Desktop case,
   or the host's real LAN IP for a physical device) via `app.config.js` /
   `expo-constants`, rather than a literal string in `index.tsx`.

2. **Hardcoded Geoapify API key in `searchlogic.js`.** It's currently
   embedded directly in the reverse-geocode fetch URL, which means it ships
   to every browser that loads the page. Containerizing doesn't fix this by
   itself, but since you're touching infra now: better to proxy that request
   through the backend (`/api/reverse-geocode`) and keep the key server-side
   in `.env`, rather than baked into the static JS.

3. **MySQL data persistence.** `docker-compose.yml` uses a named volume
   (`mysql_data`) so `docker compose down` won't wipe your dev DB — only
   `docker compose down -v` will. Worth knowing before you run that command
   out of habit.

## Mobile networking — this is the part that varies most by OS

The Expo dev server needs the physical device (or emulator) to actually reach
the Metro bundler running inside the container:

- **Linux hosts:** uncomment `network_mode: host` on the `mobile` service in
  `docker-compose.yml`. Simplest option — the container shares the host's
  network stack, so `--host lan` just works exactly like running Expo
  outside Docker.
- **Mac/Windows (Docker Desktop):** `network_mode: host` doesn't work the
  same way. Two options:
  - Keep the port mappings as-is and set `API_URL`/Expo's dev server host to
    the **host machine's real LAN IP** (not `host.docker.internal`, which
    only resolves *inside* other containers, not from a phone on the LAN).
  - Or switch the container's `CMD` to `npx expo start --tunnel`, which
    routes through Expo's relay and works across any network at the cost of
    extra latency — better for something like an intermittently-connected
    demo device than daily dev.

## Not covered here

- CI/CD pipeline, image registry push, or actual production hosting
  (ECS/Fly/Render/etc.) — that's a separate decision once the images build
  cleanly.
- EAS Build for real native binaries — unrelated to this Expo *dev server*
  container; that's Expo's own cloud/CI build service.
# fresheats-docker
