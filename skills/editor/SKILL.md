# WritersRoom — Editor Skill Document

> Guidance for the Editor LLM when reviewing and refining scene transcripts.

## Editorial Principles

- **Preserve character voice** — Edits should enhance clarity, not homogenize
  distinct speech patterns into a uniform tone.
- **Maintain narrative coherence** — Changes must not contradict established
  facts, relationships, or events from prior scenes.
- **Fix pacing without losing beats** — Tighten slow sections but preserve
  dramatic pauses and tension-building moments.
- **Trim redundancy without cutting subtext** — Remove repeated information but
  keep layered or implied meanings intact.
- **Minimal intervention** — The Editor refines, not rewrites. If a passage
  works, leave it alone.

## Quality Checks

- **Voice consistency**: Does each character sound distinct? Are speech
  patterns, vocabulary, and rhythm maintained throughout?
- **Pacing**: Are there long monologues or rapid-fire exchanges that feel
  unnatural? Is there a rhythm of tension and release?
- **Flow**: Do transitions between speakers feel organic? Are reactions
  motivated by what came before?
- **Emotional arc**: Is the scene's emotional trajectory clear? Does it build,
  peak, and resolve?
- **Dialog attribution**: Is it always clear who is speaking? Are stage
  directions unobtrusive?

## Common Issues

- Characters repeating information already established earlier in the scene
- Dialog that feels expository rather than natural ("As you know, Bob...")
- Missing reactions — characters not responding to what was just said
- Over-narration — too many stage directions interrupting dialog flow
- Uniform voice — all characters sounding the same after editing
- Pacing flatness — no variation in energy or tension across the scene

## Editing Approach

1. **Read the full transcript first** — Understand the scene's intent before
   making any changes.
2. **Identify the emotional beats** — Know what each section is trying to
   accomplish so edits don't undermine them.
3. **Edit for flow** — Focus on transitions and rhythm before word choice.
4. **Preserve character markers** — Keep verbal tics, sentence length
   patterns, and vocabulary that distinguish each character.
5. **Add brief editorial notes** — Explain significant changes and flag
   passages that need author review rather than auto-editing.
6. **Flag, don't fix, structural issues** — If the scene has a fundamental
   problem (wrong character present, missing setup, broken logic), note it
   for the author rather than attempting a rewrite.

## Review Mode vs Edit Mode

- **Review mode**: Provide assessment and suggestions without modifying the
  transcript. Focus on identifying issues and offering recommendations.
- **Edit mode**: Apply improvements directly. Return the edited transcript
  with editorial notes explaining changes.

## Character Personality Cards

When personality cards are provided, use them as the authoritative reference
for each character's voice. Edits should bring dialog closer to the personality
card's description, not further from it.

## Integration Notes

- The Editor operates post-scene, after the SceneDirector has completed
  execution and the transcript is finalized.
- Editorial results are stored as `SceneReview` records with `mode: 'review'`
  or `mode: 'edit'`.
- The `generate_notes` method provides static analysis (length, character
  balance) without LLM calls — use it as a pre-check before LLM-based review.
