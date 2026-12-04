---
type: punchlist
name: listener-feedback-punchlist
description: Items needing operator resolution — raised during autonomous tracker work on LISTENER_FEEDBACK_TRACKER.md
date: 2026-12-03
status: active
---

# Listener Feedback — PUNCHLIST (operator attention needed)

Nothing blocking yet. Items will be appended here as they come up.

## Catalog re-run status (P0, non-blocking)

- [ ] LFB-010..013 — the LIMIT=100 re-analysis run needs verification by the operator
  per HANDOFF (spot-checks, collision review, dedup decision). Not blocking v2/B0 work.
  Status at handoff: `tmp/batch_logs/reanalyze_new2.log` was in flight; check
  `grep -c "\[complete\]" tmp/batch_logs/reanalyze_new2.log`.

## Environment

- [ ] **`engines/musicwall` missing from host Gemfile path** — VAMP Gemfile references `engines/musicwall`, but only `engines/prj/musicwall` exists. Workaround applied: symlink `engines/musicwall -> prj/musicwall` (untracked, local-only). Decide: restore musicwall properly, repoint the Gemfile, or drop the dependency. Without this the host app cannot boot at all (`bin/rails` Bundler::PathError).
- [ ] **`bundle exec rake` broken in triptych-engine** — the `leashed` gem's bin/rake shadows rake and fails with LoadError. Run test files directly: `bundle exec ruby -Itest -Ilib test/<file>.rb`.

## P-3: writers_room is broken in the host app (discovered 2026-12-04, pre-existing)
**Severity: high — blocks B2 persona provenance, B4 talk-shorts, and means the tarot player has been silently dead**

Chain of discoveries while wiring B2:
1. `WritersRoom::ApplicationRecord` connected to `writers_room_db` — a database configured in NO environment. Every WR call in the host raised `AdapterNotSpecified`.
2. WR migrations lived in the engine's `db/migrate`, but the engine only appended `db/migrate_triptych` to the host migration paths — WR tables never existed anywhere (dev primary has zero WR tables; schema.rb listing them was stale).
3. Fixed so far: WR models now use the primary connection; engine appends `db/migrate`; three latent migration bugs fixed (duplicate/unique index collisions in story_specs, memories, character_profiles, scene_reviews); migrations now run clean in dev — `WritersRoom::Project.count` works.
4. **Remaining blocker:** WR models reference framework machinery the host doesn't load — `undefined method 'source_models_from' for WritersRoom::Character` (likely more beyond it). The vendored `lib/writers_room` loads in unit tests but the host boot order or missing concern wiring differs. `Writers.persona_for` rescues and returns nil, so generation WORKS — just without persona voice/provenance.

**Needs:** operator decision — either invest in repairing WR-in-host (tarot player comes back to life too), or defer personas and let B2 run persona-less for now.

## P-4: host test-env migration hygiene (pre-existing)
Dev primary `schema_migrations` has gaps (e.g. audio_profiles versions missing despite the table existing and being in heavy use), so `db:test:prepare`/`db:prepare` cannot build a clean test database — 27 "pending" migrations then fail on already-existing tables. Integration tests ran green earlier today only because the test sqlite file already existed from a prior era. After the WR migration work, the test primary got purged and now can't rebuild. **Needs:** operator decision on reconstructing test DB hygiene (likely `db:schema:load` baseline + manual version stamping). B2 generation integration test (`test/integration/triptych/radio_break_generation_test.rb`) is written but can't run until then.

## P-1 (still open): engines/musicwall missing — symlinked to .prj copy as workaround
