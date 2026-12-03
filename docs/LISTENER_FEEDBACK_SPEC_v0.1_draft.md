---
type: spec
name: listener-feedback-playlist-generation-v01-draft
description: Listener feedback capture and feedback-driven playlist generation for the triptych wireless — phased design, v1 radio port already shipped
date: 2026-12-03
version: 0.1-draft
status: superseded
note: superseded by LISTENER_FEEDBACK_SPEC.md v0.2 — kept for the original inline annotations
---

# Listener Feedback & Playlist Generation — Spec

## Context

The Tombstone radio (ported from the multiplex prototype to `/trip/radio`) was
originally built as a **listener-feedback curation instrument**: the listener
rates renditions while they play, and a playlist is "divinated" from that
reception. The v1 port ships the playback surface only — this spec designs the
feedback increment and the generation system behind it.

>> Note: This is a late addition (written after some of the replies below) because I just started to notice it while working with the playlist endpoint, but we're going to have to clean up the song/prompt matching and catalog structure, i think there was an error in the way I had the prompts parsed and matched to tracks, and there's enough mistakes that i think a re-run is going to be in order. This doesnt really affect this spec entirely, but its something that we're gonna want to fix at some point because so much of the feedback system requires that data to be a bit more accurate. I also want to filter out directions from the lyrics and reanalyze those as they may be the source of some improperly gendered tagging (the lyrics referred to a different gender than the generation parameters), and things like that. This will be worked on separately and shouldnt be 'blocking', but if you want to note a point where it should be fixed an in place before continuing (when we need something better than this 'test' data). 

## v1 — shipped (this iteration)

- `/trip/radio` — cabinet, backlit dial, band selector (= parallel playlist
  lanes), program log (= lane items as FM stations), transport, volume, grille.
- Stations map to fake FM frequencies 88.1–107.9 by index; needle tracks
  position; tuning static plays on station change.
- No persistence of listening behavior yet.
>> This looks really good and is functioning (nearly) perfectly. I'm keeping the multiplex app in prj for reference, because i think we're going to want to look at the radio dial 'transitions' and try to match that implementation a little closer, as it was a real specific 'effect' that is going to tie in with other 'developments' here. 

## v2 — feedback capture (next increment)

### Model

Feedback is per **listener × playlist item** (not per profile — the same track
in two lanes is two curatorial contexts):

```
objs type: Triptych::Feedback::Rating   (objs STI again — no new tables)
  parent_id  → the playlist item being rated
  metadata   → { rating: "up"|"down"|"fav", lane_id, audio_profile_id,
                 heard_seconds, heard_pct, completed: bool, created_at }
```

Implicit signals worth capturing in the same row: skip-within-15s is a
stronger negative than an explicit down in some curation literature; a
finished track is a weak positive. The radio already knows all of this
client-side — it just needs a POST endpoint.

>> perfect, let's capture the timecode for listener feedback as I think that will be useful data for sure, and lets add a emoji dropdown with multiple emotional expressions (that are neither positive/negative on their own, but just to tag how it hits them emotionally. for instance, a sad song can still be a liked song, even though a sad emoji has a negative connotation). And it doesnt neccessarily have to be just emotions but anything that could provide an expression of how the song makes the listener 'feel', without going overboard and overwhelming them with like 20 options. I would think 1 or 2 drop downs and less than 12 options total and no more than 8 in a dropdown. So 1x8 or 2x6 max, i'm not sure if there's enough to justify 2 separate controls, but if there is a grouping that makes sense lets add it in. 

### Radio UI additions (the original design, restored)

- Bakelite pushbuttons under the dial: **Reject / Keep / Beloved**
  (down/up/fav). Beloved = lock this rendition as the track's only candidate.
- Rating badges on program log rows (✓/✕/♥ per station).
- Session progress: "N of M stations received" + the Divinate button,
  enabled when every station has at least one rating.

### Endpoints

```
POST   /trip/radio/feedback     { item_id, rating, heard_seconds }
GET    /trip/radio/feedback     → ratings map for the current listener
```

## v3 — rendition tuning

