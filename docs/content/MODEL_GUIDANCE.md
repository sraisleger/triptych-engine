---
type: reference
name: model-guidance
description: Verified LLM (OpenRouter) and TTS (Replicate) model routing for radio content generation — dev vs production tiers
date: 2026-12-05
version: 1.0 verified-live
status: verified — dev-first routing operator-confirmed
---

# Model Guidance — Script Generation & Voicing

Recommendations from the Gemini conversation's final section, **verified against the live OpenRouter Models API, the OpenRouter TTS collection, and Replicate search on 2026-12-05**. All model IDs below exist; prices are live where listed.

**Operator directive (2026-12-05): during development use low-cost / free models as much as possible.** `nvidia/nemotron-3-ultra-550b-a55b:free` is the favored dev script model. TTS during development stays on OpenRouter's free/low-cost audio models — one API key, one client, no second provider integration until production quality matters. Replicate remains the production upgrade path; darkroom/VAMP tie-in is the eventual destination.

## Contents
1. [Script generation (OpenRouter)](#1-script-generation-openrouter)
2. [Voice synthesis (Replicate)](#2-voice-synthesis-replicate)
3. [Recommended pairings](#3-recommended-pairings)
4. [Integration notes for triptych](#4-integration-notes-for-triptych)

---

## 1. Script generation (OpenRouter)

The pipeline splits into **high-volume satire/interstitials** (Local Focus, commercials, TPPLLC chatroom drama, DJ intros) and **high-nuance emotional pieces** (The Quiet Between Us, Yogi Watson). Route by tier — bulk satire is cheap, emotional realism is worth paying for.

| Tier | Model (OpenRouter ID) | Verified cost per 1M tok (in/out) | Best fit |
|---|---|---|---|
| **Dev / bulk** | `deepseek/deepseek-v4.1-flash-1017` | ~$0.02 / $0.20 | cheapest verified — bulk Local Focus intros, sponsor ads, chatroom gossip |
| Dev alt | `deepseek/deepseek-v4.1-flash` | ~$0.05 / $0.48 | same family, non-dated alias |
| Dev alt | `openai/gpt-6-luna` | ~$0.10 / $0.50 | different vendor for variety passes |
| **Mid / workhorse** | `z-ai/glm-5.3-flash` | ~$0.15 / $0.50 | good instruction following, JSON formatting |
| Mid | `anthropic/claude-haiku-5.5` | ~$0.10 / $0.50 | strong comedic timing — Bardo and Beyond, DJ color |
| Mid | `google/gemini-3.8-flash` | ~$0.75 / $3.75 | pricier than transcript claimed; haiku/glm cover this tier cheaper |
| **Production / nuance** | `anthropic/claude-opus-5.5` | ~$4 / $20 | reserved for The Quiet Between Us — subtext, restraint, unfinished sentences |
| Prod alt | `google/gemini-3.1-pro-preview` | ~$2 / $12 | second-opinion passes on emotional scripts |

**Routing tips:**
- Pass `provider: { sort: "price" }` in OpenRouter request payloads during dev — routes to cheapest endpoint automatically.
- `Triptych::LLM` currently defaults to `nvidia/nemotron-3.5-super-vl:free` (dev-free, exists). Keep free-tier for unit/dev smoke paths; use the tiers above for real content generation. `dev_free_only?` already gates dev/test — generation of airable content should use explicit models, not the free default.
- **Dev-default script model (operator pick): `nvidia/nemotron-3-ultra-550b-a55b:free`** — verified live. Large enough for genuine persona color, free for unlimited iteration. Use for all development generation including Local Focus, commercials, Yogi Watson drafts.
- Other free-tier options that exist today: `baidu/ernie-5.5-flash-preview:free`, `recursive/flint-v1.1:free`, `nvidia/nemotron-3.5-lightning:free`.

## 2. Voice synthesis — OpenRouter first (dev), Replicate for production

**Dev routing decision (operator-confirmed 2026-12-05):** OpenRouter's audio endpoint (`POST /api/v1/audio/speech`) serves the whole development phase — one API key, and `SavvyOpenrouter` already exposes it (`client.audio.speech(...)`, gem v0.4.1 `resources/audio.rb`). No Replicate integration needed until production voicing.

From the [OpenRouter TTS collection](https://openrouter.ai/collections/text-to-speech-models) (usage-ranked, verified 2026-12-05):

| Tier | Model | Notes | Best fit |
|---|---|---|---|
| **Dev — free** | `fish-audio/s3-pro:free` | free tier | default dev voicing for everything |
| Dev — free | `fish-audio/s2.1-pro-free:free` | free tier | fallback/variety |
| Dev — free | `heygen/heygen-voice-1-turbo:free` | free tier | third option for voice variety |
| **Dev — low cost** | `hexgrad/kokoro-82m` | tiny open model, cheapest paid | bulk iteration if free tiers rate-limit |
| Dev — low cost | `google/gemini-3.8-flash-lite-tts` | lite variant of the multi-speaker model | cheap multi-speaker tests (Garden Talk) |
| **Interesting mid** | `fish-audio/drama-3` | theatrical delivery model — promising for Yogi Watson / radio drama | non-free but purpose-fit; evaluate in late dev |
| **Production** | `google/gemini-3.8-flash-tts` | multi-speaker one-shot conversations with natural listener reactions | Garden Talk, Bardo and Beyond two-hander |
| Production | `elevenlabs/eleven-v3` | inline acting cues (`[whisper]`, `[sigh]`) — same capability as Replicate's `elevenlabs/v3` | Yogi Watson, Quiet Between Us |

**Live verification update (2026-12-05):** the free variants appear in the general Models API but not in the public speech-model detail endpoint. Direct `/audio/speech` probes confirmed:

- `fish-audio/s3-pro:free` → `audio/mpeg` when `response_format: "mp3"`; `voice` may be omitted and the provider default is used. This is now the triptych dev default.
- `fish-audio/s2.1-pro-free:free` → same MP3 behavior; fallback/variety.
- `heygen/heygen-voice-1-turbo:free` → `audio/pcm;rate=44100;channels=1`; voice IDs include `bram`, `gareth`, `nadine`, `tabitha`; triptych converts this PCM to MP3 with ffmpeg when a persona selects HeyGen.

**Production upgrade path (Replicate, unchanged from transcript research):** `minimax/speech-2.8-hd` + voice cloning for locked house voices (Dr. Mercer, Juniper, Yogi Watson, Dr. Gonzalez, Thomas Hunter); `inworld/realtime-tts-2` for directed acting. Defer until scripts are finalized — no reason to integrate a second provider during development.

## 3. Recommended pairings

- **Dev everything:** `nvidia/nemotron-3-ultra-550b-a55b:free` + `fish-audio/s3-pro:free` — zero-cost iteration on the entire pipeline: scripts, voicing, FFmpeg stitching, player behavior.
- **Dev quality check / mid:** `z-ai/glm-5.3-flash` or `claude-haiku-5.5` + `fish-audio/drama-3` — occasional paid passes to sanity-check what production will feel like.
- **Flagship emotional:** `anthropic/claude-opus-5.5` + `elevenlabs/eleven-v3` (OpenRouter) or `inworld/realtime-tts-2` (Replicate) — only once a handwritten Quiet Between Us backstory is finalized.

## 4. Integration notes for triptych

- **Script generation already exists:** `Triptych::Radio::BreakWriter` uses `Triptych::LLM` (OpenRouter via SavvyOpenrouter). Tier routing = pass `model:` explicitly per break kind: `dj_intro`/`commercial` → dev/mid tier; `talk_short` (Yogi/Quiet-Between-Us-flavored) → opus tier.
- **TTS is the new piece (B3):** a `Triptych::Radio::Voicer` service hitting **OpenRouter `client.audio.speech`** in dev (Replicate behind the same interface later), storing audio at `public/audio/breaks/`, wiring `asset_path` on the Break obj — the player already handles everything downstream. Voice-per-persona mapping belongs in the persona's data (`voice_id`, `tts_model`) once writers_room personas are live (.5 phase).
- **Multi-voice scripts:** *The Quiet Between Us* and *Garden Talk* are 2–3 speaker. Gemini's integration tip: have the script agent return a JSON manifest of speaker→voice-ID mappings alongside the script, so the voicer can stitch stems and crossfade the song intro at Beat 5 automatically. That manifest shape should be designed in B3, not improvised per-script.
- **Cost tracking:** the host `inferences` table already logs model/cost/latency polymorphically — point rows at break objs rather than building parallel bookkeeping (see SCHEMA_INVENTORY §7.5).
- **OD-2 amendment CONFIRMED by operator (2026-12-05)** with a dev-first refinement: voicing goes through **OpenRouter audio** (free fish-audio/heygen tiers) during development; Replicate (`minimax/speech-2.8-hd` cloning, `inworld/realtime-tts-2`) is the production upgrade path behind the same Voicer interface; darkroom/VAMP tie-in later. One provider integration covers the entire dev phase.
