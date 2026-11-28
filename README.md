# HueWarn

### Server (Express.js - Port 4007)

```bash
cd server
npm install
npm run dev
```

### Mobile (Flutter Web, iOS & Android)

API Endpoint: `https://hue-warn.spit-husc.io.vn/api`

### Camera API

- `GET /api/cameras` — returns the camera list stored in SQLite (no upstream call).
- `POST /api/cameras/sync` — syncs at most **once every 7 days** (`TUONGTAC_SYNC_INTERVAL_DAYS`); pass `?force=true` to override. Inserts new / updates changed rows. Also runs on server boot and cron ticks, but the gate prevents repeated upstream calls.

If the upstream rejects the access token (401/403), the server automatically calls the Keycloak token endpoint with `TUONGTAC_REFRESH_TOKEN` to get a fresh access token, saves the rotated pair in SQLite, and retries once. Set `TUONGTAC_TOKEN`, `TUONGTAC_REFRESH_TOKEN` (and optionally `SSO_*`) in `server/.env` and in the deployment `ENV` secret.

### API authentication

Every `/api/*` request requires `x-api-key` plus a one-time HMAC-SHA256 signature:

```
x-api-key, x-nonce, x-timestamp, x-signature
```

The signature covers `METHOD`, full path with query, SHA-256 of the raw body, nonce and timestamp. **Each signature is accepted exactly once** (nonce stored in SQLite) — replay is rejected. Per-IP + per-key rate limiting and `AUTH_BLOCKED_IPS` also apply. `/` and `/health` remain public.

Server env: `API_KEY`, `API_SECRET`, `AUTH_RATE_LIMIT_MAX`, `AUTH_RATE_LIMIT_WINDOW_MS`, `AUTH_BLOCKED_IPS`.

The Flutter app reads the same values at build time, so pass them for **every** run (including Flutter Web local testing — there is no bypass):

```bash
flutter run -d chrome \
  --dart-define=API_KEY=... \
  --dart-define=API_SECRET=...
```

Use the same `API_KEY` / `API_SECRET` as the server. In CI, add repository secrets `API_KEY` and `API_SECRET` (the mobile build workflow passes them via `--dart-define`), and add the same values to the deploy secret `ENV`.

```bash
cd mobile
flutter pub get
flutter run -d chrome
```

```bash
cd mobile
flutter run -d android
```

```bash
cd mobile
flutter run -d ios
```

### CI/CD Workflows

1. **Build Mobile (`.github/workflows/build-mobile.yml`)**:
   - Triggers on push/PR to `main`/`master` or manual `workflow_dispatch`.
   - Builds Android APK (`HueWarn-v1.0.<RUN_NUMBER>.apk`) and iOS IPA (`HueWarn-v1.0.<RUN_NUMBER>.ipa`).
   - Automatically increments version with `${{ github.run_number }}`.
   - Uploads artifacts: individual APK, individual IPA, and a combined package containing both files.

2. **Deploy Server (`.github/workflows/deploy-server.yml`)**:
   - Triggers on push to `main`/`master` under `server/**` or manual `workflow_dispatch`.
   - Secrets required:
     - `ENV_VPS`: VPS SSH credentials (`VPS_HOST`, `VPS_PORT`, `VPS_USERNAME`, `VPS_PASSWORD`).
     - `ENV`: Full server environment configuration content (automatically written to `.env` on VPS with `PORT=4007`).
   - Packages server bundle in GitHub Actions, transfers directly to VPS via SSH stream, creates `.env` from `ENV`, runs `npm install`, `npm run build`, and starts/restarts on port `4007` via PM2.
