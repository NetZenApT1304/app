# Ossuary: Endless Catacombs

A WebXR exploration game: wander an infinite, procedurally generated catacomb that builds itself
around you as you walk. No enemies, no objective, no map. Just get lost.

Built with Three.js, with no build step and no assets: every texture, model and sound is generated in code.

## Play

Serve the folder over **HTTPS** (WebXR requires a secure context), then open it in a VR browser
(Meta Quest Browser, Pico, Wolvic, or desktop Chrome with a headset) and press **Enter VR**.
It also runs on desktop with mouse and keyboard.

```sh
npx serve .            # or: python3 -m http.server
```

`localhost` counts as secure on desktop. For a headset, use GitHub Pages or an HTTPS tunnel.

| Action           | VR                         | Desktop           |
| ---------------- | -------------------------- | ----------------- |
| Walk             | Left stick (head-relative) | WASD / arrows     |
| Hurry            | Left grip / stick click    | Shift             |
| Turn             | Right stick (30° snap)     | Mouse             |
| Chalk mark       | Right trigger or A         | Click, F or Space |

Chalk marks are numbered and stay where you left them, even after that part of the catacombs
streams out and back in. Press Esc on desktop to see how far you've wandered.

### Performance

On standalone headsets (Quest 2, Pico) the game switches to a lighter profile automatically:
Lambert shading, two pooled lights instead of four, denser fog with a shorter streaming radius,
lower-poly skulls and vaults, a cheaper mist shader, 85% render resolution and no shadows.
Override it with `?quality=low` or `?quality=high`. Add `?fps` to show a frame-rate readout in view.

### Seeds

Each visit picks a random labyrinth seed (shown on the title screen). Add `?seed=1234` to the URL to
return to the same catacombs: the same seed always produces the same tunnels, skulls and inscriptions.

## The catacombs

The world is divided into districts, each with its own architecture:

- **Ossuaries**: walls of stacked femurs topped with rows of skulls, sometimes two tiers high, with
  skulls set into crosses, bands and arcs; bone-wrapped pillars ringed with skulls; skull pyramids.
- **Abandoned quarries**: raw limestone with pick marks, timber shoring, hanging roots, puddles,
  collapsed passages, chalk and soot graffiti, the quarrymen's black guide line along the ceiling,
  and open wells lit from shafts above.
- **Hypogea**: plastered galleries with faded red bands and loculi (burial niches) stacked four high,
  some sealed, some holding bones, some with a guttering candle; small candle shrines.
- **Crypts**: dressed stone and vaulted arches, iron wall sconces, sarcophagi in dead ends and
  chambers, candlelit altars, carved inscriptions.

Chambers can hold sarcophagi, chapels, wells, ossuary rotundas, skull shrines, rubble heaps, and
colonnades with arches between the columns.

Not every chamber is grand:

- **Cramped chambers**: the vault drops a metre lower than the passages, to barely above head height
  at the walls. Rubble, bones and skulls are heaped against every wall, squat masonry piers crowd
  the middle, roots hang in your face, and a single candle burns on a heap of the dead. The echo
  dies away inside. On desktop you stoop automatically.
- **Flooded chambers**: shin-deep black water held back by worn stone sills at each entrance.
  Wading slows you down and splashes, rings spread from your legs, drips plink into the pool,
  candles stand on stones above the waterline, and skulls and planks have drifted into the corners.
  The Flooded Drifts live up to their name.

## How it works

- `src/world.js`: the infinite layout. The world is a grid of 10×10-tile chunks, each a small
  maze generated from `(seed, chunk x, chunk z)`. Every chunk owns its west and north wall and
  opens at least one door in each, so the whole network is connected without chunks needing to
  know about each other. Loops are added deliberately so the labyrinth is confusing.
- `src/builder.js`: decorates a chunk (instanced meshes, merged decals, batched flames) from
  its own seeded RNG, so a chunk rebuilt later looks identical.
- `src/main.js`: streaming (chunks build ahead of you and unload behind), player movement and
  collision, a pool of lights assigned to the nearest flames, chalk marks, VR rig and input.
- `src/assets.js`: shared geometry and materials, including the arch, loculus, grate and
  timber models and the billboard flame shader.
- `src/textures.js`: canvas-painted stone, limestone, plaster, bone walls, plaques, graffiti and cobwebs.
- `src/audio.js`: synthesized ambience: rumble, moving air, drips, shifting stone and far-off footsteps.
