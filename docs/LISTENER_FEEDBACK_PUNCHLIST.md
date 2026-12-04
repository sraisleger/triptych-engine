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
