---
type: punchlist
name: listener-feedback-punchlist
description: Items needing operator resolution — raised during autonomous tracker work on LISTENER_FEEDBACK_TRACKER.md
date: 2026-12-06
status: active
---

# Listener Feedback — PUNCHLIST (operator attention needed)

Spec closeout 2026-12-06: the build spec is complete except the items below.
B5 optional integrations and the follow-up content/visual work were transferred
here from the tracker; see `LISTENER_FEEDBACK_CLOSEOUT_2026-12-06.md`.

## Catalog re-run status (P0, non-blocking)

- [ ] LFB-010..013 — the LIMIT=100 re-analysis run needs verification by the operator
  per HANDOFF (spot-checks, collision review, dedup decision). Not blocking v2/B0 work.
  Status at handoff: `tmp/batch_logs/reanalyze_new2.log` was in flight; check
  `grep -c "\[complete\]" tmp/batch_logs/reanalyze_new2.log`.

## Environment

- [ ] **`engines/musicwall` missing from host Gemfile path** — VAMP Gemfile references `engines/musicwall`, but only `engines/prj/musicwall` exists. Workaround applied: symlink `engines/musicwall -> prj/musicwall` (untracked, local-only). Decide: restore musicwall properly, repoint the Gemfile, or drop the dependency. Without this the host app cannot boot at all (`bin/rails` Bundler::PathError).
- [ ] **`bundle exec rake` broken in triptych-engine** — the `leashed` gem's bin/rake shadows rake and fails with LoadError. Run test files directly: `bundle exec ruby -Itest -Ilib test/<file>.rb`.

## P-3: writers_room is broken in the host app — RESOLVED 2026-12-05 (B1.5)
**Resolved:** LFB-350/351/352 repaired the chain — vendored llm_kit namespaced as `WritersRoom::LLMKit`, accounts dropped to inert nullable refs, postgres-only query syntax ported, persona seam verified end-to-end in host dev and test. B4 talk-shorts and the tarot player both depend on this repair and are live. Original notes below for archaeology.

<details>

**Severity: high — blocks B2 persona provenance, B4 talk-shorts, and means the tarot player has been silently dead**

Chain of discoveries while wiring B2:
1. `WritersRoom::ApplicationRecord` connected to `writers_room_db` — a database configured in NO environment. Every WR call in the host raised `AdapterNotSpecified`.
2. WR migrations lived in the engine's `db/migrate`, but the engine only appended `db/migrate_triptych` to the host migration paths — WR tables never existed anywhere (dev primary has zero WR tables; schema.rb listing them was stale).
3. Fixed so far: WR models now use the primary connection; engine appends `db/migrate`; three latent migration bugs fixed (duplicate/unique index collisions in story_specs, memories, character_profiles, scene_reviews); migrations now run clean in dev — `WritersRoom::Project.count` works.
4. **Remaining blocker:** WR models reference framework machinery the host doesn't load — `undefined method 'source_models_from' for WritersRoom::Character` (likely more beyond it). The vendored `lib/writers_room` loads in unit tests but the host boot order or missing concern wiring differs. `Writers.persona_for` rescues and returns nil, so generation WORKS — just without persona voice/provenance.

**Needs:** operator decision — either invest in repairing WR-in-host (tarot player comes back to life too), or defer personas and let B2 run persona-less for now.

</details>

## P-4: host test-env migration hygiene — RESOLVED 2026-12-05
Dev primary `schema_migrations` had gaps, and the test primary could not rebuild. Resolution: dev already had all 52 migration versions stamped; the test rebuild exposed and removed the duplicate `20260627000006_create_blish_publications.rb` migration in `db/migrate_triptych` (canonical copy remains in `db/migrate`), then `bin/rails db:environment:set RAILS_ENV=test` repaired metadata and schema load stamped all 52 versions in test. Verification: `bin/rails test test/integration/triptych` — 45 runs, 229 assertions, 0 failures. Diagnostic helper: `scripts/check_lfb354_hygiene.rb` (read-only).

## P-1 (still open): engines/musicwall missing — symlinked to .prj copy as workaround

## Transferred at spec closeout (2026-12-06)

### B5 optional integrations (unstarted, optional by spec)

- [ ] **LFB-800** (S) Blish file-drop publish of approved scripts — one `transcript` book per channel, using the `BlishPublishable` pattern, not `Blish::Client`
- [ ] **LFB-801** (M) `Backbeat::ItemBridge` sibling (item + audio_profile sections); `EnergyDimension` trend → DJ tone hint. Bounded cache. Never the feedback store
- [ ] **LFB-802** (S) Optional: hydrate Backbeat `Listener` representation from Rating objs

### Follow-up content & visual work

- [ ] **Timewave playlist artwork** — currently fixed `cards/TW/virgo.jpeg` placeholder regardless of sign/card; real sign/hexagram/card mapping is open visual work
- [ ] **Write Quiet Between Us per-song lore** — the `quiet-between-us` front-matter machinery exists and premise resolution prefers it, but no lyric files carry handwritten lore yet; the full verbatim generator/casting expansion is also still open
- [ ] **Run voice auditions + assign persona voice ids** — `VAMP/scripts/audition_radio_voices.rb` renders the verified HeyGen voices + Fish default into `public/audio/voice_auditions` (manual; makes live free-tier calls); then record choices on each persona PersonalityCard `voice_profile.voice_id`

### Newly discovered during closeout assessment

- [ ] **`preview-1` and other non-song catalog rows enter generated playlists** — preview/fragment profiles are valid acoustic candidates and get selected. Part of the P0 catalog-quality thread; decide whether to filter by status/flag at the resolver pool level or clean the catalog
- [ ] **Tombstone wireless visual world** — `/trip/radio` no longer matches the Night Cyclorama world; it is deliberately the simple mobile surface now that divination players embed their own receivers. Open question: restyle, replace, or leave as the road-kit receiver
- [ ] **Dev-server hygiene** — restart the dev server after engine `lib/` changes (Zeitwerk reload does not reach everything in this host; stale long-running pumas serve old code and hold `tmp/pids/server.pid`, breaking `bin/dev`). IPv6 `localhost` listener can wedge while IPv4 (`127.0.0.1`) keeps working
- [ ] **The Left Hand Path hidden channel** — content-layer sketch (unlisted lane, dead-dial tuning trigger), explicitly post-B4, never scheduled; carried here as a reminder, not a commitment
