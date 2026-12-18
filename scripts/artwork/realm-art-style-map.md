# Realm-specific track art — style map

54 prompts: 18 songs x 3 realms, wide 16:9, no text in any image. Each prompt translates that realm's seed motif (`triptych-seed-<realm>.yaml`); lyrics are atmosphere, not plot. Four style clusters per lane; the palette locked per lane does the consistency work.

## Clusters

**Meantime** — palette: sepia, ochre, amber orange (#ff6b2b), bone, dark brown.
- **M1 Golden Age western illustration** — N.C. Wyeth / Harvey Dunn / Remington / Russell, oil on canvas
- **M2 Surrealist desert landscape** — Dali/Tanguy/Kay Sage influence, deadpan, one impossible thing
- **M3 Spaghetti-western painted poster** — Renato Casaro style pulp gouache, no text
- **M4 Goya etching / Spanish Baroque** — Caravaggio/Ribera chiaroscuro, aquatint

**Blind Love Atheist** — palette: indigo, purple, pocket-watch gold (#ffd15c), rain-slicked New Orleans night.
- **B1 Symbolism** — Moreau/Redon, Pre-Raphaelite Waterhouse/Rossetti
- **B2 Art Nouveau** — Mucha/Toulouse-Lautrec lithograph, no text
- **B3 Vaudeville / jazz-age showbill** — Erte Art Deco theatre poster lithograph, no text
- **B4 Shin-hanga rainy night woodblock** — Kawase Hasui style

**Entropy and atrophy** — palette: verdigris, oxidized green-grey, acid lime (#d4e157), liminal labyrinth; Eye small/pale/background in every prompt.
- **E1 Metaphysical surrealism** — de Chirico/Beksinski/Kay Sage
- **E2 Cubism** — Picasso/Braque fragmented planes
- **E3 Bauhaus abstraction** — Kandinsky/Moholy-Nagy geometry
- **E4 Dore engraving** — fine cross-hatched etching, green-grey wash

## Assignment table

| Song | Meantime | Blind Love Atheist | Entropy and atrophy |
|---|---|---|---|
| Distancing | M2 Surrealist desert | B4 Hasui shin-hanga | E1 de Chirico/Beksinski |
| Are We LARPing? | M3 Casaro poster | B3 Erte showbill | E2 Cubism |
| Rumination Blues | M1 Wyeth/Dunn | B1 Moreau/Redon | E1 de Chirico/Beksinski |
| Mood I'm In | M1 Wyeth/Dunn | B4 Hasui shin-hanga | E1 de Chirico/Beksinski |
| Suckerpunch | M4 Goya/Baroque | B2 Mucha Nouveau | E4 Dore engraving |
| Contrition | M4 Goya/Baroque | B1 Moreau/Redon | E4 Dore engraving |
| The Vacuum of Your Love | M2 Surrealist desert | B2 Mucha Nouveau | E3 Bauhaus |
| Blind Love Atheist | M2 Surrealist desert | B1 Moreau/Redon | E2 Cubism |
| Meantime | M2 Surrealist desert | B4 Hasui shin-hanga | E1 de Chirico/Beksinski |
| Eurydice | M1 Wyeth/Dunn | B1 Moreau/Redon | E4 Dore engraving |
| A Long and Dead End Road | M3 Casaro poster | B2 Mucha Nouveau | E3 Bauhaus |
| Whiskey Sour | M3 Casaro poster | B3 Erte showbill | E2 Cubism |
| Next Move's On You | M3 Casaro poster | B3 Erte showbill | E3 Bauhaus |
| Diminishing Returns | M2 Surrealist desert | B2 Mucha Nouveau | E3 Bauhaus |
| Absolution | M4 Goya/Baroque | B1 Moreau/Redon | E1 de Chirico/Beksinski |
| The Gondolier | M1 Wyeth/Dunn | B4 Hasui shin-hanga | E4 Dore engraving |
| Vultures | M4 Goya/Baroque | B4 Hasui shin-hanga | E4 Dore engraving |
| Outlandish | M3 Casaro poster | B3 Erte showbill | E2 Cubism |

## Cluster counts

- Meantime: M1 x4, M2 x5, M3 x5, M4 x4
- Blind Love Atheist: B1 x5, B2 x4, B3 x4, B4 x5
- Entropy and atrophy: E1 x5, E2 x4, E3 x4, E4 x5

## Already generated
Rumination Blues trio (M1/B1/E1) was generated in chat 2026-12-16 and filed as PNGs (2048x1152) in `realm-art-openrouter/` under `meantime-rumination-blues.png`, `blind-love-atheist-rumination-blues.png`, `entropy-and-atrophy-rumination-blues.png`. Bulk runs skip existing files unless `--force`, so a full run generates the other 51.

## Run commands
```sh
export OPENROUTER_API_KEY="sk-or-..."
ruby realm-art-openrouter-bulk.rb --batch meantime --dry-run            # 18 prompts, $0.18, no call
ruby realm-art-openrouter-bulk.rb --batch meantime                      # ~$0.18 (17 new, Rumination skipped)
ruby realm-art-openrouter-bulk.rb --batch blind-love-atheist            # ~$0.18
ruby realm-art-openrouter-bulk.rb --batch entropy-and-atrophy           # ~$0.18
ruby realm-art-openrouter-bulk.rb --batch all                           # 54 prompts, $0.54 sticker (51 new)
ruby realm-art-openrouter-bulk.rb --only meantime-vultures              # one image, $0.01
ruby realm-art-openrouter-bulk.rb --only meantime-vultures --force      # rerun one, $0.01
```
Costs at $0.01/image (meta/muse-image): $0.18 per lane, $0.54 for all 54. Note the OpenRouter balance lesson from the tarot run: generation stopped once the balance dropped below $1, so top up enough to stay above $1 through the run. Never whole-batch `--force` once versions are approved; rerun per slug with `--only <slug> --force`.

Verified 2026-12-16 (Ruby 3.2, launched from a different working directory): `ruby -c` clean; `--batch meantime|blind-love-atheist|entropy-and-atrophy --dry-run` each list 18 prompts at $0.18, `--batch all --dry-run` lists 54 at $0.54; `--only <rumination slug>` skips each filed trio PNG. The default output folder is `realm-art-openrouter/` next to the script (not the caller's working directory), so the trio skip works wherever it is launched from; an explicit `--out` is used as given. No API key is required when everything selected already exists.

Player-ready WebP copies of the Rumination trio are in `realm-art-openrouter/web/`: 1280x720 at 146-245 KB and 640x360 `-thumb` at 37-58 KB (quality 82), versus 3.9-4.7 MB PNG masters, which stay untouched. Same conversion applies to the other 51 once generated.

## Rules baked in
No text/words/lettering/signage text in any prompt; the rejected tape motif nowhere; ticket/ring/pocket watch only where the seed motif or lyric earns it; E&A Eye small/pale/background like a distant sun in all 18, explicitly not focal; visible medium/artwork feel, no photorealism/CGI look.
