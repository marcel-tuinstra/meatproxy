# Working on Meatproxy

Notes for changing the code. Using the app: [SETUP.md](../SETUP.md). Every design decision has an id (D1, D2, …) on
the maker's design board; the code refers to them in its comments.

## Run and test

It is a Swift package: no Xcode project needed.

```bash
swift run Meatproxy              # your own sessions, live
swift run Meatproxy --fixture    # made-up demo data: for demos and every screenshot you share
swift run Meatproxy --dump       # what the collector sees, as text
swift run Meatproxy --costs      # each floor's sessions at API prices
swift run Meatproxy --ops list   # the DevOps agent's ops tool: servers and actions
swift test                       # FactoryCore, FactoryCollector and FactoryScenes
scripts/make-app.sh              # the app bundle, installed in /Applications
```

GitHub Actions runs `swift build` and `swift test` on macOS for every pull request.

## Window shots

A PNG of the whole window, HUD included, without touching your screen:

```bash
SF_WINDOW_SHOT=out.png SF_WINDOW_SHOT_AFTER=12 SF_WINDOW_SHOT_ACTION="floor:claude:/demo/shopfront" swift run Meatproxy --fixture
```

The path goes through an environment variable because AppKit opens a path on the command line as a document.
`SF_WINDOW_SHOT_ACTION` runs steps, comma-separated and two seconds apart, starting 3.5 seconds after launch. Each
step is one of:

- **Moving around:** `next`, `up`, `building:<claude|chatgpt>`, `engine`, `floor:<project id>`, `session:<id>`,
  `decision:<project id>|<D-id>`, `workstream:<project id>|<W-id>`, `zoom:<factor>`.
- **Mouse and keys:** `hover:x,y`, `click:x,y` and `uiclick:x,y` (the last through the window, so HUD buttons get it).
- **The campus:** `hour:<h>`, `clock:<s>` (the island's own clock: the train leaves at 30), `look:<i>:<j>:<scale>` (the
  camera on a tile), `motion:off` (as with Reduce motion), `apart:<tower>`, `mark:<k>`, `life:demo`, `leave:<project id>` (a floor leaves its
  tower), `devops:<server>` (the DevOps agent at work at that server's rack; `devops:off` ends it),
  `reviews` (the Department of Reviews), `reviews:pick` (its list of repos), `reviews:ready` (a review that waits for
  Post; `reviews:open` also opens its first finding, `reviews:post` presses Post).
- **The review rules:** `settingspage:rules`, or `settingspage:rules:<repo>#<rule id>` for one repo, one rule, or both
  (`#` alone is the form for a new one).
- **Settings that change every screen:** `text:larger` (Text size Larger), `keys:off` (single-key shortcuts off).
- **Waiting:** `wait:<seconds>`.

The right-click menu is the Mac's own menu, in a window of its own: `context:x,y` opens it, but a window shot does not
capture it.

`SF_WINDOW_SHOT_SIZE="1100x700"` sets the window to that size first, to check the narrowest window.

Two variables change what a shot captures:

- `SF_WINDOW_SHOT_BURST="4@0.25"` takes four shots a quarter second apart.
- `SF_WINDOW_SHOT_RECORD="sec@fps[@scale[@speed]]"` records the world as frames (`f-NNNN.png` and `f-times.txt`).
  Speed below 1 slows the world down, so every frame lands on an even beat. `SF_WINDOW_SHOT_HUD="0.4"` puts the HUD
  on every frame too, captured again every 0.4 seconds of the world's time. That is how the trailer and the README loops
  were made.

Screenshots and recordings for anything public use `--fixture`: real sessions, projects, servers and alerts never go
in this repository.

## Layout

| Target | What |
| --- | --- |
| `FactoryCore` | The model (provider → project → session → sub-agent), states, roles, rooms, factories and their contract, the demo data |
| `FactoryCollector` | Reads `~/.claude/projects` and `~/.codex/sessions` read-only; projects, factories, the heartbeat, the Server room and its ops tool |
| `FactoryScenes` | The worlds in SpriteKit: the art engine, the campus, the floors |
| `Meatproxy` | The app: the HUD (Needs you, the inspector, settings, the terminal) |

## The art

The art is generated, not drawn: `Sources/FactoryScenes/Art/src/art/` holds the blocky people (`blocky-cast.js`), the
props and the ground, and the three islands of Settings › General (`blocky-campus.js`, `blocky-harbour.js`, `blocky-western.js`, with what they share in
`campus-parts.js`). `campus-motion.js` hands the app what moves on each island (the coast's distance, streams, wires, the
train); `CampusMotion.swift` moves it, and stands still with Reduce motion on. The app runs these scripts in a hidden WebKit view
(`ArtEngine`, through `Art/engine.html`). `Art/src/app/engine.js` draws them layer by layer and returns images:

- the ground as one image;
- every object as its own sprite with a depth key, packed on atlas pages;
- every person as a set of frames: walking, standing, typing, sitting, reading and more, from four sides.

SpriteKit sorts them, walks people from room to room, animates and zooms. Objects the app moves by itself (ducks,
birds, the balloon) carry an id in the art. People who live on the campus come as `npcs` and get a loop of poses.
Change the art, rebuild, and the app follows; `Art/engine.html` also works in a browser (`sf.campus(…)`,
`sf.figure(…)` in the console).

## Contracts

What Meatproxy and an agent expect from each other is a versioned contract, never a loose agreement:

- [docs/contracts/factory.md](contracts/factory.md): `meatproxy-factory`, version 6.
- [docs/contracts/engine-room.md](contracts/engine-room.md): `meatproxy-engine-room`, version 2.

A change to either is a new version with its own row, before the app or a factory relies on it.

## Brand

Tuinstra Meatproxy is a parody of the maker's own brand: a check mark of 16 × 16 pixels, one yellow (#FFD83D) for
the primary action and for what waits for you, neutral darks for everything else, and buttons that press down on
their ledge. The app icon is `Sources/Meatproxy/Brand/AppIcon.png`.
