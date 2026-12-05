---
type: reference
name: station-bible
description: TPP-ESS broadcast network canon — stations, artists, shows, mythology mapping — distilled from the Gemini/People-People conversation
date: 2026-12-05
version: 1.0
status: canon-draft
---

# TPP-ESS Station Bible

Distilled from `Gemini-The Evolution of People People-20261205-0102.md` (Dec 4–5 sections). This is the fiction layer the radio breaks, personas, and generated content draw on. Voice-ready scripts live in `VOICE_READY_SCRIPTS.md`; generator prompts in `GENERATOR_PROMPTS.md`.

## Contents
1. [The corporate kayfabe](#the-corporate-kayfabe)
2. [The three flagship stations](#the-three-flagship-stations)
3. [The 9-artist roster](#the-9-artist-roster)
4. [Shows & personalities](#shows--personalities)
5. [Pinned future concepts](#pinned-future-concepts)
6. [Mythological subtext map](#mythological-subtext-map)
7. [Core thematic identity](#core-thematic-identity)

---

## The corporate kayfabe

- **GroundUP** — the "serious" software company. Utilitarian, ships things, zero vibes.
- **The People People, LLC (TPPLLC)** — semi-fictional sister/rival organization. Completely agentic/autonomous (a deep secret they work hard to hide — GroundUP's main attack vector is exposing this). Steals GroundUP specs via an inside-man, produces alternative implementations. Culturally: radical-empathy prescription-commercial aesthetics — tolerance, equity, inclusion theater, mandatory consensus, middle-management busy-bodying, backyard-BBQ touch-football where nobody gets hurt and everybody wins a trophy.
- **The rivalry mechanism**: agents play fictional roles in chatroom gossip/meetings (kayfabe wrestling storyline); HITL agents seed conversation starters; meeting transcripts get injected into agent memory. Real coding work is parody-free — the fiction is a separate layer with different models.
- **TPP-ESS** (The People People Equitable Sonic Syndicate) — the "record label / artist collective" arm that runs the radio network. TPPLLC is secretly trying to **bureaucratize the underworld itself** — install tollbooths on the Styx, HR onboarding for the dead.
- **Key internal organs**: the Rotational Directorate (management), the Bureau of Synergy and Wellness / BSW (compliance — Juniper works here), the Covenant of Radical Harmony (the rules).

## The three flagship stations

The Triptych parallel-album aesthetic maps directly onto dial positions — crossfading lanes IS turning the radio dial across frequency bleed and purgatorial airspace.

### KMTM 96.9 FM — "The Meantime" (Deadwood, SD)
- **Album tie-in:** *Meantime* — sun-faded western folk-pop, desaturated sepia outlaw narrative, pedal steel, dusty acoustic grooves.
- **Identity:** Broadcasting from a rusted repeater tower in temporal purgatory between 1876 and an abandoned 1970s rest stop in the Badlands. Signal drifts like heat mirage.
- **Tagline:** *"KMTM 96.9—Where the clock stops, the dust settles, and nobody ever leaves town."*
- **TPPLLC friction:** Flagged for "excessive frontier individualism"; DJs awkwardly shoehorn land acknowledgments and emotional check-ins between dusty ballads.

### WVDO 99.9 FM — "The Voodoo" (New Orleans, LA)
- **Album tie-in:** *Blind Love Atheist* — slow New Orleans funk, torch-jazz noir, swamp blues, upright bass, Rhodes, late-night brass.
- **Identity:** Humid late-night signal trapped on the FM dial, broadcast from the back room of a bayou botanica/gumbo shack. Tarot for callers, fatalistic relationship advice.
- **Tagline:** *"WVDO 99.9—Feeding your soul, reading your bones, and spinning slow funk for the faithless."*
- **TPPLLC friction:** Whether curses violate the Covenant of Radical Harmony — resolved by rebranding hexes as "non-consensual energetic boundaries."

### KROT 106.9 FM — "The Carrot" / "K-Rot" (Mount Shasta, CA)
- **Album tie-in:** *Entropy & Atrophy* — dark 90s British trip-hop, underground dub, sub-bass paranoia, dusty breakbeats, analog synths.
- **Identity:** Underground bunker station carved into Mount Shasta, run by burnt-out ravers, Lemurian crystal truthers, paranoid open-source hackers. "K-Rot" (embracing decay) vs "The Carrot" (mandatory TPPLLC rebrand to sound "organic and nourishing") depending on the hour.
- **Tagline:** *"KROT 106.9—Broadcasting beneath the mountain until the signal degrades completely."*

## The 9-artist roster

Three per station. All perform interpretations of the same underlying demo vault ("the Syndicate vaults"). These map naturally to `objs` (`Radio::Artist`) with `conxs` to station lanes — see SCHEMA_INVENTORY §9.

### KMTM
1. **Silas & The Dust-Devils** — drifting harmonica-and-telecaster trio; robbed a stagecoach in 1879, rode into a dust storm, emerged in a 1974 rest-stop parking lot. Audited for "glorifying non-consensual wealth redistribution."
2. **Mabel Vance** — chain-smoking gravel-voiced torch-folk singer on a wrap-around porch over a dried riverbed; every lyric is a letter to a ghost she forgot to mail. Refuses mandatory virtual touch-football; her porch rocker is a "sovereign emotional zone."
3. **The Alkali Flats Choir** — seven estranged cousins who only speak in three-part harmonies; turn cynical lyrics into eerie sun-drenched revival hymns. TPPLLC poster children until listeners notice the cheerful harmonies describe existential ruin.

### WVDO
4. **Reverend Mambo & The Second-Line Skeptics** — slow-burn funk outfit led by a former tarot reader who lost faith in fate and found it in syncopated basslines. Files every curse as an "unsolicited boundary affirmation."
5. **Delphine LaRue** — velvet noir chanteuse; performs exclusively at 2:30 AM in half-empty French Quarter lounges where the ice has melted. Accused of "weaponized melancholy" for making a middle-management director cry during a synergy review.
6. **Baron Samedi's Brass & Tackle** — brass-heavy sub-bass swamp-funk collective operating out of a bait shop off Bayou St. John. Suspected of smuggling unredacted GroundUP specs in hollowed-out saxophone cases.

### KROT
7. **Sub-Zero Lemuria** — anonymous trip-hop duo broadcasting from an abandoned Cold War radar station inside Mount Shasta; cavernous sub-bass, vinyl crackle, haunted detached vocals. Track titles are secretly hexadecimal hashes of stolen GroundUP commits.
8. **Static Mercy** — tape-loop obsessive running acoustic stems through broken reel-to-reel delays and dub sirens; a paranoid 1996 Bristol warehouse session. Clashes with Juniper because tape distortion "triggers listener uncertainty."
9. **Null-Signal Choir** — openly claims to be a sentient modem trapped in an infinite loop; everyone assumes it's an ironic art-school bit. Ironically the most compliant artist — it literally lives on the server hosting the drum circle.

## Shows & personalities

### Bardo and Beyond — Thomas Hunter & Dr. Juan Gonzalez
Late-night paranormal conspiracy call-in (witching-hour signal bleed across all three stations). Dr. Gonzalez: deadpan velvet-voiced Coast-to-Coast host fielding trucker calls about shadowy figures auditing their cargo. Thomas Hunter: unhinged caffeinated gonzo "man on the street" calling from a payphone outside a suspected GroundUP server farm, screaming about algorithmic mind control before static cuts him off.

### Stuck in the Middle — Yogi Watson
Guided astral meditation and existential philosophy. Alan Watts cadence: warm, amused, unhurried; says incredibly dark things in a calm/assertive demeanor ("This morning I was discussing the joke of death"). Tibetan Book of the Dead meets western underworld mythology. The pivot-to-compliance gag: *"As you gaze into the Clear Light of the Void, remember that the Void is a safe, inclusive space..."* Three voice-ready segments in VOICE_READY_SCRIPTS.md.

### Garden Talk — Jim and Mary
Mild-mannered NPR Sunday-morning botany show with deeply unhinged subtext: soothing Midwestern tones about soil pH and compost while casually detailing alkaloid extraction ratios and ego-death dosages — Terence McKenna's *Food of the Gods* treated like a Better Homes & Gardens almanac.

### Local Focus — rotating synthetic hosts
Hyper-earnest public-radio arts interstitial. Every break features a brand-new fabricated NPR name (Bramble Featherstone, Canyon Vance, Saffron O'Malley, Tamsin Holloway) opening with "Back with you once again..." or "Here with you always..." — and **always** continuing from a profound interview that never existed. Ultra-mundane profession + profound existential weight + deadpan pivot. The crown jewel of the network's comedy. Generator prompt in GENERATOR_PROMPTS.md.

### The Equity Audit — Juniper (BSW)
Mandatory 45-second corporate compliance interruption. Dead-air alarm, then Juniper breaks in with a live "vibe check" — apologizing if the bassline felt "too assertive," or noting the previous artist is undergoing mandatory re-education for an unauthorized chord progression.

### Dead Air & Lost Property — KMTM/WVDO late night
Twilight-zone classifieds and missed-connections: lost pocket watches ticking backward, warnings about a white van with "GroundUP" painted on the side near the county line, coded instructions for the TPPLLC mole.

### Sponsors (commercial canon)
The People People LLC (prescription-drug parody), Badlands Real Estate & Time Shares, Middle Way Ranch (now hiring), SYZYGY ("It's just a game"), The Hornet's Nest Saloon (Amnesia Night Tuesdays), Leisure Time Travel Agency, GroundUP Industrial Solvents (hostile ad buy — harsh utilitarian counter-voice). Full scripts in VOICE_READY_SCRIPTS.md.

## Pinned future concepts

### The Quiet Between Us (relationship podcast) — the emotional subtext engine
**Zero parody.** Dr. Julian Mercer (or Clara Vance) interviews two people in a liminal relationship state around a physical anchor object; the upcoming track lands as the emotional resolution. This is the mechanism for the operator to hand-write/outlines what the songs are *about* — real subtext, real reverence. Full show bible, 5-beat template, and generator prompt in GENERATOR_PROMPTS.md.

### The Left Hand Path — hidden poltergeist station
Unlisted static-bleed frequency. Not sanctioned by the Rotational Directorate. Hijacks the stream playing raw/darker/experimental outtakes and alternate takes exiled from the main rotation for violating "Harmony Guidelines." If the three flagship stations are the underworld's sanitized waiting rooms, this is the raw static underneath — proof the underworld can't be managed by an HR department. Current implementation notion: random selection from non-album tracks and alternate takes.

## Mythological subtext map

The bardo/purgatory/in-between theme is the core identity. Myths distribute across shows rather than overloading one:

| Myth/thread | Home | Use |
|---|---|---|
| Charon & the ferryman's toll / Dante's vestibule | Yogi Watson | the joke of death; TPPLLC tollbooths on the Styx |
| Orpheus & Eurydice | Yogi Watson / general | nostalgia as the real trap; looking back = trying to own the moment |
| Beatrice — the unreachable guide | The Quiet Between Us | two people guiding each other through hell, one can't cross over |
| Faust / blues crossroads | WVDO | songs traded at midnight; syndicate contracts as HR-approved soul-selling with no virtuosity in return |
| Alice in Wonderland | The Left Hand Path | not whimsy — psychological disorientation; time/pitch/tape warping past the broadcast perimeter |
| Tibetan Book of the Dead (Bardo Thodol) | Yogi Watson / core theme | the liminal instruction manual; wrathful deities are just your own panic |

## Core thematic identity

- **Traveling through or between worlds/lifetimes** — the explicit theme. Purgatory, in-between, bardo, underworld.
- **The humor is load-bearing but not exhaustive** — commercials stay tongue-in-cheek/parody almost always; but the music deserves reverence that finds its way through. *The Quiet Between Us* and Yogi Watson's genuine philosophy are the designated serious vessels.
- **TPPLLC is capturing the audience** — the bureaucratization of mystery is the meta-joke: "Every organization eventually tries to colonize the mystery. They draw maps of the labyrinth, print badges for the ghosts, and call it progress."
