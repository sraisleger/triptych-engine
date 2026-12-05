---
type: reference
name: model-guidance
description: Verified LLM (OpenRouter) and TTS (Replicate) model routing for radio content generation — dev vs production tiers
date: 2026-12-05
version: 1.0 verified-live
status: verified
---

# Model Guidance — Script Generation & Voicing

Recommendations from the Gemini conversation's final section, **verified against the live OpenRouter Models API and Replicate search on 2026-12-05**. All model IDs below exist and prices are live. This supersedes OD-2's "OpenRouter audio for now" — the transcript research plus verification shows the OpenRouter scripts + Replicate TTS split is the right architecture; darkroom/VAMP tie-in remains the eventual destination.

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
- Free-tier options that exist today: `baidu/ernie-5.5-flash-preview:free`, `recursive/flint-v1.1:free`, `nvidia/nemotron-3.5-lightning:free`.

## 2. Voice synthesis (Replicate)

Pauses, sighs, whispers, and overlapping conversational realism make or break the illusion — flat TTS ruins it. Verified model IDs and run counts (popularity proxy):

| Tier | Replicate model | Verified | Best fit |
|---|---|---|---|
| **Dev / proof-of-concept** | `minimax/speech-2.8-turbo` | 2.35M runs | fast, 300+ preset voices, emotion controls, zero-shot cloning — prototyping full episodes, rotating one-off Local Focus hosts |
| Dev fallback | `minimax/speech-2.6-turbo` | 1.4M runs | older but battle-tested |
| **Production — expressive/directed** | `inworld/realtime-tts-2` | 124k runs | inline natural-language acting cues (`[whisper]`, `[sigh]`, `[barely holding back rage]`) — **best for Yogi Watson and Quiet Between Us**; scriptwriter embeds stage directions directly |
| Production alt | `elevenlabs/v3` | 210k runs | same inline-cue capability, different voice character |
| **Production — studio fidelity** | `minimax/speech-2.8-hd` + voice cloning | 516k runs | locking recurring house voices: Dr. Julian Mercer, Juniper, Dr. Juan Gonzalez, Thomas Hunter, Yogi Watson — clone once, reuse forever |
| **Multi-speaker one-shot** | `google/gemini-3.8-flash-tts` | 47k runs | two-person conversation in a single pass with natural listener reactions — Garden Talk banter without stitching dozens of clips |

## 3. Recommended pairings

- **Dev & bulk satire:** `deepseek/deepseek-v4.1-flash-1017` + `minimax/speech-2.8-turbo` — 20 Local Focus intros, 6 sponsor spots, and a chatroom transcript for pennies.
- **Flagship emotional:** `anthropic/claude-opus-5.5` + `inworld/realtime-tts-2` (or `minimax/speech-2.8-hd` with cloned house voices) — only once a handwritten Quiet Between Us backstory is finalized.

## 4. Integration notes for triptych

- **Script generation already exists:** `Triptych::Radio::BreakWriter` uses `Triptych::LLM` (OpenRouter via SavvyOpenrouter). Tier routing = pass `model:` explicitly per break kind: `dj_intro`/`commercial` → dev/mid tier; `talk_short` (Yogi/Quiet-Between-Us-flavored) → opus tier.
- **TTS is the new piece (B3):** a `Triptych::Radio::Voicer` service hitting Replicate, storing audio at `public/audio/breaks/`, wiring `asset_path` on the Break obj — the player already handles everything downstream. Voice-per-persona mapping belongs in the persona's data (`voice_id`, `tts_model`) once writers_room personas are live (.5 phase).
- **Multi-voice scripts:** *The Quiet Between Us* and *Garden Talk* are 2–3 speaker. Gemini's integration tip: have the script agent return a JSON manifest of speaker→voice-ID mappings alongside the script, so the voicer can stitch stems and crossfade the song intro at Beat 5 automatically. That manifest shape should be designed in B3, not improvised per-script.
- **Cost tracking:** the host `inferences` table already logs model/cost/latency polymorphically — point rows at break objs rather than building parallel bookkeeping (see SCHEMA_INVENTORY §7.5).
- **OD-2 amendment needed:** original decision was "OpenRouter audio for TTS for now." OpenRouter does expose audio endpoints, but the verified Replicate TTS ecosystem (inline acting cues especially) is materially better for this use case. Recommend: **scripts via OpenRouter, voicing via Replicate, darkroom/VAMP tie-in later** — update OD-2 in the spec decisions log when the operator confirms.
