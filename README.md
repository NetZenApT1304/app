# Ossuary: VR Catacombs

A WebXR horror-exploration game set in procedurally generated catacombs, built with Three.js.
No build step, no assets: every texture, model and sound is generated in code.

## Play

Serve the folder over **HTTPS** (WebXR requires a secure context), then open it in a VR browser
(Meta Quest Browser, Pico, Wolvic, or desktop Chrome with a headset connected) and press **Enter VR**.
It also plays on desktop with mouse and keyboard.

Local testing:

```sh
npx serve .            # or: python3 -m http.server
```

`localhost` counts as secure on desktop. For a headset on your LAN, use an HTTPS tunnel or
GitHub Pages (Settings → Pages → deploy from this branch).

## How to play

Find the golden **relics** (chalices on pedestals, usually in dead ends), then step onto the
glowing **seal** to escape. Each depth is a bigger maze with more relics and more wraiths.

- Your torch burns **oil**. When it runs out the dark closes in and wraiths hunt from further away.
  Pick up clay **oil jugs** to refuel.
- **Wraiths** drain your life when they get close. **Flare** your torch (costs 20 oil) to banish
  every wraith within 7 m for a while.
- Life regenerates slowly when nothing is touching you.

| Action        | VR                         | Desktop             |
| ------------- | -------------------------- | ------------------- |
| Move          | Left stick (head-relative) | WASD / arrows       |
| Sprint        | Left grip / stick click    | Shift               |
| Turn          | Right stick (30° snap)     | Mouse               |
| Flare torch   | Right trigger or A         | Click, F or Space   |
| Status        | Look at your left wrist    | Top-left HUD        |

Room-scale walking works too: you're pushed back out of walls.

## Code layout

- `src/main.js`: renderer, XR rig and controllers, level building, player, wraith AI, game loop
- `src/maze.js`: seeded maze generation (backtracker, loops, burial chambers, item placement) and BFS
- `src/textures.js`: canvas-painted stone, bone-wall, flame, seal and beam textures
- `src/audio.js`: synthesized ambience, effects and positional wraith voices (Web Audio)
