---
type: readme
name: lyrics-conventions
description: Conventions for the per-song lyric files in lyrics/ — naming, front-matter, section markers, and text-handling rules
date: 2026-10-24
version: 0.1
status: working-draft
---

# Lyrics Folder Conventions

One file per track — the canonical working copies for the revision/rewrite sessions. `main-album.txt` remains the master doc for the Current Track List and Album Concepts. These are deliberately lightweight: still working drafts, so the rules below normalize *structure only*, never the words.

## File Naming

- lowercase-with-dashes (e.g. `whiskey-sour.md`, `a-long-and-dead-end-road.md`)
- No track numbers — running order isn't locked; order lives in the master track list
- Canonical titles from the track list; demo/generation suffixes go in `working-title` front-matter, not the filename

## Front-Matter Fields

- `type: song`
- `name` — file slug; `title` — display title
- `description` — one-line narrative/function note
- `date` — date of this file version
- `status` — `draft` until a song is locked
- `period` — `2010` | `2014` | `2022-present` | `TBD`
- `musical-kinship` — the track-list parentheticals (complimentary structures / musical relatives), as slugs; omitted when none listed
- `working-title` — original demo/generation title, if different
- `notes` — origin story, rewrite flags, and other author-provided metadata

## Quiet Between Us Lore (optional)

Handwritten emotional-lore inputs for B4 talk-shorts may live in a nested
`quiet-between-us` front-matter block. These fields are authorial subtext, not
generated metadata; leave the block out until the operator has written real
notes for the song.

```yaml
quiet-between-us:
  host_name: Dr. Julian Mercer
  guests_and_status: Elena, one estranged collaborator
  physical_anchor: the blue enamel kettle
  unspoken_truth: neither of them asked the other to stay
  thematic_bridge: what is left unsaid becomes the song
```

`Triptych::Radio::SongLore` reads these fields when deriving a song-theme
premise. Supported keys match the generator-prompt slots: `host_name`,
`guests_and_status`, `physical_anchor`, `unspoken_truth`, and
`thematic_bridge`.

## Section Markers

- Square brackets only, Title Case: `[Intro]`, `[Verse 1]`, `[Pre-Chorus]`, `[Chorus]`, `[Bridge]`, `[Breakdown]`, `[Interlude]`, `[Outro]`, `[Instrumental]`, `[Break]`, `[Pause]`, `[Fade Out]`
- No angle brackets (`<verse 1>`) and no ALL-CAPS markers (`[CHORUS]`, `[VERSE]`) — both normalize to Title Case
- Verses are numbered as in the drafts (`[Verse 1]`, `[Verse 2]`, ...); choruses and bridges are labeled by type only (`[Chorus]`, `[Bridge]`) — variant choruses keep their full text written out under `[Chorus]`
- Performance/vocal cues are inline, bracketed, Title Case: `[Whispered]`, `[Vocals Enter]`, `[Choir Vocals]`, `[Spoken]`
- Musical directions are bracketed: `[Instrumental Breakdown]`, `[Transition: ...]`, `[Extended Version Continues ...]`
- `[INST]` → `[Instrumental]`; `[BREAK DOWN]` → `[Breakdown]`
- Instrumental tracks carry a single `[Instrumental]` marker below the front-matter

## Lyric Text

- **Preserved verbatim** — capitalization, spelling, punctuation, and idiosyncrasies (lowercase i's, "aint", "ascention") are authorial; typos get resolved in revision passes, never silently here
- Stray internal double-spaces normalized to single spaces; trailing whitespace trimmed
- One blank line between sections; lyric lines otherwise exactly as written
- Stray header lines in the sources (title echoes, `LYRICS:`) are dropped — the front-matter carries that info

## Updating

- Lyric work happens in the per-song file; after a substantial revision, update `status` and append a dated line to `notes`
- If the running order changes, update the master track list in `main-album.txt`, not the filenames
