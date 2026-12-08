---
type: report
name: triptych-cloudflare-deployment-report
description: How multiplex uses Cloudflare Pages/Wrangler and practical ways to expose and synchronize the Rails Triptych radio app
date: 2026-12-04
status: informational
topic: deployment
tags: [triptych, multiplex, cloudflare-pages, wrangler, cloudflare-tunnel, docker, r2, asset-sync]
version:
  triptych: 0.1.0
  rails: 8.1.2
  ruby_target: 3.4.1
  wrangler: 4.168.0
  vite_installed: 8.4.0
  react_installed: 19.3.1
---

# Triptych, Multiplex, Cloudflare, and Shareable Radio URLs

## TL;DR

Multiplex is not a server application running on Cloudflare. It is a static Vite/React bundle whose HTML, JavaScript, images, `album.json`, and MP3 files are uploaded directly to Cloudflare Pages. Wrangler is only the deployment CLI / upload mechanism there; it is not hosting a backend. Optional sign-in/sync behavior uses client-side Firebase/Firestore and Google Drive APIs, not a Cloudflare-hosted application server.

A Rails endpoint such as `/trip/radio` absolutely can be exposed through a shareable Internet URL, but not by putting Rails on Cloudflare Pages. The simplest options are:

1. **Temporary local sharing:** run VAMP locally and expose it with `ngrok` or a Cloudflare Quick Tunnel. This is the fastest answer.
2. **Stable local sharing:** create a named Cloudflare Tunnel such as `radio.example.com` pointing at the machine running Rails. The machine must remain awake.
3. **Conventional production:** deploy the Rails app in Docker to a VPS/hosted server, then put Cloudflare in front as DNS/reverse proxy/CDN/WAF.
4. **Cloudflare-native but higher effort:** use R2 for media, Workers/Pages for static or lightweight edge logic, and possibly Cloudflare Containers for a Dockerized Rails backend. Cloudflare Containers are now generally available and can run non-JavaScript Docker workloads, but the current VAMP app is not drop-in compatible because its database, generated media, source audio, and job runtime assume persistent local disk.

For asset synchronization, do not treat filenames or directory paths as identity. The multiplex and VAMP catalogs already overlap heavily by content but have case differences, renames, and at least one suspicious preview-name swap. The robust design is a content-hash-addressed canonical media manifest, with VAMP/profile data as the catalog source and multiplex/R2 as distribution targets.

---

## Index

