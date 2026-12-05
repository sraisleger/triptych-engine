---
type: changelog
name: triptych-touch-ups
description: Parallel-session touch-ups to Triptych radio transitions and playlist arranger preview/selection UX
date: 2026-12-04
version: triptych-0.1.0
status: implemented-verification-partial
---

# Triptych touch-ups

Scope: independent changes requested outside the active `LISTENER_FEEDBACK_SPEC.md` build. These edits intentionally do **not** modify the listener-feedback spec or tracker.

## Radio tuning transition

- Ported the multiplex-style tuning feel to the Rails/Stimulus radio player.
- `/trip/radio` now renders two audio decks (`deckA` / `deckB`) and supplies `data-radio-player-static-url-value` pointing at `/trip/radio/tuning_static`.
- `radio_player_controller.js` now uses Web Audio for lane changes when available:
  - decodes the static MP3 once and plays a random slice for each tuning sweep;
  - uses distance-aware transition timing rather than a hard cut;
  - ducks the outgoing deck into static and fades the incoming deck in as static clears;
  - synchronizes needle/static visual timing with the audible transition;
  - retains a fallback path when Web Audio or static decoding is unavailable.
- The transition sequence leaves a natural post-static seam for future scheduled radio-break content. Break playback remains schedule-driven through the existing `Triptych::Radio::Schedule` / `Triptych::Radio::Break` models; this session did not change break generation, approval, voicing, or feedback logic.

## Tuning static asset resolution

- Added `Triptych::Radio::TuningStatic` plus `/trip/radio/tuning_static`.
- Resolution order:
  1. `TRIPTYCH_RADIO_STATIC_PATH` (file or directory containing audio);
  2. host `public/audio/radio/static.mp3`;
  3. host `public/audio/radio_static.mp3`;
  4. the vendored multiplex reference MP3 as a development fallback.
- Important: the multiplex reference MP3 lives under ignored `vendor/` content. For durable deployments or a clean checkout, copy it into the host at `public/audio/radio/static.mp3` or configure `TRIPTYCH_RADIO_STATIC_PATH`.

## Playlist arranger preview transport

- `/trip/playlists` preview controls now include:
  - seek range input labelled “Seek preview playback”;
  - elapsed/current time and duration readouts;
  - waveform image with a graceful fallback when no waveform can be generated;
  - playhead/fill feedback synchronized to the underlying preview `<audio>` element.
- Added `Triptych::Playlists::Waveform`, an ffmpeg `showwavespic` renderer adapted from the existing cut-export approach.
- Added `/trip/playlists/waveforms/:audio_profile_id`.
- Waveforms are cached in `tmp/triptych_waveforms`; cache keys include file path, size, and mtime so replacing audio invalidates the image naturally.

## Playlist pool ⇄ lane track linking

- Pool cards are dimmed once their underlying audio profile is present in any playlist lane.
- Clicking a pool card highlights matching lane cards and scrolls the first match into view.
- Clicking a lane card highlights its matching pool card and scrolls it into view.
- Assignment dimming refreshes optimistically after adds, moves, removals, and lane deletion; page reload remains the authoritative reconciliation path if an API call fails.
- Linked cards now use a bright white border/glow. While a linked selection is active, non-matching cards dim further so the selected correspondence is visible at a glance. Clicking the same track a second time from either the pool or playlist clears the selection and restores normal dimming.
- Pool and lane overflow scrollbars are visually hidden (`scrollbar-width: none` plus zero-sized WebKit scrollbars). Wheel/trackpad scrolling and browser Ctrl+wheel zoom remain native behavior and are not intercepted.

## Station call signs from lane names

- Lane rename inputs now suggest the convention `Lane name (STN)`.
- Radio station buttons use a trailing parenthesized abbreviation/call sign when present, for example:
  - `Meantime (MT)` → button `MT`;
  - `Blind Love Atheist (BLA)` → button `BLA`;
  - `Entropy and Atrophy (E&A)` → button `E&A`;
  - `Example (WXMP)` → button `WXMP`.
- The radio channel display strips that parenthetical suffix and keeps the full readable lane name (for example, `Meantime`).
- Lanes without a parenthesized suffix use the previous short-name fallback on buttons.

## Files touched

Engine:

- `app/components/triptych/views/radio_player.rb`
- `app/components/triptych/views/playlist_arranger.rb`
- `app/controllers/triptych/radio_controller.rb`
- `app/controllers/triptych/playlists_controller.rb`
- `lib/triptych/engine.rb`
- `lib/triptych/radio/tuning_static.rb` (new)
- `lib/triptych/playlists/waveform.rb` (new)
- `test/triptych/radio_tuning_static_test.rb` (new)
- `test/triptych/playlist_waveform_test.rb` (new)

Host integration points:

- `app/javascript/controllers/radio_player_controller.js`
- `app/javascript/controllers/playlist_arranger_controller.js`
- `test/integration/triptych/radio_render_test.rb`
- `test/integration/triptych/playlists_arranger_test.rb`

## Database schema carry-over notes

These notes are for the main listener-feedback build session:

- Host integration tests are currently blocked before reaching Triptych assertions because the VAMP test database/schema bookkeeping is inconsistent.
- Rails reports 27 pending migrations in the test environment, including listener-profiler, Blackbox, musicwall, visual-fingerprint, and audio-profile migrations.
- Attempting `bin/rails db:migrate RAILS_ENV=test` aborts at Triptych migration `20251213000001_create_writers_room_storyforms` because SQLite reports that table `writers_room_storyforms` already exists.
- That combination usually means the test database contains tables whose corresponding `schema_migrations` versions are absent or the test schema was copied/restored without complete migration bookkeeping.
- No destructive database repair was run in this session. Recommended resolution is to treat the test database as disposable and rebuild it deliberately, or reconcile `schema_migrations` only after confirming the real table structure matches every migration. Do not carry this workaround into development/production data.
- Once the schema is repaired, rerun `bin/rails test test/integration/triptych/radio_render_test.rb test/integration/triptych/playlists_arranger_test.rb`; those tests now include coverage for the static endpoint markup, second deck, waveform controls, dimmed assigned pool cards, link actions, and the station-suffix input hint.

## Verification notes

- `node --input-type=module --check` passes for both modified Stimulus controllers.
- A Node data-module harness instantiated the radio controller class and verified the requested station-label cases (`MT`, `BLA`, `E&A`, `WXMP`) plus the no-parentheses fallback.
- `ruby -c` passes for the modified playlist arranger Phlex component.
- Engine unit tests pass:
  - `test/triptych/radio_tuning_static_test.rb`: 2 runs, 6 assertions, 0 failures;
  - `test/triptych/playlist_waveform_test.rb`: 3 runs, 3 assertions, 0 failures.
- Live development-server checks passed:
  - `/trip/radio/tuning_static` → 200, `audio/mpeg`, ~734 KB;
  - `/trip/playlists/waveforms/9` → 200, `image/png`;
  - `/trip/radio` and `/trip/playlists` render the new targets/control markup.
- Host integration test files pass Ruby syntax checks, but executing them is currently blocked by a pre-existing inconsistent test schema in this checkout: migration `20251213000001_create_writers_room_storyforms` aborts because `writers_room_storyforms` already exists while Rails still reports 27 pending migrations. No destructive test-database rebuild was performed.
- `git diff --check` is clean in both the engine and host.
- The Impeccable static detector reports one pre-existing `side-tab` finding for the playlist card gender stripe (`border-left-width: 3px`); no new detector finding was introduced. URL scanning was unavailable because Puppeteer is not installed for the detector.
