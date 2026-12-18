# GreenBus

A better live map for Green Bus riders in Cairo (routes G1 and G2), for iPhone and Android.

```
phones (Flutter app) ──every 5 s while the map is open──▶ Cloudflare Worker ──at most every 5 s, for everyone──▶ official Green Bus API
                                                              │
                                                              └─ once a minute, during service hours ──▶ D1 position log (for ETAs later)
```

| Folder | What it is |
|---|---|
| `worker/` | Cloudflare Worker (free plan). The only thing that calls the official API. |
| `app/` | Flutter app: map with the route, stations and live buses with heading arrows. |

## Good-faith rules

- One caller. A single Durable Object (`worker/src/upstream.ts`) makes every call to the official API and caches the answer. However many phones are open, the official API sees at most one request every 5 s, which is less than one person using the official app (it polls every 2–4 s).
- Calls stop when nobody has the map open, except the once-a-minute logger during service hours.
- On errors it backs off (5 s, 10 s, 20 s … up to 5 min) and serves the last good data marked as stale.
- It sends an honest `User-Agent` and no personal data. The query point is a fixed station, not anyone's location.

## Upstream API (from a capture on 2026-12-18)

`GET https://greens.sevenstars-travel.com/system/api/v1/users/getNearestBusAndTripV2.php?lat=…&lng=…&language=en`

- No login and no auth header. Returns `{ state, trip_arr[], error[] }`.
- Each trip has `id`, `line_title` (G1 is trip `3`), `price`, `backgroundColor`, `polylineCodeGo`/`polylineCodeBack` (Google encoded polylines), `pointsStation[]` (17 stations for G1) and `bus_data[]`.
- **Not yet seen:** the fields inside `bus_data`, because no buses were running during the capture. `extractBus` in `worker/src/greenbus.ts` guesses common names (`lat`/`lng`, `heading`/`bearing`/`angle`, `speed`, `bus_id`…) and keeps the raw object in the log. Tighten it after a capture with running buses.
- **Not yet known:** a query point that returns G2. Add one to `QUERY_POINTS` in `worker/wrangler.jsonc`.

## Worker: run and deploy

```sh
cd worker
npm install
npm test                       # unit tests
npm run db:migrate:local && npm run dev   # local server on http://localhost:8787
```

Deploy (one time, free Cloudflare account):

```sh
npx wrangler login
npx wrangler d1 create greenbus          # copy the printed database_id into wrangler.jsonc
npm run db:migrate                        # create the tables in the real database
npm run deploy                            # builds the web app, then deploys both
```

Check it: open `…/health`, `…/v1/routes` and `…/v1/live` in a browser.
See the log: `npx wrangler d1 execute greenbus --remote --command "select * from fetch_log order by observed_at desc limit 10"`.

Free-plan budget: Workers 100k requests/day; the 5 s edge cache means most phone requests never reach the Durable Object. D1 free allows 100k row writes/day; the logger writes about one row per running bus per minute.

Live at https://greenbus.salma-al.workers.dev: the web app at `/`, the API at `/v1/*` and `/health`.
`npm run deploy` needs Flutter installed, because it builds the web app first. `npm run deploy:worker-only` skips that step, but then it also serves no web app.

## App: run

```sh
cd app
flutter pub get
flutter test
flutter run -d chrome             # or an iPhone/Android device; talks to the deployed backend
```

On a phone with no install, open https://greenbus.salma-al.workers.dev in Safari and choose Share → Add to Home Screen. To use a local backend, add `--dart-define=API_BASE=http://localhost:8787`.

The map uses OpenStreetMap tiles, which is fine for personal use. Before sharing the app widely, switch to a tile provider with a free tier meant for apps, per the [OSM tile policy](https://operations.osmfoundation.org/policies/tiles/).

## Roadmap

Phase 0 API investigation (bus fields pending) → **1 live map + logging (this)** → 2 zone alerts, push, Lock Screen bus → 3 speed-based ETA alerts → 4 learned ETA, widget, ride-home pick.