1. [Cloudflare mental model](#1-cloudflare-mental-model)
2. [How multiplex actually works](#2-how-multiplex-actually-works)
3. [How Triptych/VAMP actually works](#3-how-triptychvamp-actually-works)
4. [Can `/trip/radio` be shared?](#4-can-tripradio-be-shared)
5. [Ngrok versus Cloudflare Tunnel](#5-ngrok-versus-cloudflare-tunnel)
6. [Docker plus Cloudflare: what is and is not true](#6-docker-plus-cloudflare-what-is-and-is-not-true)
7. [Cloudflare Containers: the important 2026 nuance](#7-cloudflare-containers-the-important-2026-nuance)
8. [Current deployment blockers in VAMP](#8-current-deployment-blockers-in-vamp)
9. [Caching, range requests, and media delivery](#9-caching-range-requests-and-media-delivery)
10. [Observed multiplex/VAMP asset overlap](#10-observed-multiplexvamp-asset-overlap)
11. [Asset synchronization design](#11-asset-synchronization-design)
12. [Recommended path](#12-recommended-path)
13. [Sources](#13-sources)

---

## 1. Cloudflare mental model

These Cloudflare products solve different problems:

| Product | Plain-English role | Can it run Rails? | Relevance here |
|---|---|---:|---|
| Cloudflare Pages | Static file hosting plus optional JavaScript Pages Functions | No | Hosts the current multiplex static app |
| Wrangler | CLI for deploying Workers/Pages assets and some related Cloudflare tasks | No by itself | Multiplex uses it, or reimplements its upload protocol |
| Pages Functions / Workers | Serverless JavaScript/TypeScript request handlers | Not directly | Could proxy, authenticate, transform, or serve metadata |
| Cloudflare Tunnel | Outbound reverse tunnel from your machine/server to Cloudflare | Indirectly yes, because Rails stays on your machine | Best stable way to expose local/private Rails |
| Cloudflare CDN/proxy | Cloudflare sits in front of an existing origin server | Indirectly yes, because Rails stays on the origin | Good production front door/cache/security layer |
| Cloudflare R2 | Object storage for files | No | Strong candidate for canonical audio/artwork storage |
| Cloudflare Containers | Serverless Linux containers attached to Workers | Potentially yes | Possible, but current VAMP architecture needs adaptation |

The most important distinction: **Cloudflare as a front door is not the same thing as Cloudflare as the computer running the app.**

A typical conventional deployment looks like this:

```text
browser
  -> Cloudflare DNS/proxy/CDN/WAF
    -> Rails/Puma on a VPS, container host, or private machine
      -> database + ffmpeg + media files + generated HLS segments
```

A tunnel deployment looks like this:

```text
browser
  -> Cloudflare edge
    -> outbound tunnel maintained by cloudflared/wrangler
      -> Rails/Puma on your workstation or server
```

Multiplex currently looks like this:

```text
browser
  -> Cloudflare Pages static asset cache
    -> prebuilt index.html + JS + album.json + MP3/artwork files
```

There is no persistent multiplex application server in the third diagram.

---

## 2. How multiplex actually works

### 2.1 Build and deploy pipeline

The multiplex project in `vendor/multiplex` is a Vite/React/TypeScript application.

Relevant files:

- `vendor/multiplex/package.json`
- `vendor/multiplex/vite.config.ts`
- `vendor/multiplex/scripts/deploy_pages.rb`
- `vendor/multiplex/scripts/upload_pages_assets.mjs`
- `vendor/multiplex/public/_headers`
- `vendor/multiplex/CHECKPOINT.md`

The normal build is:

```bash
cd vendor/multiplex
bun run build
```

The Vite configuration sets `copyPublicDir: true`, so the entire `public/` tree is copied into `dist/`. The current `dist/` is approximately **375 MB**. Most of that is audio:

```text
vendor/multiplex/public/music      ~333 MB
vendor/multiplex/public/artwork     ~14 MB
vendor/multiplex/public/images      ~21 MB
vendor/multiplex/public/assets     ~6.5 MB
```

There is no top-level `functions/` directory in multiplex. That means this deployment is effectively static Pages hosting, not a Pages Functions backend.

### 2.2 Wrangler's actual role

`package.json` includes `wrangler` as a dev dependency. There is no meaningful checked-in `wrangler.toml` application configuration for multiplex. Deployment is direct-upload oriented:

- `scripts/deploy_pages.rb` wraps `npx wrangler@latest pages deploy dist --project-name=multiplex --commit-dirty=true` and retries it.
- `scripts/upload_pages_assets.mjs` is the newer custom deployer. It reimplements the Pages direct-upload protocol:
  1. walk `dist/`
  2. hash files
  3. ask Cloudflare which content hashes are missing
  4. upload missing files one at a time
  5. create a Pages deployment from the resulting manifest

The custom uploader exists because ordinary concurrent Wrangler uploads saturated a slow uplink and produced `ETIMEDOUT` failures. So in this repository, Wrangler is best understood as a deployment tool/protocol reference, not as a runtime server.

The documented production site is:

```text
https://multiplex-pu2.pages.dev
```

### 2.3 Where album data and audio come from

The locked/shared visitor experience is driven by `public/album.json`.

`vendor/multiplex/scripts/generate_album_json.rb` builds that file from:

- `public/multiplex_horizons_config.yaml`
- MP3 files already extracted into `public/music/`
- durations probed with `ffprobe`
- artwork path remapping

The resulting stem entries look conceptually like:

```json
{
  "type": "url",
  "name": "Meantime-1.mp3",
  "url": "/music/0-PREVIEWS/Meantime-1.mp3",
  "duration": 198.02
}
```

Because these URLs are same-origin static Pages paths, a first-time visitor can load the locked album without Google Drive or a local file import.

The app also has optional non-static integrations:

- Firestore stores album metadata for signed-in users.
- Google Drive can provide user-owned audio files.
- IndexedDB/localStorage can cache local/imported state in the browser.

These are client-side integrations. They do not make Pages itself a Rails-like backend.

### 2.4 Pages media behavior shaped the multiplex player

Cloudflare Pages currently returns `200` responses to HTTP range requests rather than spec-normal `206` partial responses. Multiplex therefore downloads each URL-backed variation fully into a `blob:` object URL before playback so seeking and synchronized variation switching work reliably.

That behavior is visible in `vendor/multiplex/src/RadioApp.tsx` and duplicated in the other app shells. The comment in the code explicitly says remote hosts without range support break variation switching and sync snap-back.

Practical consequence: multiplex often downloads **all active variations of a track** before or during playback setup, not only the one currently audible. This is fine on a fast connection or cached static deployment, but it is expensive on slow connections and affects how a future asset host should be designed.

---

## 3. How Triptych/VAMP actually works

### 3.1 Rails engine mounting

VAMP is the host Rails application. It mounts the engine here:

```ruby
mount Triptych::Engine, at: '/trip', as: :triptych
```

That is in `/home/scott/projects/2026/PRJ/HQ/DOMAIN/VAMP/config/routes.rb`.

Triptych routes are inline in `engines/triptych-engine/lib/triptych/engine.rb`. The radio routes include:

```text
GET  /trip/radio
GET  /trip/radio/tuning_static
GET  /trip/radio/feedback
POST /trip/radio/feedback
POST /trip/radio/listens
GET  /trip/radio/breaks
POST /trip/radio/breaks
...
```

Therefore, once the host Rails app is reachable as `https://some-hostname`, the share URL is simply:

```text
https://some-hostname/trip/radio
```

No extra Cloudflare-specific routing is inherently required.

### 3.2 Current radio playback is mostly static MP3 playback

The tombstone radio is not primarily using Triptych's HLS segment pipeline.

The flow is:

1. Rails renders `/trip/radio` as a Phlex HTML component.
2. Playlist lanes and schedule slots are serialized into the page.
3. Each slot has a `stream_url` derived from a file under `public/`.
4. The browser uses ordinary HTML audio elements plus Web Audio gain nodes for tuning/crossfades.
5. Feedback is posted back to Rails.

`Triptych::Playlists::Item#stream_url` converts paths like:

```text
public/audio/catalog/5-Suckerpunch/Suckerpunch-2.mp3
```

into browser paths like:

```text
/audio/catalog/5-Suckerpunch/Suckerpunch-2.mp3
```

The host's `public/audio/catalog` tree is about **357 MB**.

### 3.3 Triptych also has a heavier HLS streaming system

Separate from the radio page, Triptych sessions and albums use HLS-style fMP4 streaming:

```text
/trip/sessions/:id/stream/playlist.m3u8
/trip/sessions/:id/stream/init.mp4
/trip/sessions/:id/stream/seg/:sequence
/trip/albums/:id/playlist.m3u8?session_id=...
```

The important pieces are:

- `Triptych::StreamsController` serves playlist/init/segment files.
- `Triptych::Render::Segmenter` invokes ffmpeg to render segments.
- Generated segments live under `storage/triptych/segments`.
- `SegmentPumpJob` / `TakeRenderJob` render asynchronously.
- Playlists are intentionally `no-cache` because splice state can change.

This means a full public Triptych deployment is not just static file serving. It needs:

- Rails/Puma
- ffmpeg/ffprobe
- persistent or reconstructable database state
- writable storage for generated segments/bridges/exports
- background job execution
- enough bandwidth/CPU for media work

For only the current `/trip/radio` linear playback experience, the requirements are lower, but the application still needs its database rows and public audio files.

### 3.4 The app is currently local-single-operator oriented

There is no meaningful user authentication around the Triptych controllers. `Triptych::ApplicationController` inherits directly from `ActionController::Base`, and the host `ApplicationController` does not establish an authentication boundary.

Also, feedback/listen rows have a `listener_id` seam, but current behavior is effectively shared/global unless a listener is explicitly supplied. `Triptych::Listener.default` is used in session/album flows.

So if the whole app is exposed publicly:

- anyone with the URL can potentially access operator surfaces,
- feedback can be written by visitors,
- destructive/admin-ish endpoints exist under the same Rails app,
- LLM-backed generation endpoints could incur cost or abuse,
- everyone may share the same implicit listener/taste context.

That does not prevent sharing, but it means exposure should be deliberate and protected.

---

## 4. Can `/trip/radio` be shared?

Yes. The easiest answer is: **expose the existing Rails process with a tunnel.**

### 4.1 Immediate Cloudflare Quick Tunnel option

The multiplex project's local Wrangler installation already supports quick tunnels:

```bash
cd /home/scott/projects/2026/PRJ/HQ/DOMAIN/VAMP
bin/rails server -p 3000
```

In another terminal:

```bash
cd /home/scott/projects/2026/PRJ/HQ/DOMAIN/VAMP/engines/triptych-engine/vendor/multiplex
./node_modules/.bin/wrangler tunnel quick-start http://localhost:3000
```

Wrangler will print a temporary hostname like:

```text
https://random-words-here.trycloudflare.com
```

Then the radio URL would be:

```text
https://random-words-here.trycloudflare.com/trip/radio
```

Cloudflare's current quick tunnel support also offers email restriction:

```bash
./node_modules/.bin/wrangler tunnel quick-start http://localhost:3000 \
  --allowed-mail you@example.com
```

That requires a sufficiently recent `cloudflared` under the hood. Quick tunnels are temporary, change hostname every time, have no uptime guarantee, stop when the process stops, are capped around 200 in-flight requests, and do not support SSE.

### 4.2 Immediate ngrok option

This machine already has `ngrok` installed:

```text
ngrok version 3.39.13
```

The equivalent is:

```bash
cd /home/scott/projects/2026/PRJ/HQ/DOMAIN/VAMP
bin/rails server -p 3000
```

Then:

```bash
ngrok http 3000
```

Use the generated HTTPS forwarding URL plus `/trip/radio`.

### 4.3 Important tunnel warning

A tunnel exposes the Rails app, not only one carefully selected controller. Even if you only share `/trip/radio`, the same hostname technically routes to the rest of VAMP unless additional protection is added.

Before sharing beyond trusted testers, use at least one of:

- Cloudflare quick-tunnel `--allowed-mail` or Cloudflare Access,
- ngrok authentication/OAuth/basic-auth features,
- Rails HTTP basic authentication around the engine or host,
- a dedicated public read-only controller/proxy,
- Cloudflare WAF path restrictions,
- a separate sanitized deployment.

For a quick private demo on a trusted network of one or two people, a tunnel is fine. For a public share link, the current lack of authentication is the biggest blocker.

---

## 5. Ngrok versus Cloudflare Tunnel

| Concern | ngrok | Cloudflare Quick Tunnel | Named Cloudflare Tunnel |
|---|---|---|---|
| Temporary public URL | Yes | Yes | Not the main use case |
| Stable hostname | Paid/plan-dependent | No | Yes |
| Account needed | Yes for normal use | No | Yes |
| Already available here | Yes, installed | Through multiplex's Wrangler package | Requires Cloudflare account/domain setup |
| Access restriction | Depends on ngrok plan/config | Current `--allowed-mail` support | Cloudflare Access/WAF ecosystem |
| Production appropriate | Possibly, depending on setup | No | Yes, if machine/origin is intended to stay online |
| conceptual fit with multiplex | Neutral | Strong, same vendor/account | Strong |

A named Cloudflare Tunnel is the direct answer to “I want a stable shareable URL but the app is running here.” It maps something like:

```text
radio.yourdomain.com -> http://localhost:3000
```

The tunnel connection begins outbound from your machine, so you do not need a public IP, port forwarding, or open inbound firewall port. The tradeoff is that your workstation/server must stay awake and the tunnel process must keep running.

---

## 6. Docker plus Cloudflare: what is and is not true

Your instinct is mostly correct, with one modern nuance covered in the next section.

### 6.1 The conventional interpretation

Cloudflare Pages cannot execute a Rails application. Pages is for static assets plus Workers-style JavaScript functions. You cannot drop the VAMP Rails codebase into Pages and expect Puma, ActiveRecord, ffmpeg, SQLite files, and background jobs to run there.

But you can absolutely do this:

```text
Cloudflare edge/CDN/WAF
  -> Dockerized Rails app running on a VPS or container host
```

In that architecture, Cloudflare is not running Docker. Cloudflare is the front door. The Docker host could be:

- a VPS you deploy to with Kamal,
- Fly.io,
- Render,
- Railway,
- a Hetzner/DigitalOcean machine,
- a home server,
- another container platform.

This is the conventional and currently lowest-surprise production architecture.

### 6.2 What Cloudflare can cache in that setup

Cloudflare can cache static/cacheable GET responses such as MP3s, images, JS, CSS, and possibly media segments when cache rules and headers permit. Dynamic HTML, JSON APIs, feedback POSTs, and playlist manifests still reach Rails.

Cloudflare supports range requests from cached content and can use origin range requests. That matters for audio seeking and media segment delivery. The key is that the origin must return correct partial responses and consistent metadata.

### 6.3 What Cloudflare does not solve

Cloudflare does not magically provide:

- a persistent database,
- ffmpeg,
- a background worker,
- the catalog files,
- authentication,
- database migrations,
- a durable local filesystem,
- the current development database contents.

Those remain application/deployment responsibilities.

---

## 7. Cloudflare Containers: the important 2026 nuance

The statement “Cloudflare cannot run Docker” is no longer categorically true.

Cloudflare Containers are now generally available on the Workers Paid plan. They can run Linux container images with arbitrary runtimes as part of a Workers application. A Worker receives the request and routes it into the container. This can, in principle, include Ruby/Rails.

However, they are not equivalent to a normal VPS:

- container disk is ephemeral by default,
- instances can sleep and later restart from a fresh image filesystem,
- host restarts can move instances,
- durable data requires snapshots, object storage, external services, or another persistence design,
- Workers/Durable Objects are part of the request/lifecycle model,
- very large preloaded media trees make images/deploys unwieldy,
- SQLite-on-local-disk is a poor fit unless the persistence model is carefully redesigned.

For VAMP specifically, this is possible but not yet attractive as a first deployment path. The app assumes normal Rails infrastructure:

- SQLite database files under `storage/db`,
- generated media under `storage/triptych`,
- public audio under `public/audio`,
- ffmpeg/ffprobe binaries,
- Solid Queue execution,
- local filesystem paths throughout the engine.

A Cloudflare Containers version would probably need:

1. external database or a very deliberate SQLite replication/snapshot strategy,
2. media moved to R2/object storage,
3. generated HLS segments either treated as disposable cache or persisted to object storage,
4. job lifecycle redesigned for sleeping containers,
5. a cleaned-up production Docker image.

Cloudflare even documents a “static frontend, container backend” pattern. That may be a future end-state for multiplex/Triptych, but it is a real architecture project rather than a quick deployment trick.

---

## 8. Current deployment blockers in VAMP

There is a production-looking `Dockerfile` and `config/deploy.yml` in the VAMP root, but they should be treated as scaffolding, not proof that deployment currently works.

Key blockers discovered by inspection:

### 8.1 Local absolute path gems

The host `Gemfile` depends on many paths outside the repository, for example:

```text
/home/scott/projects/2026/LIBS/REG
/home/scott/projects/2026/LIBS/CREEPER
/home/scott/projects/2026/ALTS/savvy_openrouter-master
...
```

A Docker build cannot resolve those absolute paths inside the container unless the dependencies are vendored into the build context or published as gems and the paths are changed.

### 8.2 No `.dockerignore`

No `.dockerignore` exists in the VAMP root. A naive Docker build context may include huge local trees such as:

- `public/` at about 2.6 GB,
- `storage/`,
- `tmp/`,
- nested `node_modules/`,
- vendored apps and caches.

Even if the build technically succeeds, this makes the image/build process unnecessarily large and dangerous.

### 8.3 Production database configuration appears incomplete

`config/database.yml` defines development and test database groups, but no obvious production primary/cache/queue/cable database sections. Meanwhile production enables Solid Cache, Solid Queue, and Solid Cable and expects those database connections.

### 8.4 ffmpeg/ffprobe are not installed in the Dockerfile

Triptych's segmentation/waveform/media pipeline expects ffmpeg/ffprobe. The Dockerfile installs basic SQLite/curl/build dependencies but does not install ffmpeg. Simple static MP3 radio playback may not need segment rendering, but the broader Triptych engine does.

### 8.5 Application data is not deployment data

Even if the app boots, `/trip/radio` depends on local database rows:

- playlist lanes,
- playlist items,
- audio profile references,
- breaks,
- catalog metadata.

Those live in the current development SQLite/object data, not in a clean production seed. A deployment must either migrate/import this state deliberately or provide an export/seed process.

### 8.6 Media files are local and not git-tracked

The VAMP `.gitignore` ignores `public/`, `storage/`, `vendor/`, and `engines/`. The media catalog is therefore not something a normal git-based deployment would receive automatically. It must be supplied through a volume, object storage, a build artifact, or a sync process.

### 8.7 Authentication and public safety

As noted above, exposing the app publicly without an auth/access layer is risky. This is a product blocker before being a hosting blocker.

---

## 9. Caching, range requests, and media delivery

### 9.1 Static MP3s

Cloudflare caches common static extensions including MP3 by default when responses are cacheable. For production static assets, the best pattern is content-versioned URLs plus long-lived immutable cache headers.

The current multiplex `_headers` file uses:

```text
/music/*      Cache-Control: public, max-age=86400, immutable
/assets/*     Cache-Control: public, max-age=86400
/artwork/*    Cache-Control: public, max-age=86400
/album.json   Cache-Control: no-cache
```

That is a sensible start, but if files are ever replaced in place under the same filenames, immutable caching can serve stale content. Content hashing solves this.

### 9.2 Pages range behavior

Pages currently returns `200` rather than `206` for range requests. This is why multiplex performs full-file fetches into blob URLs. If media moves to R2 or a Rails/Cloudflare origin, verify actual `Range` behavior rather than assuming it matches Pages.

Cloudflare's CDN terms also distinguish ordinary website acceleration from serving video and other large media through the proxy. Music/audio is a gray area rather than an automatic prohibition, but a truly public streaming deployment should be checked against the current service terms. R2 or an explicitly media-capable Cloudflare product is safer as the long-term distribution layer. This is not a blocker for a private demo tunnel.

### 9.3 Rails/HLS responses

The HLS playlist endpoints correctly use no-cache behavior because playlists reflect mutable session/splice state. Triptych's stream controller passes `range: true` to Rails file serving for media bytes, so the Rails origin can emit proper partial responses where the path is implemented. Verify those responses through the final proxy/cache chain rather than assuming local behavior survives unchanged. Segments and init files are more cacheable in principle, but their cache keys must be safe.

Triptych segment paths are deterministic by take/mode/sequence, while the render recipe/version can change. If the same URL can produce different bytes after a pipeline upgrade, long-lived immutable caching is unsafe unless one of the following is true:

- the recipe/version is included in the URL,
- stale cache entries are purged,
- segment paths become content-addressed,
- cache TTLs stay conservative.

### 9.4 CORS and Web Audio

Multiplex sets `audio.crossOrigin = 'anonymous'` and also fetches audio into blobs. If audio moves from same-origin Pages paths to a different host such as an R2 custom domain, correct CORS response headers are required.

This is easy to overlook because ordinary `<audio src>` playback can sometimes appear to work cross-origin, while Web Audio analysis/manipulation or fetch-based loading fails or is silenced without CORS approval.

Options:

- configure CORS on R2 for the consuming origins,
- serve media through the same hostname as the app,
- use a Worker/proxy path such as `/media/*` that maps to object storage.

---

## 10. Observed multiplex/VAMP asset overlap

A content-hash comparison was run between:

```text
vendor/multiplex/public/music
/home/scott/projects/2026/PRJ/HQ/DOMAIN/VAMP/public/audio/catalog
```

Observed inventory:

| Collection | MP3 count | Approx size |
|---|---:|---:|
| multiplex `public/music` | 62 | ~333 MB |
| VAMP `public/audio/catalog` | 67 | ~357 MB |
| VAMP legacy/duplicate `public/catalog` | not fully counted here | ~338 MB |
| VAMP `public/audio/ALTS` | 164 files total | ~1.9 GB |

Content overlap:

- **61 of 62** multiplex MP3 payloads have an exact content match somewhere in the VAMP catalog.
- **61 of 67** VAMP catalog MP3 payloads have an exact content match somewhere in multiplex.
- Only one multiplex payload lacks an exact VAMP match:
  - `9-Next Move's on You/next_moves_on_you-5.mp3` (~5.92 MiB)
- Six VAMP payloads lack an exact multiplex match:
  - `0-PREVIEWS/Dusty_Horizon_Serenade.mp3`
  - `2-Rumination Blues/rumination_blues-5.mp3`
  - `6-Eurydice/eurydice-6.mp3`
  - `7-Blind Love Atheist/blind_love_atheist-4.mp3`
  - `7-Blind Love Atheist/blind_love_atheist-5.mp3`
  - `9-Next Move's on You/next_moves_on_you-5.mp3` (~6.16 MiB, different bytes from the multiplex file of the same normalized name)

The file trees are therefore already close, but not cleanly synchronized.

### 10.1 Naming hazards

Many exact content matches have different filenames or capitalization. Examples include:

```text
multiplex: 12-Contrition/Contrition-1.mp3
VAMP:      12-Contrition/contrition-1.mp3

multiplex: 4-Whiskey Sour/Whiskey Sour-1.mp3
VAMP:      4-Whiskey Sour/whiskey_sour-1.mp3

multiplex: 14-The Gondolier/The Gondolier (S9)-2.mp3
VAMP:      14-The Gondolier/the_gondolier-2.mp3
```

More suspiciously, cross-name matches in previews include:

```text
multiplex 0-PREVIEWS/In_Between.mp3
== VAMP    0-PREVIEWS/Meantime-1.mp3

multiplex 0-PREVIEWS/Meantime-1.mp3
== VAMP    0-PREVIEWS/in-between-5.mp3
```

That may be intentional renaming, a historical accident, or a mislabeling bug. It should be reviewed manually before any automated sync treats names as truth.

### 10.2 Audio quality is not equivalent even when content matches

The inspected multiplex MP3s are low-bitrate transcodes — commonly 64 kbps / 48 kHz — created for the static prototype. A byte-identical match proves that VAMP and multiplex contain the same payload, but it does not mean the payload is the best available master. A sync tool should never overwrite a higher-quality VAMP/original file merely because a multiplex file has a cleaner name. Record bitrate, sample rate, encoder/provenance, duration, and SHA-256 before deciding directionality.

### 10.3 Do not sync all of `public/`

VAMP's `public/` tree is about 2.6 GB because it includes much more than the current catalog. The correct synchronization scope is probably the curated catalog/album edition, not the entire public tree.

---

## 11. Asset synchronization design

### 11.1 Separate the three kinds of synchronization

It helps to split “sync assets” into three different problems:

1. **Binary media files** — MP3s, artwork, tuner static, windshield plates.
2. **Catalog metadata** — title, duration, variation, artwork, scene, sync offsets, provenance.
3. **Application behavior** — multiplex synchronized variations versus Triptych lanes/albums/HLS.

Binary sync is relatively easy. Behavior-level sync is not just file copying.

### 11.2 Use content hashes as identity

The overlap analysis shows why filenames are unreliable identifiers. A better canonical record is:

```json
{
  "sha256": "...",
  "bytes": 6205033,
  "duration_sec": 243.12,
  "content_type": "audio/mpeg",
  "canonical_title": "Next Move's On You",
  "variation_key": "v5",
  "source_paths": [
    "public/audio/catalog/9-Next Move's on You/next_moves_on_you-5.mp3"
  ],
  "distribution_key": "media/sha256/ab/cd/abcdef....mp3"
}
```

With content addressing:

- duplicates across names are stored once,
- immutable caching is safe,
- renames do not create false differences,
- changed bytes are obvious,
- multiplex and VAMP can reconcile without trusting capitalization or directory names.

### 11.3 Recommended source-of-truth split

A pragmatic initial split:

- **VAMP catalog/profiler:** source of truth for which audio payloads exist and what analysis metadata they have.
- **`multiplex_horizons_config.yaml`:** source of truth for curated multiplex album semantics: variation order, labels, artwork, scene data, sync offsets.
- **generated `album.json`:** build artifact, not canonical truth.
- **R2 or another object store:** distribution storage for public binary assets.
- **Triptych database:** operational realization of works/takes/lanes/albums/feedback inside VAMP.

This avoids pretending either app currently owns everything.

### 11.4 Schema mismatch to resolve explicitly

Multiplex model:

```text
Album
  -> Tracks
    -> activeVariations v1..v9
      -> stem URL per variation
      -> artwork per variation
      -> syncOffsets
      -> scene metadata
```

Triptych models several related but different concepts:

```text
Work
  -> Takes (often covers/variations)
    -> Sections/Segments/Stems

Album
  -> AlbumTracks
  -> AlbumVariants A/B/C only

PlaylistLane
  -> Items pointing at file_path/audio_profile
```

The mismatch is important:

- multiplex supports variation keys `v1` through `v9` conceptually;
- `Triptych::AlbumVariant` currently allows only `A`, `B`, and `C`;
- playlist lanes are linear sequences, not synchronized parallel renditions;
- multiplex expects simultaneous playback positions across variations with sync offsets;
- Triptych's HLS session system has a different take/splice model.

Therefore a sync adapter can absolutely export files and metadata, but perfect behavioral parity requires either expanding Triptych's variant model or accepting a reduced mapping.

### 11.5 R2 as the shared distribution layer

The clean Cloudflare-oriented media design is:

```text
                  +-------------------+
                  | canonical manifest |
                  +-------------------+
                           |
        +------------------+------------------+
        |                                     |
  VAMP/Triptych importer              multiplex album builder
        |                                     |
        +-------------> R2 bucket <-----------+
                           |
                  public custom domain
                           |
              immutable versioned media URLs
```

Benefits:

- Pages no longer has to carry a 333+ MB media bundle in every deployment.
- VAMP does not need to serve all public media bandwidth directly.
- Both apps can reference the same immutable payloads.
- metadata can evolve independently from binary storage.
- large files avoid the Pages 25 MiB-per-file ceiling.

R2 public buckets can be exposed through a custom domain, which also enables Cloudflare caching/WAF/access controls. The `r2.dev` public development URL is not the production-grade path.

### 11.6 Alternative simpler design

If the goal is only to keep the prototype and VAMP aligned locally, an intermediate step is enough:

1. write a Ruby reconciliation script,
2. scan both trees,
3. compare SHA-256, size, duration, normalized song key, and variation suffix,
4. produce a report of exact matches, renames, missing files, and conflicts,
5. copy only explicitly approved missing files into multiplex,
6. regenerate `album.json`,
7. deploy Pages.

That is much less work than R2, but it does not solve bandwidth, duplication, or public production architecture.

---

## 12. Recommended path

### Phase 0 — private demo, little or no code

Use ngrok or a Wrangler Quick Tunnel against the locally running VAMP server.

Best current command path:

```bash
cd /home/scott/projects/2026/PRJ/HQ/DOMAIN/VAMP
bin/rails server -p 3000
```

Then either:

```bash
ngrok http 3000
```

or:

```bash
cd engines/triptych-engine/vendor/multiplex
./node_modules/.bin/wrangler tunnel quick-start http://localhost:3000 --allowed-mail you@example.com
```

Use:

```text
<generated-url>/trip/radio
```

Do this only for trusted testing until an access boundary exists.

### Phase 1 — stable private sharing

Create a named Cloudflare Tunnel on a domain you control:

```text
radio.yourdomain.com -> http://localhost:3000
```

Protect it with Cloudflare Access or equivalent. This gives a durable share URL without Dockerizing or migrating anything. The tradeoff is that the workstation must stay on.

### Phase 2 — clean up asset identity

Before building more hosting infrastructure:

1. decide whether VAMP or multiplex owns each metadata field,
2. create the content-hash manifest,
3. resolve the preview naming anomalies,
4. decide whether the six VAMP-only files should enter multiplex,
5. decide whether the one multiplex-only `next_moves_on_you-5` payload is newer/older/obsolete,
6. stop using filename-only matching.

### Phase 3 — productionize conventional Rails first

For a real always-on VAMP/Triptych deployment, the least exotic path is:

- VPS or container host,
- Kamal or equivalent Docker deployment,
- persistent volumes for database and generated storage,
- object storage or explicit media volume for catalog audio,
- Cloudflare DNS/proxy/CDN/WAF/Access in front,
- authentication before public exposure.

Before that can work, fix the Docker/production blockers listed above.

### Phase 4 — consider Cloudflare-native decomposition later

A future Cloudflare-native target could be:

```text
Pages/Workers static frontend
  + R2 media storage
  + Workers for auth/manifest/proxy/cache logic
  + optional Cloudflare Container running a narrowed Rails/media API
```

That architecture is legitimate, especially now that Containers are GA, but it should be an intentional migration rather than the first attempt to share the radio.

---

## 13. Sources

### Repository evidence

- `vendor/multiplex/package.json` — scripts and dependencies, including Wrangler.
- `vendor/multiplex/vite.config.ts` — static public-copy behavior and multi-page build.
- `vendor/multiplex/scripts/deploy_pages.rb` — retrying `wrangler pages deploy` wrapper.
- `vendor/multiplex/scripts/upload_pages_assets.mjs` — custom serialized Pages direct-upload implementation.
- `vendor/multiplex/scripts/generate_album_json.rb` — YAML/music-to-`album.json` generator.
- `vendor/multiplex/public/_headers` — static cache headers.
- `vendor/multiplex/CHECKPOINT.md` — deployment workflow, production URL, range-request workaround, gotchas.
- `vendor/multiplex/src/services/storageService.ts` — IndexedDB/localStorage/Firestore/bundled album behavior.
- `vendor/multiplex/src/services/driveService.ts` — client-side Google Drive audio retrieval.
- `vendor/multiplex/src/RadioApp.tsx` — full-file blob loading for URL stems.
- `vendor/multiplex/src/services/audioEngine.ts` — synchronized variation playback and `crossOrigin = 'anonymous'`.
- `engines/triptych-engine/lib/triptych/engine.rb` — Triptych inline routes.
- `/home/scott/projects/2026/PRJ/HQ/DOMAIN/VAMP/config/routes.rb` — host mount at `/trip`.
- `engines/triptych-engine/app/controllers/triptych/radio_controller.rb` — radio page and tuning static.
- `engines/triptych-engine/app/controllers/triptych/radio_feedback_controller.rb` — feedback/listen write endpoints.
- `engines/triptych-engine/app/controllers/triptych/streams_controller.rb` — HLS playlist/init/segment serving.
- `engines/triptych-engine/app/controllers/triptych/albums_controller.rb` — album playback and HLS manifest endpoints.
- `engines/triptych-engine/lib/triptych/playlists/item.rb` — static public URL derivation.
- `engines/triptych-engine/lib/triptych/radio/schedule.rb` — lane/break schedule slots.
- `/home/scott/projects/2026/PRJ/HQ/DOMAIN/VAMP/app/javascript/controllers/radio_player_controller.js` — browser audio and feedback behavior.
- `/home/scott/projects/2026/PRJ/HQ/DOMAIN/VAMP/Dockerfile` — current production-image scaffold.
- `/home/scott/projects/2026/PRJ/HQ/DOMAIN/VAMP/config/deploy.yml` — current Kamal scaffold.
- `/home/scott/projects/2026/PRJ/HQ/DOMAIN/VAMP/config/database.yml` — missing production database sections at inspection time.
- `/home/scott/projects/2026/PRJ/HQ/DOMAIN/VAMP/Gemfile` — external absolute-path gem dependencies.

### Cloudflare documentation consulted

- Pages Functions: <https://developers.cloudflare.com/pages/functions/>
- Pages limits: <https://developers.cloudflare.com/pages/platform/limits/>
- Pages serving behavior: <https://developers.cloudflare.com/pages/configuration/serving-pages/>
- Quick Tunnels: <https://developers.cloudflare.com/tunnel/get-started/quick-tunnels/>
- Tunnel routing: <https://developers.cloudflare.com/tunnel/concepts/routing/>
- Cloudflare cache default behavior: <https://developers.cloudflare.com/cache/concepts/default-cache-behavior/>
- Cloudflare range request behavior: <https://developers.cloudflare.com/cache/reference/range-requests/>
- R2 public buckets: <https://developers.cloudflare.com/r2/buckets/public-buckets/>
- Cloudflare Containers overview: <https://developers.cloudflare.com/containers/>
- Cloudflare Containers FAQ: <https://developers.cloudflare.com/containers/faq/>
- Cloudflare Containers static frontend/container backend pattern: <https://developers.cloudflare.com/containers/examples/container-backend/>

### Local environment observations

- `cloudflared` is not installed globally on this machine.
- `ngrok` is installed globally: version 3.39.13.
- multiplex has Wrangler 4.168.0 locally under `node_modules`.
- `wrangler tunnel quick-start --help` works locally and shows `--allowed-mail` support.