The profiler catalog holds **variants** (Suckerpunch 1–4 etc.). When a lane
item has sibling variants, the radio gains the numbered preset row from the
original design: tune between renditions of the same song without leaving the
station. Ratings accrue per-variant, so "keep v2, reject v4" is expressible.
This is where `sections_data` becomes valuable: rendition switching can happen
**at section boundaries** rather than hard cuts.
>> Ok the big change with the variant setup is that in the current catalog, songs are hardcoded in sequence (all variants are slotted in the same sequence per album/playlist), the reason for the new playlist endpoint is so that each album, while having the same songs as the others, will be sequenced differently to tell a different story (to some degree) and to explore different song combinations and give the album a bit of a unique 'feel' when it plays back. So each playlist here should represent the 'channel', so that switching between variations just introduce a touch of static but stays on the same radio frequency while changing 'stations' tunes to an album/playlist variation and a different channel. Each album/channel/playlist will eventually be getting its own custom 'radio break' content including radio callsign spots, narrative-based talk-radio/podcast shorts, parody commercials, dj breaks (introducing songs), things of that nature. Initially these will all be 'hand-generated' and linked to specific songs (preview, followup), but eventually this will be generated using the writers_room/blish/backbeat namespace and capabilities. This is late phase consideration that doesnt need to be spec'd out completely, but i think we have a decent amount of infrastructure in place (or should) that can be tapped into here. 

Data needed: variant grouping already exists in the arranger pool
(song-folder grouping) — expose `variant_group` + `variant_ids` in item
snapshots at add-time, or resolve live from `audio_profile_id`.

## v4 — playlist generation ("Divination")

Input: ratings + profiler data. Output: a **new lane** materialized in the
arranger. Contrived-but-defensible v1 algorithm:

1. **Drop** any track whose only-rated renditions are all `down`.
2. **Lock** any rendition rated `fav` — it's in, at its position.
3. For unrated-but-related candidates: use profiler similarity (genre/mood
   overlap, energy band, key compatibility) against the `fav`/`up` set —
   essentially "more like the ones you loved."
4. **Sequencing**: order by energy arc (the profiler's per-segment curves) —
   open mid-energy, peak at 2/3, resolve at the end. Key-compatible adjacent
   transitions where possible (circle-of-fifths distance ≤ 2).
5. Materialize as a lane named e.g. "Divination 12-03" — editable like any
   other, because a generated playlist is a draft, not a decree.

Deliberately out of scope for v4: collaborative filtering, embedding-space
generation, cross-listener pooling. The catalog is ~60 tracks — fancy math
can't beat honest heuristics at that scale. Revisit when the catalog or the
listener count grows an order of magnitude.
>> Good choice, the plan is for a maximum of 128 tracks, so double but not an order of magnitude. embedding-space generation is an interesting concept, but not yet

## Open questions

- **Listener identity**: single-user system today. Ratings rows carry no
  listener FK; when multi-listener arrives, objs rows need a listener scope
  (or a parallel `listener_id` column — migration cost is small, defer it).
  >> yes continue as single-user however it will eventually be a single artist/admin media platform that has many users/listeners/audience. But until development is complete its best to wait on multiuser auth. 

- **Implicit vs explicit weighting**: is a completed play a weak `up`?
  Probably yes, but unproven — capture the data now, decide the weighting
  when there's enough of it to look at.
  >> yeah that's a good way to put it, just as a skip is kind of a weak 'down', neither are determinative but should be influential. 

- **Divination across lanes**: should feedback in one lane inform another?
  Default yes (ratings attach to the item's profile, not just the item) —
  but that contradicts the per-context model above. Resolve before v2.
  >> well each listener is going to have a personalized taste profile from their feedback as they listen to it. The lanes are just set to an initial set of albums with different playback sequences but once those sequences have been played through we can start generating custom playlists. So think of these as starter playlists, and each play through the album song-set is a 'listen', and no 2 'listens' are exactly the same. But the listener can 'favorite' songs that is a separate playlist collection just for that user. (like an autogenerated playlist of only that listener's collection of favorites, that they can order and playback however they want, just like a normal spotify playlist, only limited by their feedback (must be favorites)
  
  
