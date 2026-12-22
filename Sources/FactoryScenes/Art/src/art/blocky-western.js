/* The campus (D22, D33) as a frontier town on a red island, built with the world kit (world-kit.js, world-props.js,
   world-ground.js): one main street from the mine in the mesa's foot to the railway halt. On it a grand house per provider
   with one storey per project (a blade sign per storey), the telegraph and power house (the Server room), the assay office,
   the review department. The water tower at the head of the street counts what waits for you on the board at its foot; its
   lamp is yellow only then. With night set only real light sources glow (A8).
     BlockyWorld.islands.western.campus(svg, {claude: [storey], chatgpt: [storey], waiting, quests, engine, racks, night})
   storey: {name, wait, kind: project|factory|chats, logo}. Positions in tiles (i, j), heights in units (z).

   The walkers' lanes (LANES; CampusRoads in Walking.swift) run on the street: keep these clear of anything standing. */
(function () {
  const K = window.WorldKit, Pr = window.Props, G = window.Ground, Bd = window.Build, B = window.BlockyCast, P = K.P, T = K.T;
  const {GAME, MONO, f, MARKS, REVIEWERS, blade, serverFront, assayOffice, headframe, sheave, oreCart, inside, segD, lineD, soft, chain, hsh, GEMS, BX, logs, crate, bush, oreHeap, pitProps, barrel} = window.CampusParts;

  const NI = 138, NJ = 136, HOME = [0, 1080, 1760];   // the map in tiles; HOME: the home framing's middle and width (art units)
  /* ---------- the plan, sketched in the home picture (px: 0..1700 x 0..1240) and laid on the tiles: a frontier town at the
     foot of red mesas. One street, slightly bent, from the mine at the mesa's foot down to the railway halt; every house that
     matters turns its face to it. Behind its near side a dry wash winds through the cactus; all round it the desert runs on
     past the picture, to more mesas (22 Dec: no sea here) ---------- */
  const at = (x, y) => { const u = (x - 850) / 16, v = (y + 468) / 8; return [(u + v) / 2, (v - u) / 2]; };
  const toPx = (a, b) => [(a - b) * 16 + 850, (a + b) * 8 - 468];
  const GZ = 1.8, CREEKZ = -4;   // the desert's ground, the bed of the dry wash
  const COAST = [[700, 1330], [620, 1250], [560, 1180], [450, 1150], [400, 1080], [300, 1044], [200, 1040], [130, 960], [20, 940], [-50, 850], [-190, 860], [-330, 930], [-480, 880], [-640, 780], [-780, 650], [-700, 510], [-790, 420], [-600, 330], [-480, 290], [-370, 170], [-210, 130], [-120, 20], [40, -50], [190, -10], [320, -110], [500, -130], [640, -210], [830, -230], [980, -130], [1130, -110], [1230, 20], [1330, 100], [1450, 80], [1540, 160], [1690, 190], [1850, 160], [2010, 270],
    [2170, 310], [2350, 400], [2470, 560], [2370, 690], [2410, 800], [2250, 860], [2120, 950], [2040, 1050], [1930, 1050], [1800, 1130], [1740, 1210], [1590, 1230], [1500, 1330], [1360, 1310], [1220, 1420], [1080, 1390], [960, 1480], [860, 1400], [770, 1420]];
  /* the street's middle, as it bends; and where the walkers walk (Walking.swift, CampusRoads): the street in steps along i
     and j, and its ways off to the doors */
  const ROAD = [[36.4, 74.5], [57, 74.5], [66, 78], [88, 78], [96, 80.5], [111, 80.5]];
  const STREET = [[37.6, 74.6], [60.2, 74.6], [60.2, 77.2], [87, 77.2], [87, 79.6], [109, 79.6]];
  const LANE = [[75.6, 77.2], [75.6, 98.6]], CHURCHWAY = [[87, 77.2], [87, 58.4]], CAMPWAY = [[104, 79.6], [104, 98], [100.6, 98], [100.6, 101.4]];
  const WAYS = [LANE, CHURCHWAY, ...chain(...CAMPWAY), [[47.8, 74.6], [47.8, 72.6]], [[65.2, 77.2], [65.2, 74.8]], [[81.9, 77.2], [81.9, 75.8]], [[104.6, 79.6], [104.6, 77]], [[98, 79.6], [98, 77]]];
  const LANES = [...chain(...STREET), ...WAYS];
  // the wash: out of the canyon on the left, a pan of cracked mud where the pool was, then out into the desert, shallower
  const SPRING = {i0: 21, i1: 27, j: 72, c: 23.6};   // the rock it comes out of, a dry cave
  const CREEK = [[23.6, 71.4], [23.6, 74.6], [31, 82], [40, 86.4], [48, 95], [58, 97.6], [66, 101], [71, 103], [76, 107], [79, 113], [84, 121], [96, 131], [104, 146]], POOL = [[67.6, 101.2, 3.6], [71.4, 103.4, 2.6], [64, 99.6, 2.2]];
  /* more mesas out in the desert, beyond the town's own map (same numbers) */
  const FAR = [[-900, 40, 14, 10, 140, 4], [-620, -230, 11, 13, 176, 4], [-60, -330, 9, 7, 120, 3], [430, -430, 12, 9, 128, 4], [1240, -330, 13, 9, 162, 4], [1990, -90, 12, 12, 136, 4], [2560, 180, 10, 12, 168, 4], [2650, 900, 8, 11, 120, 4], [-860, 900, 7, 10, 118, 4], [-700, 1420, 3.2, 2.8, 84, 3], [2420, 1400, 4.4, 3.6, 104, 3], [360, 1660, 6, 4, 66, 3], [1880, 1560, 2.4, 2.2, 74, 2], [-1200, 480, 10, 9, 150, 4]];
  // the ore's way: rails from the mine along the street's near side to the tip at the railway
  const TRACK = [[40, 69.2], [40, 78.7], [57.6, 78.7], [66, 82.2], [88, 82.2], [96, 84.7], [105.8, 84.7]];
  const RAIL = 114.4;   // the railway's middle (it runs along j)
  const RO = {i0: 89, j0: 70.4, i1: 99.6, j1: 76}, AO = {i0: 44.6, j0: 67.2, i1: 49.6, j1: 70}, SR = {i0: 101.6, j0: 70, i1: 108.6, j1: 76};
  const SA = {i0: 51.5, j0: 65.5, i1: 58.5, j1: 70}, ST = {i0: 68.4, j0: 86, i1: 73, j1: 90.6}, BB = {i0: 69.4, j0: 92.6, i1: 73, j1: 96}, SM = {i0: 92, j0: 90.2, i1: 97, j1: 94.2}, BA = {i0: 82, j0: 88.2, i1: 86, j1: 91.8}, LV = {i0: 46.6, j0: 85, i1: 51, j1: 90}, CH = {i0: 84.4, j0: 50.6, i1: 88.4, j1: 56};
  const WT = {i: 32.2, j: 74.3, ib: 35.2, j0: 70.6, j1: 78};   // the water tower and the board at its foot
  /* the mesas: middle (px), half sizes (tiles along i and j), height, how far the scree runs out */
  const MESAS = [[300, 236, 13, 7.6, 158, 3], [150, 120, 7, 9, 120, 3], [790, 120, 10.5, 9.5, 150, 4], [1010, 190, 6, 5, 92, 3], [1210, 250, 3.6, 3, 128, 3], [1590, 400, 12, 7, 112, 4], [1420, 330, 5, 4.4, 66, 3], [-150, 470, 9, 12, 126, 4], [1850, 760, 9, 11, 104, 4], [1660, 1120, 2.6, 2.4, 62, 2], [2150, 560, 12, 9, 150, 4], [-470, 560, 11, 9, 142, 4], [1330, 1370, 5, 4, 60, 3], [-520, 780, 3, 3, 90, 2]];
  const PROVIDERS = {
    claude: {name: "CLAUDE", i: 61, j: 66, w: 8, d: 6, door: 65.5, board: "#e0603a", mark: "#b8603d",
      col: {wall: "#e8916b", trim: "#f6c8a8", frame: "#a0563a", lobby: "#d07c5a", lobbyGlass: "#ffe2b0", fac: "#3b2f3a", facFrame: "#251c25", sill: "#f6c8a8", roof: "#8a5a50", base: "#6a4a42"}},
    chatgpt: {name: "CHATGPT", i: 78, j: 68.5, w: 7, d: 5, door: 81.5, board: "#1f9a7a", mark: "#2f8f7a",
      col: {wall: "#4fc0a0", trim: "#aaf0dc", frame: "#2a8070", lobby: "#3fa088", lobbyGlass: "#e6fff4", fac: "#29363a", facFrame: "#182225", sill: "#aaf0dc", roof: "#3a6a64", base: "#2a5a50"}}
  };
  /* the mine: its portal's middle (i) in the rock face at j edge */
  const MINE = {portal: 40, edge: 69};
  /* the assay office's clerk (original): bald with a grey walrus moustache, half-moon glasses, a mustard cardigan over
     a cream shirt; never in a hurry, rarely pleased. And the two miners: overalls, yellow hard hats. */
  const CLERK = {role: "clerk", skin: "#e8b896", hair: "#cfc8bf", hairStyle: "bald", top: "#7a4a78", outfit: "cardigan", under: "#efe6d0", legs: "#5a5a6a", shoes: "#4a3424",
    brows: "#9a948f", extra: "glasses", glasses: "#3a2a20", moustache: "#cfc8bf", wide: 1.12, tall: .96};
  const MINERS = [
    {role: "miner", skin: "#a86a44", hair: "#2b1d24", hairStyle: "buzz", top: "#3a6ab0", outfit: "overalls", under: "#d9d4cf", legs: "#3a6ab0", shoes: "#3a2a20", brows: "#1a1116", hat: "hardhat", hatColor: "#c23a3a", hatTop: "#d8605a", headlamp: true, beard: "#2b1d24", wide: 1.1},
    {role: "miner", skin: "#f2c4a0", hair: "#c9702a", hairStyle: "short", top: "#a8483e", outfit: "overalls", under: "#9aa3b4", legs: "#a8483e", shoes: "#3a2a20", brows: "#9a4a1a", hat: "hardhat", hatColor: "#c23a3a", hatTop: "#d8605a", headlamp: true}];
  // named, so the app asks the art engine for their frames as {name} (engine.js figure)

  // the open desert never changes: it is worked out once by day and once by night (engine.js keeps its picture too)
  const DESERTS = {};

  function campus(svg, opts = {}) {
    const NIGHT = !!opts.night;
    Object.assign(B.CAST, {clerk: CLERK, minerA: MINERS[0], minerB: MINERS[1], reviewerA: REVIEWERS[0], reviewerB: REVIEWERS[1], reviewerC: REVIEWERS[2], reviewerD: REVIEWERS[3]});
    window.__NIGHT = NIGHT;
    try { return build(svg, opts, NIGHT); } finally { window.__NIGHT = false; }
  }

  function build(svg, opts, NIGHT) {
    const th = {grass: ["#c8a888", "#c2a080"], grassDark: "#b08e70", flowers: ["#fff8ec"], walk: "#d4c9b6", joint: "#b8ac98", kerb: "#e6dac2", road: "#565a6e", line: "#f2e6c4",
      path: "#ecd9c0", plaza: ["#e8d8bc", "#dccaa8"], edge: "#b5503a", stone: "#9a8e80", yard: ["#c9bda6", "#c0b49c"], jungle: ["#1f5238", "#1b4a33"], bank: "#c08a66", clean: true, strata: [[-9999, "#524a46"]]};
    const W = new K.World(), m = G.map(NI, NJ);
    const N1 = (a, b, s) => (Math.sin(a * .31 * s + 1.7) + Math.sin(b * .37 * s + .6) + Math.sin((a + b) * .23 * s + 2.1) + Math.sin((a - b) * .29 * s)) / 4;
    const clamp = (v, a, b) => Math.max(a, Math.min(b, v)), sm = t => { t = clamp(t, 0, 1); return t * t * (3 - 2 * t); };
    const coastL = soft([...COAST, COAST[0]], 2), road = soft(ROAD, 3), creek = soft(CREEK, 2), church = soft(CHURCHWAY, 1), camp = soft(CAMPWAY, 2);
    const X0 = -26, Y0 = -26, XN = NI + 52, YN = NJ + 52, land = new Uint8Array(XN * YN);
    for (let i = X0; i < X0 + XN; i++) for (let j = Y0; j < Y0 + YN; j++) {
      const [x, y] = toPx(i + .5, j + .5), g = (a, b, s) => (hsh(Math.floor(a / s) + 50, Math.floor(b / s) + 90) % 100) / 100 - .5, wx = N1(i, j, 2.1) * 26 + g(i, j, 3) * 34 + g(i + 1, j + 2, 5) * 22, wy = N1(j + 9, i, 2.3) * 15 + g(i, j, 3) * 18;
      let on = inside(x + wx, y + wy, coastL);
      if (on && i >= 0 && j >= 0 && i < NI && j < NJ) land[(i - X0) * YN + j - Y0] = 1;
    }
    const isLand = (i, j) => i >= X0 && j >= Y0 && i < X0 + XN && j < Y0 + YN && land[(i - X0) * YN + j - Y0] === 1;
    for (let q = 0; q < 2; q++) for (let i = X0; i < X0 + XN; i++) for (let j = Y0; j < Y0 + YN; j++) { const n = [[1, 0], [-1, 0], [0, 1], [0, -1]].filter(([a, b]) => isLand(i + a, j + b)).length, k = (i - X0) * YN + j - Y0; if (land[k] && n < 2) land[k] = 0; else if (!land[k] && n > 2) land[k] = 1; }
    const rim = []; for (let i = X0; i < X0 + XN; i++) for (let j = Y0; j < Y0 + YN; j++) if (isLand(i, j) && (!isLand(i + 1, j) || !isLand(i - 1, j) || !isLand(i, j + 1) || !isLand(i, j - 1))) rim.push([i, j]);
    const coast = new Float32Array(XN * YN); for (let i = X0; i < X0 + XN; i++) for (let j = Y0; j < Y0 + YN; j++) { let d = 1e9; for (const [a, b] of rim) { const q = (a - i) * (a - i) + (b - j) * (b - j); if (q < d) d = q; } coast[(i - X0) * YN + j - Y0] = Math.sqrt(d); }

    /* ---------- the rock: the same layers at one height all over the island, in the mesas and in the cliffs over the sea ---------- */
    const STRATA = [[-53, "#93402f"], [-47, "#d98d66"], [-30, "#b4523a"], [-24, "#8a382a"], [-9, "#c8674a"], [-4, "#e7b592"], [GZ, "#cf9470"], [20, "#bb583c"], [25, "#8f3c2d"], [46, "#cb6943"], [51, "#e8ac84"], [72, "#b9543a"], [76, "#91402f"], [98, "#d0714a"], [104, "#ebb692"], [124, "#be5b3e"], [129, "#94402f"], [147, "#cf6f48"], [153, "#e8b08a"], [999, "#c4623f"]];
    const HOUSES = [...Object.values(PROVIDERS).map(S => [S.i, S.j, S.i + S.w, S.j + S.d]), ...[RO, AO, SR, SA, ST, BB, SM, LV, BA, CH].map(S => [S.i0, S.j0, S.i1, S.j1]), [WT.i - 2, WT.j - 2, WT.ib, WT.j1], [110, 72, 113.6, 91]];
    const offH = (a, b) => Math.min(...HOUSES.map(([p, q, r, s]) => Math.hypot(Math.max(p - a, 0, a - r), Math.max(q - b, 0, b - s))));
    const blk = (i, j, s) => hsh(Math.floor(i / s) + 31, Math.floor((j + (Math.floor(i / s) & 1)) / s) + 77), tiled = L => L.map(([x, y, ri, rj, H, sc]) => [...at(x, y), ri, rj, H, sc]), BLOBS = tiled(MESAS), WIDE = BLOBS.concat(tiled(FAR));
    let scree = false;   // (was the last tile asked for loose rock at a mesa's foot?)
    const rock = (i, j) => {
      scree = false;
      const a = i + .5, b = j + .5; if (!isLand(i, j)) return 0;
      if (i >= SPRING.i0 && i < SPRING.i1 && j >= 66 && j < SPRING.j) return [58, 66, 58, 74][blk(i, j, 2) % 4];   // the creek's spring
      if (i >= 37 && i < 43 && j >= 62 && j < 69) return 57;   // over the portal: the ledge the shaft tower stands on
      if (lineD(a, b, road) < 6 || lineD(a, b, creek) < 2.4 || (Math.abs(a - RAIL) < 2.6 + (hsh(9, j >> 1) % 3) * .8 && j >= 56) || offH(a, b) < 1.3 || (i > 35 && i < 60 && j >= 69 && j < 83) || (i >= 43 && i < 61 && j > 63)) return 0;
      if (j > 74 && i > 26 && i < 48 && lineD(a, b, road) < 13) return 0;
      return mesa(i, j, BLOBS, i >= 109 && i < 120 && j >= 47 && j < 56 ? 82 + (blk(i, j, 2) % 3) * 6 : 0);   // (the railway's tunnel)
    };
    const mesa = (i, j, list, best) => {
      const a = i + .5, b = j + .5; scree = false;
      for (const [p, q, ri, rj, H, sc] of list) {
        const u = Math.abs(a - p) / ri, v = Math.abs(b - q) / rj; if (u > 1.9 || v > 1.9) continue;
        const R = Math.min(ri, rj), s = (1 - Math.pow(Math.pow(u, 2.5) + Math.pow(v, 2.5), 1 / 2.5)) * R + N1(a, b, 1.7) * Math.min(1.5, R * .25) + ((blk(i, j, 3) % 7) - 3) * (R > 5 ? .3 : .12);
        if (s <= 0) { const t = 1 + s / sc; if (t > 0) { const e = Math.round(H * .27 * Math.pow(t, 1.5) * (.82 + (hsh(i, j) % 10) / 28) / 4) * 4; if (e > 3 && e > best) { best = e; scree = true; } } continue; }
        // up in broken steps: a ledge here, a sheer wall there, single blocks fallen out of the edge
        const sh = [0, .9, -1.3, .2][blk(i + 1, j, 4) % 4], T = R > 5 ? [[0, .44], [1.1, .68], [2.2, 1]] : [[0, .55], [.9, 1]];
        let f = 0; for (const [s0, g] of T) if (s >= Math.max(0, s0 + (s0 ? sh * (R > 5 ? 1 : .4) : 0))) f = g;
        const e1 = Math.round((H * f + (f === 1 ? (N1(a, b, 2.3) + (blk(i, j, 2) % 5) * .05 > .5 ? 8 : 0) : (blk(i + 3, j, 2) % 3 - 1) * 4)) / 2) * 2; if (e1 >= best) { best = e1; scree = false; }
      }
      return best;
    };
    // the low red terrace the church stands on: one block of rock, a closed face all along, a ramp up to the door
    const TER = 14, onTer = (i, j) => { const a = Math.abs(i + .5 - 86.5) / 5.6, b = Math.abs(j + .5 - 53.5) / 5.6; return Math.pow(a, 3) + Math.pow(b, 3) < 1 ? 1 : 0; };
    const rise = (i, j) => i >= 86 && i < 88 && j >= 57 && j < 62 ? Math.max(0, TER - (j - 57) * 2.8) : onTer(i, j) ? TER : 0;
    // the plain is flat; the creek's banks lie a step lower (below)
    const plain = (i, j) => GZ + rise(i, j);
    // the sand: redder at a rock's foot, pale where it is swept bare, greyer where sage grows
    const sandC = (i, j, list) => { const a = i + .5, b = j + .5, n = N1(a, b, .9) + (blk(i, j, 2) % 10) / 22, dr = Math.min(...list.map(([p, q, ri, rj]) => Math.hypot((a - p) / ri, (b - q) / rj)));
      return dr < 1.45 ? ["#deaa84", "#d9a27b", "#e3b28e"][hsh(i, j) % 3] : n > .62 ? ["#c9bd9c", "#c3b896"][hsh(i, j) % 2] : n < -.1 ? ["#e9c9aa", "#e6c4a3"][hsh(i, j) % 2] : ["#e2bc98", "#dfb791", "#e5c19e"][hsh(i, j) % 3]; };
    m.each((i, j) => {
      if (!isLand(i, j)) return;
      const a = i + .5, b = j + .5, d = coast[(i - X0) * YN + j - Y0], hr = rock(i, j), sc = scree;
      if (hr > 0) {
        const h = hr, top = h > 40;
        m.set(i, j, "rock", {h: GZ + h, c: (sc ? ["#d6946e", "#cf8a64", "#dca07c"] : h > 90 ? ["#e2976f", "#e69c75", "#dd9169"] : top ? ["#d98a63", "#dd906a", "#d4845c"] : ["#d28a66", "#cc825e", "#d8946e"])[hsh(j, i) % 3], side: sc ? ["#b5613f", "#ad5838", "#bd6a48"][hsh(i, j) % 3] : "#b9553a", bare: true, strata: sc && d > 2 ? null : STRATA, base: GZ, edge: "#b4523a", lip: "#c8674a"}); return;
      }
      const h = plain(i, j);
      const c = rise(i, j) ? ["#dba27a", "#d69b73", "#e0aa83"][hsh(i, j) % 3] : sandC(i, j, BLOBS);
      m.set(i, j, "sand", {h, c, side: rise(i, j) ? "#c26a48" : K.tint(c, .16), strata: rise(i, j) ? [[GZ + 4, "#a8492f"], [GZ + 10.4, "#c66a47"], [999, "#e0a47c"]] : STRATA, base: GZ, edge: "#b4523a", lip: "#d9a27b"});
    });
    const flat = (i0, j0, i1, j1, z = GZ) => { for (let i = Math.floor(i0); i < i1; i++) for (let j = Math.floor(j0); j < j1; j++) { const t = m.get(i, j); if (t === "void") continue; if (t === "rock") { m.set(i, j, "sand"); m.meta[i][j].c = "#e2bc98"; m.meta[i][j].side = "#c9a07c"; m.meta[i][j].bare = false; } m.meta[i][j].h = z; } };
    for (const [p, q, r, s] of HOUSES) if (r - p < 11 && p !== CH.i0) flat(p - .6, q - .6, r + .6, s + 1);
    flat(CH.i0 - .5, CH.j0 - .5, CH.i1 + .5, CH.j1 + 1.6, GZ + TER);
    // the street, pale with dust, its edges ragged; narrower tracks to the lane, the church, the camp
    m.each((i, j, t, mt) => { if (t === "void" || t === "rock") return; const a = i + .5, b = j + .5, w = N1(a, b, 2.6) * .5, d = lineD(a, b, road) + w, e = Math.min(segD(a, b, ...LANE) + w - .5, lineD(a, b, church) + w + .35, lineD(a, b, camp) + w + .3, segD(a, b, [40, 69], [40, 76]) - .6);
      if (d < 3.8 || (e < 1.5 && lineD(a, b, creek) > 1.7)) { const r = rise(i, j); m.set(i, j, "path", {h: r ? GZ + r : GZ - .4, c: (d < 3.8 ? ["#f3e4cf", "#f0dfc8", "#eedbc2"] : ["#eed9c0", "#ead3b8"])[hsh(i, j) % (d < 3.8 ? 3 : 2)], side: r ? "#c98a64" : "#d3b08c", bare: true}); } });
    // the wash and its pan: a bed of cracked mud, a step lower, running out level in the open desert
    const wash = new Set(), inWash = (i, j) => { const a = i + .5, b = j + .5; return lineD(a, b, creek) < 1.05 + N1(i, j, 3) * .4 || POOL.some(([p, q, z]) => Math.hypot(a - p, (b - q) * 1.1) < z + N1(i, j, 3) * .7); };
    const MUD = ["#d8bfa4", "#d2b799", "#dec8ae"];
    m.each((i, j, t, mt) => { if (t === "void" || t === "rock" || !inWash(i, j)) return; wash.add(i + "," + j); m.set(i, j, "sand"); m.meta[i][j] = {base: CREEKZ, h: Math.min(GZ, CREEKZ + Math.max(0, j - 96) * .5), c: MUD[hsh(i, j) % 3], bare: true, side: "#b98a68", edge: "#c39a78", lip: "#c39a78"}; });
    m.each((i, j, t, mt) => { if (t === "sand" && !wash.has(i + "," + j) && j < 111 && [[1, 0], [-1, 0], [0, 1], [0, -1], [1, 1], [-1, -1]].some(([a, b]) => wash.has((i + a) + "," + (j + b)))) { mt.c = ["#cfa07a", "#c9986f", "#d4a884"][hsh(i, j) % 3]; mt.side = "#a87a58"; mt.h = Math.max(GZ - 2.6, Math.min(GZ, CREEKZ + Math.max(0, j - 96) * .5 + 1.6)); } });
    // the railway's bed of broken stone
    m.each((i, j, t, mt) => { if (t === "void" || t === "rock" || j < 56 || j > 103 || Math.abs(i + .5 - RAIL) > 1.6) return; mt.c = ["#c4a48e", "#bb9a84", "#ceb09a"][hsh(i, j) % 3]; mt.h = GZ; });
    // at night the light is the street's: the ground sinks away from it
    if (NIGHT) m.each((i, j, t, mt) => { if (t === "void" || !mt.c) return; const d = lineD(i + .5, j + .5, road), f = 1 - .3 * clamp((d - 5) / 15, 0, 1); mt.c = K.shade(mt.c, f); if (mt.side) mt.side = K.shade(mt.side, f); });
    const SPAN = new Map(), over = [];   // boards you walk on; what is painted on the ground, after it
    const h = (i, j) => { const q = SPAN.get(Math.floor(i) + "," + Math.floor(j)); if (q != null) return q; const t = (m.meta[Math.floor(i)] || [])[Math.floor(j)]; return t && t.h != null ? t.h : 0; };
    const kind = (i, j) => m.get(Math.floor(i), Math.floor(j));
    const objs = [];
    // all of a small world larger, from one point on the ground
    const grow = (S, a, b, z, s) => { const [x, y] = P(a, b, z), X = v => x + (v - x) * s, Y = v => y + (v - y) * s, c = [a * T, b * T, z];
      const ops = L => { for (const q of L) { if (q[0] === "p") for (let k = 0; k < q[1].length; k += 2) { q[1][k] = X(q[1][k]); q[1][k + 1] = Y(q[1][k + 1]); } else if (q[0] === "l") { q[1] = X(q[1]); q[2] = Y(q[2]); q[3] = X(q[3]); q[4] = Y(q[4]); q[6] *= s; } else if (q[0] === "t") { q[1] = [...q[1].slice(0, 4).map(v => v * s), X(q[1][4]), Y(q[1][5])]; } else { q[1] = X(q[1]); q[2] = Y(q[2]); q[3] *= s; q[4] *= s; } } };
      for (const it of S.items) { ops(it.ops); it.b = it.b.map((v, k) => c[k % 3] + (v - c[k % 3]) * s); it.sb = K.World.sbOf(it.b); } for (const L of [S.shadowP, S.pools, S.halos, S.water]) ops(L); };
    const shades = [], rideLights = [], wires = [];
    const obj = (fn, o = {}) => {
      const sub = new K.World(), ret = fn(sub);
      if (!sub.items.length) { W.adopt(sub); return ret; }
      if (o.scale) grow(sub, ...o.scale);
      // what rides away takes its shadow and its light along
      if (o.rides) { shades.push({ops: sub.shadowP, key: -45, id: "shade:" + o.id, alpha: NIGHT ? .35 : .24}); sub.shadowP = []; if (opts.motion) { rideLights.push(...[...sub.pools, ...sub.halos].map(g => ({id: o.id, g: g.slice(1)}))); sub.pools = []; sub.halos = []; } }
      const it = K.World.merge(sub);
      it.id = o.id || null; it.alpha = o.alpha; it.layer = o.layer || 0; it.open = o.open; it.solid = o.solid;
      objs.push(it); W.adopt(sub);
      return ret;
    };
    const npcs = [], spots = [], critters = [];
    const npc = (role, seed, pose, view, i, j, z, mood) => { npcs.push({role, seed: String(seed), pose, view, i, j, z, mood: mood || "calm"}); spot(pose, i, j, z, view); };
    const spot = (act, i, j, z, view, ai = i, aj = j) => { if (!spots.some(s => Math.hypot(s.i - i, s.j - j) < .3)) spots.push({act, i, j, z, view, ai, aj}); };

    /* ---------- the ground of the street: wheel tracks, the ore's rails, boardwalks before the fronts ---------- */
    for (const [s, c, a] of [[-1.5, "#d3b492", .55], [.7, "#cba985", .7], [1.7, "#d3b492", .5]]) ruts(over, soft(ROAD, 3), s, c, a);
    ruts(over, soft(LANE, 1), .3, "#d3b492", .5);
    const wood = Pr.rnd("wood");
    const walkway = (i0, j0, i1, j1, ax = "i", z = GZ + 3) => { const d = new K.World(), g = GZ - .4; if (ax === "i") for (let a = i0; a < i1 - .01; a += .5) d.box(a + .02, j0, g, a + .48, j1, z, PLANKS[Math.floor(wood() * 3)]); else for (let b = j0; b < j1 - .01; b += .5) d.box(i0, b + .02, g, i1, b + .48, z, PLANKS[Math.floor(wood() * 3)]); over.push(...K.World.merge(d).ops); for (let a = Math.round(i0); a < Math.round(i1); a++) for (let b = Math.round(j0); b < Math.round(j1); b++) SPAN.set(a + "," + b, z); };
    walkway(43.6, 70.2, 60.4, 71.5); walkway(88.2, 76.3, 109, 77.6); walkway(73.2, 85.4, 74.5, 96.6, "j");
    cartTrack(over, soft(TRACK, 3), () => GZ - .1, 0, 999); cartTrack(over, [[RAIL, 56.05], [RAIL, 103]], () => GZ, 0, 999, 1.3);
    walkway(110.6, 63.6, 113.2, 90.4, "j", GZ + 5);

    /* ---------- the two grand houses ---------- */
    const storeys = [], towers = [], labels = [], topParts = [], footprints = {}, streams = {}, grounds = {};
    const tp = (id, markup) => topParts.push({id, markup});
    for (const prov of ["claude", "chatgpt"]) {
      const S = PROVIDERS[prov], list = opts[prov] || [], z = GZ;
      const H = list.length <= 6 ? 40 : Math.max(30, 40 - (list.length - 6) * 2.5);
      const t = obj(w => tower(w, prov, S, list, z, H, NIGHT), {id: "building:" + prov});
      grounds["building:" + prov] = GZ; footprints["building:" + prov] = [S.i - .3, S.j - .3, S.i + S.w + .3, S.j + S.d + .3];
      t.storeys.forEach((s, k) => storeys.push({building: prov, index: k, kind: list[k].kind || "project", faces: s.faces, windows: s.windows, mount: s.mount}));
      towers.push({building: prov, antenna: t.antenna, chimney: t.chimney, empty: list.length === 0});
      t.blades.forEach((bl, k) => { tp(`plaque:${prov}:${k}`, bl.markup); tp(`plaquenum:${prov}:${k}`, bl.num); labels.push({building: prov, rect: bl.rect}); });
      streams[prov] = [[S.door, S.j + S.d + 2.1], [S.door, 77.2], [87, 77.2], [87, 79.6], [104.6, 79.6], [104.6, SR.j1 + .3]];
    }

    /* ---------- the telegraph and power house (the Server room): its wires run behind the houses into town ---------- */
    const si0 = SR.i0, sj0 = SR.j0, si1 = SR.i1, sj1 = SR.j1, zs = GZ, nR = 6, racksIn = (opts.racks || []).slice(0, 6), rackGeo = [];
    for (let k = 0; k < nR; k++) { const a = si0 + .85 + k * .9; rackGeo.push({i0: a, i1: a + .7, j0: sj1 - 1.6, j1: sj1 - .55, z0: zs + 1.2, z1: zs + 32}); }
    obj(w => { serverRoom(w, {zs, si0, sj0, si1, sj1, racks: racksIn, rackGeo, NIGHT});
      // its name on a false front like its neighbours', over the open side
      const b = sj1 - .5, z = zs + 46.4, T = "SERVER ROOM", s = 8.2, tw = K.measure(T, s, GAME, 900) / 16 + .9, a0 = si0 + 3.4 - tw / 2, a1 = a0 + tw; for (const a of [a0 + .3, a1 - .5]) w.box(a, b - .5, z, a + .2, b - .02, z + 8, "#4a4468");
      w.box(a0, b, z, a1, b + .2, z + 14.4, NIGHT ? "!#4a3a86" : "#4b3f86", {deco: {front: [[a0, z, a1, z + 1, "!#b98aff"], [a0, z + 13.4, a1, z + 14.4, "!#b98aff"]]}, text: [{f: "front", a: (a0 + a1) / 2, z: z + 4.2, t: T, s, c: "!#efe4ff", wt: 900, font: GAME}]}); if (NIGHT) w.halo((a0 + a1) / 2, b + .3, z + 7, 60, "#b98aff", .3); }, {id: "building:engine"});
    obj(w => serverFront(w, {zs, si0, sj0, si1, sj1}), {id: "engine:front"});
    grounds["building:engine"] = GZ; footprints["building:engine"] = [si0 - .1, sj0 - .1, si1 + .6, sj1 + .2];
    const racks = [], rackPanels = [], rackSpots = rackGeo.map(g => ({i: (g.i0 + g.i1) / 2, j: sj1 - .24, z: zs + 1.2, i0: g.i0, i1: g.i1, front: g.j1, z0: g.z0}));
    rackGeo.forEach((g, c) => {
      const q = (a0, a1, z0, z1) => [P(a0, g.j1, z0), P(a1, g.j1, z0), P(a1, g.j1, z1), P(a0, g.j1, z1)];
      racks.push({c, r: 1, pts: q(g.i0 + .06, g.i1 - .06, g.z0 + 25.2, g.z0 + 26.4)}); racks.push({c, r: 0, pts: q(g.i1 - .16, g.i1 - .08, g.z0 + 4, g.z0 + 20)});
      rackPanels.push({pts: q(g.i0, g.i1, g.z0, g.z1), box: [g.i0, g.i1, g.j1, g.z0, g.z1]});
    });
    const lamp = {i0: si0 + .51, j0: sj1 + .29, z0: zs + 36.2, i1: si0 + .79, j1: sj1 + .57, z1: zs + 39.2};
    const beacon = {pts: [P(lamp.i0, lamp.j0, lamp.z1), P(lamp.i1, lamp.j0, lamp.z1), P(lamp.i1, lamp.j0, lamp.z0), P(lamp.i1, lamp.j1, lamp.z0), P(lamp.i0, lamp.j1, lamp.z0), P(lamp.i0, lamp.j1, lamp.z1)], at: P((lamp.i0 + lamp.i1) / 2, lamp.j1, (lamp.z0 + lamp.z1) / 2)};
    if (NIGHT) W.pool(si0 + 3.5, sj1 + 1.4, GZ, 96, "#b98aff", .4);
    const POLES = [[99.9, 66.4], [90.6, 64.6], [80.6, 63.6], [70.8, 62.6], [59.6, 62.6], [47.6, 64.4]];
    // each wire's line, from the Server room outwards, for the current that runs through it
    const hang = (id, ...l) => { wires.push({id, pts: CampusMotion.hung(...l)}); return id; };
    POLES.forEach(([a, b], k) => { obj(w => telePole(w, a, b, h(a, b)), {id: "pole:" + k}); if (k) { const [c, d] = POLES[k - 1]; for (const [q, zz] of [[-.5, 72.4], [.45, 72.4], [-.5, 65.4]]) obj(w => wire(w, a, b + q, h(a, b) + zz, c, d + q, h(c, d) + zz, 7, NIGHT), {id: hang("wire:" + k + ":" + (q < 0 ? 0 : 1) + (zz > 70 ? "t" : "b"), c, d + q, h(c, d) + zz, a, b + q, h(a, b) + zz, 7), open: true}); } });
    for (const q of [-.5, .45]) obj(w => wire(w, POLES[0][0], POLES[0][1] + q, h(...POLES[0]) + 72.4, si0 + 1.2, sj0 + 1.2 + q, zs + 73, 4, NIGHT), {id: hang("wire:in" + (q < 0 ? 0 : 1), si0 + 1.2, sj0 + 1.2 + q, zs + 73, POLES[0][0], POLES[0][1] + q, h(...POLES[0]) + 72.4, 4), open: true});
    for (const [n, zz] of [[0, 73.2], [1, 66.2]]) for (const q of [-.5, .45]) obj(w => wire(w, si0 + 1.2, sj0 + 1.2 + q, zs + zz, si0 + 3.2, sj0 + 1.2 + q, zs + zz, 2.4, NIGHT), {id: "wire:roof" + n + (q < 0 ? 0 : 1), open: true});
    const pump = obj(w => windPump(w, 105.4, 66.4, h(105.4, 66.4), opts.motion), {id: "windpump"});
    obj(w => tankStand(w, 107.4, 62.8, h(107.4, 62.8), .9), {id: "tank:power"});

    /* ---------- the mine: the portal in the mesa's foot, the shaft tower on the ledge over it, the assay office beside it ---------- */
    const mineIn = opts.mine || {}, digging = !!mineIn.digging, lessons = Math.max(0, Math.min(12, mineIn.lessons | 0)), mine = {}, hits = {};
    { const z = GZ, O = {...AO, z};
      obj(w => assayOffice(w, O, lessons, NIGHT), {id: "building:office"}); obj(w => officeFront(w, O, NIGHT), {id: "office:front"});
      grounds["building:office"] = z; footprints["building:office"] = [O.i0 - .1, O.j0 - .1, O.i1 + .1, O.j1 + .4];
      mine.clerk = {i: O.i0 + 2.9, j: O.j1 - .78, z: z + 6, view: "SW", pose: "typeB", cast: CLERK, name: "clerk"};
      const F = {i0: 39.6, j0: 64.4, i1: 41.4, j1: 66.2, z: GZ + 57};
      const top = obj(w => headframe(w, F), {id: "building:mine"});
      for (let k = 0; k < 4; k++) obj(w => sheave(w, F, k / 4 * Math.PI / 4), {id: k ? "mine:wheel:" + k : "mine:wheel"});
      const pi = MINE.portal, pj = MINE.edge;
      grounds["building:mine"] = z; footprints["building:mine"] = [pi - 1.4, pj, pi + 1.4, pj + 1];
      obj(w => minePortal(w, pi, pj, z, digging, NIGHT), {id: "mine:portal"});
      obj(w => oreCart(w, pi - .98, pj + 2.4, z), {id: "mine:cart"});
      mine.wheel = P((F.i0 + F.i1) / 2, (F.j0 + F.j1) / 2 + .04, F.z + top.wheelZ);
      mine.portal = {i: pi, j: pj, z};
      mine.spots = [{i: pi - .3, j: pj + .9, z, view: "SW", pose: "crouch", cast: MINERS[0], name: "minerA"}, {i: pi + 2.5, j: pj + 3.7, z, view: "SW", pose: "crouch", cast: MINERS[1], name: "minerB"}];
      mine.cartRun = [[pi, pj + 2.4, z], [pi, pj + .8, z]];
      hits["building:mine"] = [[F.i0 - 1.8, F.j0 - .2, F.i1 + .2, F.j1 + .2, F.z + 112], [pi - 1.4, pj, pi + 1.4, pj + 1, z + 48]];
      hits["building:office"] = [[O.i0, O.j0, O.i1, O.j1 + .2, z + 68]];
      spot("ask", O.i0 + 3.1, O.j1 + .95, z + 3, "NE");
      obj(w => oreHeap(w, 43.1, 71.2, GZ), {id: "ore:heap"}); obj(w => pitProps(w, 36.9, 70.3, GZ), {id: "ore:props"});
      obj(w => oreHeap(w, 111.8, 84.4, GZ + 5), {id: "ore:tip"});
    }

    /* ---------- the water tower at the head of the street: what waits for you. The quest pillar's job, under its old name "fountain" ---------- */
    const waiting = opts.waiting || 0, quests = (opts.quests || []).slice(0, 2);
    const LT = obj(w => waterTower(w, WT.i, WT.j, GZ, waiting, NIGHT), {id: "fountain"});
    obj(w => wantedBoard(w, WT.ib, WT.j0, WT.j1, GZ, waiting, quests, NIGHT), {id: "fountain:board"});
    hits.fountain = [[WT.ib - .1, WT.j0, WT.ib + .3, WT.j1, GZ + 62], [WT.i - 1.8, WT.j - 1.8, WT.i + 1.8, WT.j + 1.8, LT.top]];
    grounds.fountain = GZ; footprints.fountain = [WT.i - 2, WT.j0, WT.ib + .4, WT.j1];
    // (the drops the app lets fly along the fountain's jets: here the tank's leak)
    const jets = [[[WT.i + .9, WT.j + 1.4], 74, 4], [[WT.i + 1.5, WT.j + .4], 74, 4]].map(([[a, b], z0, z1]) => [P(a, b, z0), P(a + .1, b + .1, z1)]);

    /* ---------- the Department of Reviews: a grey office from another century, between the grand house and the telegraph ---------- */
    const reviewsIn = opts.reviews;
    if (reviewsIn) {
      obj(w => reviewOffice(w, {...RO, z: GZ}, reviewsIn, NIGHT), {id: "building:reviews"});
      grounds["building:reviews"] = GZ; footprints["building:reviews"] = [RO.i0 - .1, RO.j0 - .1, RO.i1 + .1, RO.j1 + .3];
      hits["building:reviews"] = [[RO.i0, RO.j0, RO.i1, RO.j1, GZ + 40]];
      obj(w => vulture(w, RO.i0 + 6.4, RO.j0 + .1, GZ + 41.7), {id: "vulture:clerks", open: true});
      // paper that got away, along the boards and into the street
      const r = Pr.rnd("paper"); for (const [a, b] of [[91.2, 76.7], [93.4, 77.2], [95.1, 76.6], [97.3, 77.1], [99.2, 76.8], [100.9, 77.2], [94.2, 78.4], [97.9, 78.7], [92.2, 79.1], [101.6, 79], [88.8, 78.2]]) { const z = h(a, b) + .06, t = r() * 3, u = Math.cos(t) * .16, v = Math.sin(t) * .16; over.push(["p", [P(a + u, b + v, z), P(a - v * .8, b + u * .8, z), P(a - u, b - v, z), P(a + v * .8, b - u * .8, z)].flat(), K.lit("#fbf8f0", [0, 0, 1]), null, 0]); }
    } else {   // no department yet: a lot to let, staked out
      for (const [k, [a, b, c, d]] of [[RO.i0 + .4, RO.j0 + .4, RO.i1 - .4, RO.j0 + .4], [RO.i0 + .4, RO.j0 + .4, RO.i0 + .4, RO.j1 - .3]].entries()) obj(w => fence(w, a, b, c, d, GZ), {id: "lot:fence:" + k});
      obj(w => { for (const a of [92.6, 96]) w.box(a - .1, 74.2, GZ, a + .1, 74.4, GZ + 34, POST); w.box(92.2, 74.4, GZ + 16, 96.4, 74.56, GZ + 32, "#efe3cc", {deco: {front: [[92.2, GZ + 16, 96.4, GZ + 17.4, "#8e3b2e"], [92.2, GZ + 30.6, 96.4, GZ + 32, "#8e3b2e"]]}, text: [{f: "front", a: 94.3, z: GZ + 21, t: "LOT TO LET", s: 7, c: "#7a2e22", wt: 900, font: GAME}]}); }, {id: "lot:sign"});
    }

    /* ---------- the other fronts ---------- */
    const fronts = {
      saloon: {face: "j", u0: SA.i0, u1: SA.i1, v0: SA.j0, v1: SA.j1, h: 76, fh: 88, col: "#3f7f94", trim: "#f0e2c8", side: "#8fa5a4", roof: "#8d7868", name: "SALOON", nz: 72, s: 9.4, board: "#7a2e2a", ink: "#f8ead0", door: 55, dw: .72, dh: 31, swing: "#c98a5e", awn: 42, rail: true, pz: 3, top: "round", awc: "#7a9a9c",
        wins: [[52.7, 13, 1.1, 20], [57.3, 13, 1.1, 20], [52.6, 49, .7, 17], [54.2, 49, .7, 17], [55.8, 49, .7, 17], [57.4, 49, .7, 17]]},
      store: {face: "i", u0: ST.j0, u1: ST.j1, v0: ST.i0, v1: ST.i1, h: 42, fh: 62, col: "#efe4d0", trim: "#2f6f78", side: "#c9b9a2", roof: "#7f8c92", name: "GENERAL STORE", nz: 47, s: 7, board: "#2f6f78", ink: "#fbf0dc", door: 88.3, dh: 30, doorc: "#2f6f78", awn: 38, pz: 3, top: "step", wins: [[87, 12, 1, 18], [89.6, 12, 1, 18]]},
      barber: {face: "i", u0: BB.j0, u1: BB.j1, v0: BB.i0, v1: BB.i1, h: 40, fh: 55, col: "#c8d9dc", trim: "#a8483c", side: "#a9b4b2", roof: "#a2604e", name: "BARBER", nz: 42, s: 7.4, board: "#a8483c", ink: "#fbf0dc", door: 95.1, dh: 30, doorc: "#a8483c", wins: [[93.6, 12, 1.2, 19]]},
      baths: {face: "i", u0: BA.j0, u1: BA.j1, v0: BA.i0, v1: BA.i1, h: 36, fh: 50, col: "#c98f96", trim: "#f3e6d4", side: "#a8938a", roof: "#8f9a86", name: "BATHS", nz: 38, s: 7.4, board: "#5e3f52", ink: "#fbf0dc", door: 90, dh: 29, doorc: "#5e3f52", top: "step", wins: [[88.9, 15, .8, 14], [91.1, 15, .8, 14]]},
      livery: {face: "i", u0: LV.j0, u1: LV.j1, v0: LV.i0, v1: LV.i1, h: 36, fh: 49, col: "#c4705c", trim: "#f4e6d0", side: "#c08a78", roof: "#76898c", name: "LIVERY", nz: 37, s: 7.4, board: "#5a3230", ink: "#f8ead0", door: 87.5, dw: 1.1, dh: 33, doorc: "#9c4e40", barn: true, wins: []}
    };
    for (const [k, o] of Object.entries(fronts)) obj(w => shop(w, {...o, z: GZ, NIGHT}), {id: "house:" + k});
    obj(w => { w.box(73.05, 92.9, GZ + 3, 73.3, 93.15, GZ + 7, "#5a4a48"); for (let k = 0; k < 7; k++) w.box(73.08, 92.93, GZ + 7 + k * 3, 73.27, 93.12, GZ + 10 + k * 3, ["#f6f0e6", "#c8483c", "#f6f0e6", "#3f6fa0"][k % 4]); w.box(73.05, 92.9, GZ + 28, 73.3, 93.15, GZ + 31, "#5a4a48"); }, {id: "barber:pole"});
    obj(w => smithy(w, SM, GZ, NIGHT), {id: "house:smithy"});
    obj(w => chapel(w, CH, GZ + 14, NIGHT), {id: "house:church"});
    obj(w => outhouse(w, 66.6, 94.4, h(66.6, 94.4)), {id: "outhouse"});
    obj(w => laundry(w, 80.2, 92.6, h(80.2, 94), 3.2), {id: "laundry"}); 
    for (const [k, [a, b]] of [[50.55, 69.5], [51.8, 91], [81, 91.4], [97.9, 95]].entries()) obj(w => barrel(w, a, b, h(a, b)), {id: "barrel:" + k});
    for (const [k, [a, b, q]] of [[73.8, 91.7, .26], [100.6, 75.6, .3]].entries()) obj(w => crate(w, a, b, h(a, b), q), {id: "crate:" + k});

    /* ---------- the halt at the end of the line ---------- */
    const zr = GZ + .5, zp = GZ + 5;
    obj(w => haltShelter(w, 110.9, 64.4, 112.7, 68.6, zp, NIGHT), {id: "halt"});
    obj(w => townGate(w, 109.9, 79, 86.6, GZ - .4, NIGHT), {id: "gate"});
    const TS = 1.3; for (const [id, fn, b] of [["engine", engine, 96], ["tender", tender, 89.3], ["ore", oreWagon, 86.2], ["coach", coach, 81.2]]) obj(w => fn(w, RAIL, b, zr, NIGHT), {id: "train:" + id, scale: [RAIL, b, zr, TS], rides: true});
    obj(w => steam(w, RAIL, 96 - 1.2 * TS, zr + 43 * TS, 0, 1.15, NIGHT), {id: "steam:stack", open: true}); obj(w => steam(w, RAIL + .95, 94.5, zr + 9, 1, .34, NIGHT), {id: "steam:cylinder", open: true});
    obj(w => tunnelBack(w, RAIL, 56, GZ, NIGHT), {id: "tunnel:back"}); obj(w => tunnelFront(w, RAIL, 56, GZ), {id: "tunnel:front", open: true});
    obj(w => bufferStop(w, RAIL, 102.4, GZ), {id: "buffers"}); obj(w => stopBlock(w, 105.9, 84.7, GZ), {id: "buffers:ore"});

    /* ---------- wagons and animals ---------- */
    const TX = 71.7, TY = 73.2, cars = [];
    obj(w => chuckWagon(w, TX, TY, GZ, NIGHT), {id: "foodtruck"});
    const vents = [{at: P(TX - .6, TY, GZ + 52), on: "foodtruck"}];
    // (they stand: the street is the walkers'. What drives here is the train)
    for (const [id, fn, a, b] of [["wagon:coach", stagecoach, 49.4, 76.6], ["wagon:ox", oxCart, 83, 79.9]]) obj(w => fn(w, a, b, GZ - .4, NIGHT), {id, scale: [a, b, GZ - .4, 1.2]});
    for (const [k, [a, b, ax, L]] of [[54.9, 72, "i", 5], [63, 74.7, "i", 2.6], [79.8, 75.7, "i", 2.2], [77.3, 85.6, "j", 2.2]].entries()) obj(w => hitch(w, a, b, h(a, b), ax, L), {id: "hitch:" + k});
    for (const [k, [a, b, d, c, o]] of [[53.6, 72.6, "i-", "#8a5a42", {saddle: "#c9a27e"}], [56.4, 72.6, "i+", "#e4d8c8", {saddle: "#7a3a30", mane: "#a89a8a"}], [63, 75.3, "i-", "#5e4038", {saddle: "#b98a68", sock: "#e6d8c8"}], [79.1, 85.6, "i-", "#a8745a", {}]].entries()) obj(w => horse(w, a, b, h(a, b), d, c, o), {id: "horse:" + k});
    const CO = {i0: 53, j0: 84.6, i1: 62.4, j1: 91.4}, zc = GZ; for (const [k, s] of [[CO.i0, CO.j0, CO.i1, CO.j0], [CO.i0, CO.j0, CO.i0, CO.j1], [CO.i1, CO.j0, CO.i1, CO.j1], [CO.i0, CO.j1, 56.4, CO.j1], [58.6, CO.j1, CO.i1, CO.j1]].entries()) obj(w => fence(w, ...s, zc), {id: "corral:" + k});
    for (const [k, [a, b, d, c, o]] of [[55.6, 87, "i+", "#b9805e", {graze: true}], [59.6, 88.6, "j+", "#6e4a3e", {sock: "#e6d8c8"}], [59.6, 86, "i+", "#d9c8b4", {mane: "#8a7a6e"}]].entries()) obj(w => horse(w, a, b, zc, d, c, o), {id: "horse:c" + k});
    obj(w => trough(w, 55.4, 90, zc, "i"), {id: "trough:0"}); obj(w => trough(w, 83.9, 75.9, GZ, "i"), {id: "trough:1"}); obj(w => trough(w, 66.9, 75.2, GZ, "i"), {id: "trough:2"});
    for (const [k, [a, b, d, c]] of [[74.6, 53.6, "i+", "#a8745a"], [78.6, 50.4, "j+", "#e0cdb8"], [71.6, 49.6, "i-", "#7a5244"], [78.8, 57.4, "i-", "#c9987a"]].entries()) obj(w => ox(w, a, b, h(a, b), d, c, true), {id: "cattle:" + k});
    obj(w => woodStack(w, 52.6, 82.6, GZ, 2.4), {id: "wood:0"}); obj(w => woodStack(w, 89.4, 94.6, GZ, 1.8), {id: "wood:1"}); obj(w => woodStack(w, 61.6, 63.4, h(62, 63), 1.8), {id: "wood:2"});
    obj(w => sacks(w, 73.7, 87, GZ + 3), {id: "sacks:0"}); obj(w => sacks(w, 111.6, 88.2, GZ + 5), {id: "sacks:1"});
    for (const [k, s] of [[86, 89.4, 88.8, 89.4], [65.6, 84.4, 68, 84.4], [65.6, 84.4, 65.6, 88.6], [79.4, 66, 85.8, 66]].entries()) obj(w => fence(w, ...s, h(s[0], s[1])), {id: "yard:" + k});
    obj(w => dog(w, 76.1, 76, h(76.1, 76)), {id: "dog"});

    /* ---------- oil lamps down the street and the lane ---------- */
    const LAMPS = [[51, 72.1], [58.9, 73], [77.3, 75], [86.1, 75.6], [100.6, 78], [46.4, 80.2], [58.4, 81.4], [68.2, 84], [81.6, 84.2], [90.4, 85.4], [101.6, 86.8], [77.5, 92.8], [77.4, 98.6], [88.8, 60.2]];
    for (const [k, [a, b]] of LAMPS.entries()) obj(w => oilLamp(w, a, b, h(a, b), NIGHT), {id: "lantern:" + k});
    for (const [k, [a, b]] of [[110.95, 71.8]].entries()) obj(w => oilLamp(w, a, b, zp, NIGHT), {id: "lantern:halt:" + k});

    /* ---------- the wash: a dry cave, Joshua trees and the tallest cactus along the banks ---------- */
    obj(w => spring(w, SPRING.c, SPRING.j, CREEKZ, NIGHT), {id: "spring"});
    const rt = Pr.rnd("joshua");
    for (const [k, [a, b, H]] of [[32.5, 84.5, 40], [50.4, 99.4, 46], [60.6, 102.8, 52], [82.4, 107.4, 44]].entries()) obj(w => joshua(w, a, b, h(a, b), H, rt), {id: "joshua:" + k, solid: [a - .3, b - .3, a + .3, b + .3]});
    for (const [k, [a, b, H]] of [[41.6, 83.8, 46], [44.4, 95, 62], [59.4, 94.4, 54], [68.6, 107.6, 58], [73.4, 109.4, 38], [57.6, 92.6, 34], [38.2, 90.2, 50]].entries()) obj(w => saguaro(w, a, b, h(a, b), H, rt), {id: "cactus:wash" + k, solid: [a - .3, b - .3, a + .3, b + .3]});

    /* ---------- outside town: the camp fire, bones, a dead tree with its bird ---------- */
    const FR = [97.6, 103.6], zf = h(...FR); obj(w => campfire(w, ...FR, zf, NIGHT), {id: "campfire"});
    obj(w => logs(w, FR[0] - .2, FR[1] - 2.2, zf, "i", 1, 2), {id: "log:0"}); obj(w => logs(w, FR[0] - 2.1, FR[1] + .1, zf, "j", 1, 1.8), {id: "log:1"});
    spot("sit", FR[0] - .7, FR[1] - 1.9, zf + 4.6, "SW", FR[0] - .7, FR[1] - 1.4); spot("sit", FR[0] - 1.8, FR[1] + .1, zf + 4.6, "SE", FR[0] - 1.3, FR[1] + .1);
    obj(w => deadTree(w, 90.4, 99.4, h(90.4, 99.4)), {id: "tree:dead"}); obj(w => vulture(w, 90.97, 99.4, h(90.4, 99.4) + 36), {id: "vulture:tree", open: true});

    /* ---------- people ---------- */
    npc("pm", 171, "wave", "SW", 38.4, 73, h(38, 73), "happy"); npc("dev", 157, "read", "NW", 37.6, 77.5, h(37, 77)); npc("tester", 118, "mug", "NE", 66.1, 80.7, h(66, 80.7)); npc("devops", 16, "idle", "NE", 60, 72.9, h(60, 72.9));
    npc("researcher", 2, "read", "SW", 45.5, 71.1, GZ + 3); npc("lead", 3, "mug", "SW", 79.9, 78.8, h(80, 78.8)); npc("sales", 7, "sit", "SW", FR[0] - .7, FR[1] - 1.9, zf + 4.6); npc("dev", 23, "sit", "SE", FR[0] - 1.8, FR[1] + .1, zf + 4.6);
    npc("marketing", 5, "wave", "SW", 111.7, 69.9, zp, "happy"); npc("designer", 5, "idle", "SE", 73.9, 92.9, GZ + 3); npc("lead", 2, "point", "NW", 74.6, 101.6, h(74.6, 101.6)); npc("dev", 12, "idle", "SE", 98.2, 92.7, h(98.2, 92.7));
    for (const [a, b, v] of [[38.4, 73, "NW"], [37.6, 77.5, "NW"], [37, 72, "NW"]]) spot("look", a, b, h(a, b), v);
    for (const [a, b, v] of [[74.6, 101.6, "NW"], [76.4, 104.4, "NW"]]) spot("look", a, b, h(a, b), v);
    // more to do about town: the horses in the corral, the store's and the saloon's porch, the platform, the church, the smithy
    for (const [act, a, b, v] of [["point", 57, 82.8, "SW"], ["idle", 60, 82, "SW"], ["mug", 49.5, 71.1, "SW"], ["read", 90.1, 74.9, "NE"], ["idle", 99.7, 76, "NE"], ["look", 110.9, 72.9, "SE"], ["wave", 107.9, 77.9, "SW"], ["mug", 73.8, 96.5, "SE"], ["read", 88.9, 60.6, "SW"], ["point", 98.9, 90.6, "SW"], ["idle", 94.9, 98.9, "SE"], ["read", 54.9, 77.9, "SW"]]) spot(act, a, b, h(a, b), v);

    obj(w => { const o = []; stones(o, 85.6, 99.4, h(85.6, 99.4), 1.1, Pr.rnd("liz")); w.raw(o, 85.1, 99, h(85.6, 99.4), 86.4, 99.8, h(85.6, 99.4) + 10); lizard(w, 85.6, 99.36, h(85.6, 99.4) + 10); }, {id: "lizard"});

    /* ---------- what grows and lies about: little in town, more towards the rock ---------- */
    const boxT = objs.map(it => [it.b[0] / T, it.b[1] / T, it.b[3] / T, it.b[4] / T, it.b[5]]), byDiag = [], plants = [], lone = [];
    const near = (a, b, r) => boxT.some(([p, q, x, y]) => a > p - r && a < x + r && b > q - r && b < y + r) || npcs.some(n => Math.hypot(n.i - a, n.j - b) < r + .5) || spots.some(n => Math.hypot(n.i - a, n.j - b) < r + .4);
    const waysD = (a, b) => Math.min(lineD(a, b, church), lineD(a, b, camp), segD(a, b, ...LANE) - .8, lineD(a, b, TRACK) + .3);
    const flatAt = (a, b, r) => { const z = h(a, b); return [[-r, -r], [r, -r], [-r, r], [r, r]].every(([p, q]) => kind(a + p, b + q) === "sand" && Math.abs(h(a + p, b + q) - z) < .1); };
    const behindMill = (a, b) => Math.abs(a - b - 39) < 2.4 && a > 90 && a < 105; // nothing leafy that would seem to grow out of the wheel
    // (rails and boards are painted after the ground: a plant that stands before them would be crossed by them)
    const boards = [[43.6, 70.2, 60.4, 71.5], [88.2, 76.3, 109, 77.6], [73.2, 85.4, 74.5, 96.6], [110.6, 63.6, 113.2, 90.4]];
    const underRail = (a, b) => [0, .5, 1, 1.5, 2, 2.6].some(q => lineD(a - q, b - q, TRACK) < 1.2 || (Math.abs(a - q - RAIL) < 1.5 && b - q > 55.6 && b - q < 103.6) || boards.some(([c, d, e, f]) => a - q > c - .3 && a - q < e + .3 && b - q > d - .3 && b - q < f + .3));
    const put = (fn, a, b, ...q) => { const d = Math.floor(a) + Math.floor(b); fn(byDiag[d] = byDiag[d] || [], a, b, h(a, b), ...q); plants.push([a, b]); };
    m.each((i, j, t, mt) => {
      // every tile its own dice: nothing moves elsewhere when a department opens or a tower grows
      const rg = Pr.rnd("range" + i + "," + j), u = rg(), v = rg(), x = rg(), a = i + .2 + v * .6, b = j + .2 + x * .6; if (t !== "sand" || mt.h < 0 && mt.h > -6 && u > .2 || mt.h < -6 || i < 2 || j < 2 || wash.has(i + "," + j)) return;
      const rd = lineD(a, b, road), w = waysD(a, b), off = offH(a, b); if (rd < 4.6 || w < 1.7 || Math.abs(a - RAIL) < 2 || underRail(a, b) || [[-1.3, 0], [1.3, 0], [0, -1.3], [0, 1.3]].some(([p, q]) => rise(i, j) !== rise(Math.floor(a + p), Math.floor(b + q))) || near(a, b, .75) || plants.some(([p, q, s]) => Math.abs(p - a) < (s || .9) && Math.abs(q - b) < (s || .9))) return;
      const wild = clamp((Math.min(rd, off + 2) - 4) / 9, .25, 1), gn = N1(a, b, .9) + (blk(i, j, 2) % 10) / 22, grove = N1(a + 33, b - 12, 1.1) + N1(a, b + 50, 2.6) * .4, sage = gn > .6, calm = grove < .16 && !sage, [px, py] = toPx(a, b), home = px > -60 && px < 1760 && py > -20 && py < 1330;
      if (u < .026 * wild && rd > 7 && off > 3.4 && flatAt(a, b, .8) && !near(a, b, 2)) { const H = 28 + v * v * 40; if (home) obj(w => saguaro(w, a, b, h(a, b), H, rg), {id: "cactus:" + plants.length, solid: [a - .25, b - .25, a + .25, b + .25]}); else { const s = new K.World(); saguaro(s, a, b, h(a, b), H, rg); const d = i + j; (byDiag[d] = byDiag[d] || []).push(...K.World.merge(s).ops); W.adopt(s); lone.push([i, j, H]); } plants.push([a, b, 2.2]); }
      else if (calm ? u > .014 && u < .998 : false) return;
      else if (u < .045 * wild) put(prickly, a, b, rg); else if (u < .058 * wild) put(barrelCactus, a, b, rg); else if (u < .08 * wild) { if (flatAt(a, b, 1.1) && !behindMill(a, b) && !plants.some(([p, q]) => Math.abs(p - a) < 1.8 && Math.abs(q - b) < 1.8)) { put(agave, a, b, .8 + v * .5, rg); plants[plants.length - 1].push(1.8); } }
      else if (u < (sage ? .26 : .13)) put((o, p, q, z, r) => bush(o, p, q, z, {r: .18 + v * v * .32, H: 5 + x * 7, c: ["#97a88a", "#8a9d80", "#a5b496"][Math.floor(v * 3)]}, () => .5), a, b, rg);
      else if (u < (sage ? .42 : .24)) put(dryGrass, a, b, rg); else if (u < (sage ? .43 : .26)) put(stones, a, b, .5 + v * .6, rg); else if (u > .998 && flatAt(a, b, .4)) put(tumbleweed, a, b, rg);
    });
    for (const [a, b] of [[45.6, 81.2], [87.6, 86.4], [103.2, 90.6], [104.6, 97.6]]) if (!near(a, b, .5)) put(tumbleweed, a, b, Pr.rnd("tw" + a));
    for (const [a, b] of [[107.4, 99.6], [78.6, 58.6], [41.6, 87.6], [67.2, 101.2]]) if (kind(a, b) === "sand") put(bones, a, b);

    /* ---------- the ground, row by row, with what grows on it; then what lies on it ---------- */
    // (the mud's cracks: a crooked net, each tile its own)
    const crackAt = (o, i, j, z) => { const g = Pr.rnd("mud" + i + "," + j), c = K.lit("#a98668", [0, 0, 1]), x = i + .2 + g() * .6, y = j + .2 + g() * .6; for (const [p, q] of [[i, j + .3 + hsh(i, j) % 4 * .1], [i + 1, j + .3 + hsh(i + 1, j) % 4 * .1], [i + .3 + hsh(j, i) % 4 * .1, j], [i + .3 + hsh(j + 1, i) % 4 * .1, j + 1]]) if (g() < .8) o.push(["l", ...P(x, y, z), ...P(p, q, z), c, .9, null, null]); };
    for (const t of wash) { const [i, j] = t.split(",").map(Number), d = i + j; if (m.get(i, j) === "sand") crackAt(byDiag[d] = byDiag[d] || [], i, j, h(i, j)); }
    G.terrain(W, m, th, {after: d => { for (const q of byDiag[d] || []) W.base.push(q); }});
    W.base.push(...over);
    // the desert all round it: the same sand, rock and growth, simpler, fading to one colour (the app's backdrop) far out
    const BACK = K.lit(NIGHT ? K.shade("#e2bc98", .7) : "#e2bc98", [0, 0, 1]), kept = DESERTS[NIGHT] = DESERTS[NIGHT] || {}, open = kept.open || (kept.open = desert(W, {isLand, N1, hsh, blk, WIDE, MESAS, FAR, mesa: (i, j) => { const e = mesa(i, j, WIDE, 0); return [e, scree]; }, sandC, inWash, MUD, crackAt, STRATA, toPx, P, NIGHT, BACK}));
    kept.ops = kept.ops || W.under;

    /* ---------- the air: birds of prey over the mesa, a balloon ---------- */
    for (const [k, [x, y, z, up]] of [[560, 90, 190, 1], [610, 62, 200, 0], [500, 58, 210, 0], [1560, 210, 90, 1], [60, 1130, 60, 0]].entries()) { const [a, b] = at(x, y + z * 1.08); obj(w => Pr.flyer(w, a, b, z, {up, col: k < 3 ? "#4a3a40" : "#8a5c40", tip: k < 3 ? "#2e2428" : "#5a3a2c"}), {layer: 2, id: "flyer:" + k}); }
    const far = [], BAL = [...at(1400, 330), 178];
    far.push([balloon(...BAL, NIGHT, W), 2, 1, "balloon"]);

    /* ---------- depth ---------- */
    const order = K.sortItems(objs), behind = objs.__behind, keyOf = new Map(), idx = new Map(objs.map((o, k) => [o, k]));
    for (const it of order) {
      let k = (it.b[3] + it.b[4]) / T;
      for (const q of behind[idx.get(it)] || []) { const kq = keyOf.get(objs[q]); if (kq != null && kq + .01 > k) k = kq + .01; }
      keyOf.set(it, k);
    }
    /* ---------- where people walk ---------- */
    let tiles = ""; const heights = [];
    for (let i = 0; i < NI; i++) for (let j = 0; j < NJ; j++) {
      const t = m.get(i, j), mt = m.meta[i][j], brink = t === "sand" && rise(i, j) && [[1, 0], [-1, 0], [0, 1], [0, -1]].some(([a, b]) => !rise(i + a, j + b)), dry = !brink && (t === "path" || (t === "sand" && mt.h > -1.5));
      tiles += SPAN.has(i + "," + j) || dry ? "1" : t === "void" ? "0" : "3";
      heights.push(+h(i + .5, j + .5).toFixed(2));
    }
    const moves = /^(car|flyer|bird|duck|cloud|mine):/;
    const solids = objs.filter(it => !it.open && !moves.test(it.id || "") && it.b[2] < h((it.b[0] + it.b[3]) / 2 / T, (it.b[1] + it.b[4]) / 2 / T) + 20)
      .map(it => (it.solid || [it.b[0] / T, it.b[1] / T, it.b[3] / T, it.b[4] / T]).map(v => +v.toFixed(3))).concat(critters);
    const r3 = v => +v.toFixed(3);
    const walk = {ni: NI, nj: NJ, tiles, heights, solids, spots: spots.map(s => ({...s, i: r3(s.i), j: r3(s.j), z: r3(s.z), ai: r3(s.ai), aj: r3(s.aj)}))};
    const boxes = objs.filter(it => !(it.id || "").startsWith("car:")).map(it => ({i0: it.b[0] / T, j0: it.b[1] / T, i1: it.b[3] / T, j1: it.b[4] / T, key: keyOf.get(it), id: it.id || null, h: it.b[5]}));
    const out = objs.map(it => ({ops: it.ops, key: keyOf.get(it) + (it.layer === 2 ? 300 : 0), id: it.id || null, alpha: it.alpha}));
    far.forEach(([ops, layer, alpha, id], k) => out.push({ops, key: 500 + k, id, alpha}));
    out.push(...shades);
    // what the app moves (campus-motion.js): parts it takes out when it needs them, and where things run
    let motion = null;
    if (opts.motion) {
      for (let k = 0; k < 2; k++) { const ops = []; tumbleweed(ops, 0, 0, 0, Pr.rnd("roll" + k)); out.push({ops, key: 0, id: "roll:" + k}); }
      const f0 = [SM.i1 - 1.5, SM.j1 - 1.35];
      // what stops the blowing sand: rock, houses and the painted cactus, and all the ground a mesa hides behind it
      const D0 = -40, DN = 220, shut = new Uint8Array(DN * DN), bar = (i, j) => { i -= D0; j -= D0; if (i >= 0 && j >= 0 && i < DN && j < DN) shut[i * DN + j] = 1; };
      for (let i = D0; i < D0 + DN; i++) for (let j = D0; j < D0 + DN; j++) { const t = m.get(i, j), H = isLand(i, j) ? (t === "rock" ? m.meta[i][j].h : rise(i, j)) : open(i, j); if (H > 5) for (let k = 0; k <= H * 1.08 / 16 + .5; k++) bar(i - k, j - k); }
      for (const [i, j, H] of [...open.stand, ...lone]) for (let k = 0; k <= H * 1.08 / 16; k++) bar(i - k, j - k);
      for (const [p, q, r2, s2] of HOUSES) for (let i = Math.floor(p); i < r2; i++) for (let j = Math.floor(q); j < s2; j++) bar(i, j);
      motion = {sand: CampusMotion.seaMap({X0: D0, Y0: D0, XN: DN, YN: DN, isLand: (i, j) => shut[(i - D0) * DN + j - D0] === 1}, GZ, 1), devils: [[[104.4, 113.9], [101.2, 92.3], [119.9, 116.2]], [[65.5, 110.7], [38.4, 109.7], [71.5, 110.3]]], wires, pump, rideLights,
        train: {rail: RAIL, half: 1.5, mouth: 56, z: GZ, top: 60, stack: P(RAIL, 96 - 1.2 * TS, zr + 43 * TS), away: 48},
        fires: [{at: P(...FR, zf + 12), on: "campfire", r: 1}], sparks: [{at: P(f0[0] + .2, f0[1], GZ + 17), on: "house:smithy"}],
        rolls: [[[72.5, 97.5], [112, 97]], [[58.5, 77], [105, 80]]], laundry: true};
    }

    /* ---------- the two framings: home (the street) and world (the town and the desert round it) ---------- */
    const home = [HOME[0] - HOME[2] / 2, HOME[1] - HOME[2] / 1.37 / 2, HOME[0] + HOME[2] / 2, HOME[1] + HOME[2] / 1.37 / 2], world = [-1720, 100, 1720, 2060];
    return {P, parts: {island: home, sea: BACK, world, under: kept.ops, base: W.base, water: W.water, shadows: W.shadowP, light: [...W.pools, ...W.halos], objs: out, boxes, topParts, hits, racks, rackPanels, beacon, labels, storeys, towers, footprints, grounds, streams, lanes: LANES, npcs, rackSpots,
      fountain: P(WT.ib + .2, (WT.j0 + WT.j1) / 2, GZ + 30), lamp: LT.lamp, burner: P(BAL[0], BAL[1], BAL[2] - 21), jets, fall: [], cascade: [], vents, cars, ducks: [], walk, view: home, mine, motion}};
  }

  /* ---------- the desert beyond the town's own map: painted on the underlay, in the same blocks ---------- */
  function desert(W, o) {
    const {isLand, N1, hsh, blk, WIDE, mesa, sandC, inWash, MUD, crackAt, STRATA, toPx, P, NIGHT, BACK} = o, U = W.under, Z = GZ, dim = c => NIGHT ? K.shade(c, .7) : c, top = c => K.lit(dim(c), [0, 0, 1]);   // (by night as dark as the town's own ground away from its lamps)
    const L = -2620, R = 4320, T0 = -1040, B0 = 2560;   // how far it is drawn (the plan's px)
    const num = c => { const v = parseInt(c.slice(1), 16); return [v >> 16, v >> 8 & 255, v & 255]; }, back = num(BACK[0] === "#" ? BACK : "#e2bc98");
    const fade = (c, t) => { if (t <= 0 || c[0] !== "#") return c; const a = num(c); return "#" + a.map((v, k) => Math.round(v + (back[k] - v) * t).toString(16).padStart(2, "0")).join(""); };
    const quad = (O, a0, b0, a1, b1, z, c, seam = .5) => O.push(["p", [P(a0, b0, z), P(a1, b0, z), P(a1, b1, z), P(a0, b1, z)].flat(), c, null, seam]);
    const face = (O, a0, b0, a1, b1, z0, z1, c) => O.push(["p", [P(a0, b0, z0), P(a1, b1, z0), P(a1, b1, z1), P(a0, b0, z1)].flat(), c, null, .4]);
    const seen = (i, j) => { const [x, y] = toPx(i, j); return x > L && x < R && y > T0 && y < B0; }, far = (i, j) => { const [x, y] = toPx(i, j), d = Math.max((Math.abs(x - 850) - 1900) / 1300, (Math.abs(y - 760) - 1050) / 620); return Math.min(1, Math.max(0, d)); };
    const stand = [], H = new Map(), key = (i, j) => (i + 400) * 2000 + j + 400;
    // rock in front of the town's map stays low enough not to be cut off by the ground behind it
    const at0 = (i, j) => { const k0 = key(i, j); let v = H.get(k0); if (v) return v; let [e, s] = mesa(i, j); if (e > 0) for (let k = 1; k < 16; k++) if (isLand(i - k, j - k)) { e = Math.min(e, (k - 1) * 14); break; } v = e > 0 ? [e, s] : [0, false]; H.set(k0, v); return v; };
    const rows = new Map(), row = d => { let q = rows.get(d); if (!q) rows.set(d, q = []); return q; };
    const i0 = -140, i1 = 300;
    for (let i = i0; i < i1; i++) for (let j = i0; j < i1; j++) {
      if (!seen(i + .5, j + .5) || isLand(i, j) && isLand(i - 1, j) && isLand(i + 1, j) && isLand(i, j + 1) && isLand(i, j - 1)) continue;
      const t = far(i, j), [e, sc] = isLand(i, j) ? [0, false] : at0(i, j), O = row(i + j);
      if (e > 0) {
        const c = (sc ? ["#d6946e", "#cf8a64", "#dca07c"] : e > 90 ? ["#e2976f", "#e69c75", "#dd9169"] : e > 40 ? ["#d98a63", "#dd906a", "#d4845c"] : ["#d28a66", "#cc825e", "#d8946e"])[hsh(j, i) % 3];
        for (const [a, b, n, x0, y0, x1, y1] of [[1, 0, [1, 0, 0], i + 1, j, i + 1, j + 1], [0, 1, [0, 1, 0], i, j + 1, i + 1, j + 1]]) { const lo = isLand(i + a, j + b) ? 0 : at0(i + a, j + b)[0]; if (lo >= e) continue; let z = GZ + lo; for (const [zt, col] of STRATA) { if (zt <= z) continue; const z1 = Math.min(zt, GZ + e); face(O, x0, y0, x1, y1, z, z1, fade(K.lit(sc ? ["#b5613f", "#ad5838", "#bd6a48"][hsh(i, j) % 3] : col, n), t)); z = z1; if (z >= GZ + e) break; } }
        quad(O, i, j, i + 1, j + 1, GZ + e, fade(top(c), t), .4); continue;
      }
      const wet = inWash(i, j);
      if (t < 1) { const c = fade(top(wet ? MUD[hsh(i, j) % 3] : sandC(i, j, WIDE)), t); quad(U, i, j, i + 1, j + 1, Z, c); }
      if (isLand(i, j) || t > .6) continue;
      const g = Pr.rnd("far" + i + "," + j), u = g(), v = g(), a = i + .2 + v * .6, b = j + .2 + g() * .6, n = N1(i, j, .7), clump = N1(i + 40, j - 15, 1.5) + N1(i, j + 9, 3.1) * .5;
      if (wet) { crackAt(U, i, j, Z); continue; }
      // the wind's ripples, in fields
      if (n < -.12 && (j + Math.round(N1(i, 7, 2) * 1.4)) % 3 === 0) { quad(U, i, j + .34, i + 1, j + .46, Z, fade(top("#ecd0b0"), t), 0); quad(U, i, j + .46, i + 1, j + .56, Z, fade(top("#d6ae8a"), t), 0); }
      if (g() > (clump > .1 ? 1 : .22)) continue;   // it grows in clumps, with bare sand between
      const room = [[1, 0], [0, 1], [1, 1], [-1, 0], [0, -1], [2, 2], [3, 3]].every(([p, q]) => !isLand(i + p, j + q) && at0(i + p, j + q)[0] === 0);
      if (u < .02) { if (room) { const s = new K.World(); const tall = 28 + v * v * 42; (g() < .16 ? joshua : saguaro)(s, a, b, Z, tall, g); stand.push([i, j, tall]); for (const q of s.shadowP) { const c = [...q]; c[3] = NIGHT ? .3 : .22; O.push(c); } O.push(...K.World.merge(s).ops); } }
      else if (u < .034) prickly(O, a, b, Z, g); else if (u < .042) barrelCactus(O, a, b, Z, g); else if (u < .05) agave(O, a, b, Z, .8 + v * .5, g);
      else if (u < .09) bush(O, a, b, Z, {r: .2 + v * v * .32, H: 5 + v * 7, c: ["#97a88a", "#8a9d80", "#a5b496"][Math.floor(v * 3)]}, () => .5); else if (u < .13) dryGrass(O, a, b, Z, g); else if (u < .15) stones(O, a, b, Z, .5 + v * .8, g);
    }
    for (const d of [...rows.keys()].sort((a, b) => a - b)) U.push(...rows.get(d));
    return Object.assign((i, j) => seen(i, j) ? at0(i, j)[0] : 0, {stand});
  }


  function campfire(w, a, b, z, NIGHT) {
    for (let k = 0; k < 10; k++) { const t = k / 10 * Math.PI * 2, x = a + Math.cos(t) * .8, y = b + Math.sin(t) * .8; w.box(x - .17, y - .17, z, x + .17, y + .17, z + 3 + k % 3, "#9a9088"); }
    w.box(a - .5, b - .12, z, a + .5, b + .12, z + 3, "#5a3a26"); w.box(a - .12, b - .5, z + 1, a + .12, b + .5, z + 4, "#6a4630");
    for (const [q, h0, h1, c] of (NIGHT ? [[.3, 4, 9, "!#b83418"], [.2, 9, 14, "!#cc4a26"], [.1, 14, 18, "!#d8643c"]] : [[.3, 4, 9, "!#e0451f"], [.2, 9, 14, "!#ee6a33"], [.1, 14, 18, "!#f59a62"]])) w.box(a - q, b - q, z + h0, a + q, b + q, z + h1, c);
    w.halo(a, b, z + 9, NIGHT ? 54 : 18, "#ff5a30", NIGHT ? .45 : .4); w.pool(a, b, z, NIGHT ? 150 : 40, "#ff7a48", NIGHT ? .55 : .2);
  }

  /* ---------- the mine's portal in the rock face (it looks down the street, +j): a timber frame round a dark adit ---------- */
  function minePortal(W, pi, jw, z, digging, NIGHT, rails) {
    const TW = "#8a5a32", TD = "#6a4224", ow = 1.05, oh = 34;
    W.box(pi - ow, jw, z, pi + ow, jw + .05, z + oh, "!#140e1a", {deco: {front: [[pi - ow, z, pi + ow, z + 6, "#2a2030"], ...(digging ? [[pi - .3, z + 6, pi + .3, z + 14, "!#6a4a2a"]] : [])]}});
    for (const a of [pi - ow - .36, pi + ow]) W.box(a, jw, z, a + .36, jw + .5, z + oh + 2, TW, {deco: {front: [[a, z + 10, a + .36, z + 10.8, TD], [a, z + 22, a + .36, z + 22.8, TD]]}});
    W.box(pi - ow - .7, jw, z + oh + 2, pi + ow + .7, jw + .6, z + oh + 7, TD);
    W.box(pi - 1, jw + .02, z + oh + 7.4, pi + 1, jw + .3, z + oh + 15, NIGHT ? "!#f0e2c0" : "#e2d2ac", {text: [{f: "front", a: pi, z: z + oh + 9.2, t: "MINE", s: 5.4, c: "!#3a2a20", wt: 900, font: GAME}]});
    for (const a of [pi - ow - .18, pi + ow + .18]) { W.box(a - .13, jw + .5, z + 20, a + .13, jw + .76, z + 25, NIGHT ? "!#fff0d8" : "#e8dcc0"); W.box(a - .16, jw + .48, z + 25, a + .16, jw + .78, z + 26, "#3a3550"); if (NIGHT) W.halo(a, jw + .7, z + 22, 24, "#ffc08a", .75); }
    if (NIGHT) { W.pool(pi, jw + 1.6, z, 60, "#ffb880", .5); W.halo(pi, jw + .4, z + oh + 11, 26, "#ffe6c0", .35); }
    if (digging) W.halo(pi, jw + .4, z + 12, NIGHT ? 26 : 12, "#ff9a78", .5);
    W.box(pi + ow + .7, jw + .2, z, pi + ow + 1.2, jw + .7, z + 7, "#7a5428");
  }

  /* ---------- a provider tower: lobby, a storey per project, a cornice; a blade sign per storey ---------- */
  function tower(W, prov, S, list, z, H, NIGHT) {
    const C = S.col, i = S.i, j = S.j, w = S.w, d = S.d, i1 = i + w, j1 = j + d, LH = 46, r = .16;
    // no chat with this provider lately (D84): the tower stands empty: dark glass, boarded up, lamps out, weeds
    const empty = list.length === 0;
    const warmPick = (rr, chat) => chat ? ["#ffd9a8", "#ffc48a", "#ffe6c4"][Math.floor(rr * 30) % 3] : ["#ffe6c4", "#ffc27a", "#ffd9a8", "#ffb070", "#cfe4ff"][Math.floor(rr * 50) % 5];
    const ww = .58, spans = (a0, a1) => { const out = []; for (let a = a0 + .32; a + ww <= a1 - .25; a += 1) out.push([a, a + ww]); return out; };
    const lap = c => prov === "claude" ? [K.shade(c, .9), 4.2] : [K.shade(c, .87), 3.4];
    // the plinth band all round, the lobby: tall shop windows between stone piers, the door set back under a canopy
    W.box(i - .1, j - .1, z, i1 + .1, j1 + .1, z + 4, C.base, {shadow: 1.6});
    const lg = C.lobbyGlass;
    const lobbyGlass = (w0, w1) => empty
      ? [[w0, z + 8, w1, z + 34, "#1c2236"], [w0, z + 22, w1, z + 34, "#262e48"], [(w0 + w1) / 2 - .02, z + 8, (w0 + w1) / 2 + .02, z + 34, C.frame],
         // every other window boarded: two planks across
         ...(Math.round(w0 * 4) % 2 ? [[w0 - .05, z + 14, w1 + .05, z + 16.6, "#8a6a44"], [w0 - .05, z + 24, w1 + .05, z + 26.6, "#7a5c3a"]] : [])]
      : [[w0, z + 8, w1, z + 34, "!" + lg], [w0, z + 26, w1, z + 34, "!" + K.shade(lg, .8)], [(w0 + w1) / 2 - .02, z + 8, (w0 + w1) / 2 + .02, z + 34, C.frame]];
    const spansF = []; for (let a = i + .4; a + .9 <= i1 - .3; a += 1.25) if (Math.abs(a + .45 - S.door) > 1.3) spansF.push([a, a + .9]);
    const spansR = []; for (let a = j + .4; a + .9 <= j1 - .3; a += 1.25) spansR.push([a, a + .9]);
    Bd.deepWall(W, "front", i, i1, j1, z + 4, z + LH, spansF.concat([[S.door - .85, S.door + .85]]), z + 8, z + 36, {col: C.lobby, frame: C.frame, trim: C.trim, r: .22, lap: lap(C.lobby), glass: (w0, w1) => Math.abs((w0 + w1) / 2 - S.door) < .1 ? [] : lobbyGlass(w0, w1), door: [S.door - .85, S.door + .85]});
    Bd.deepWall(W, "right", j, j1, i1, z + 4, z + LH, spansR, z + 8, z + 36, {col: C.lobby, frame: C.frame, trim: C.trim, r: .22, lap: lap(C.lobby), glass: lobbyGlass});
    Bd.door(W, "front", S.door, j1 - .14, z + 4, {w: 1.5, h: 30, canopy: false, steps: false, col: C.frame, lamps: false, glass: empty ? "#1c2236" : NIGHT ? "#ffd9ae" : "#a9c4c8"});
    if (empty) {
      // planks nailed across the door, and weeds along the plinth
      for (const [zz, col] of [[z + 12, "#8a6a44"], [z + 20, "#7a5c3a"], [z + 28, "#8a6a44"]]) W.box(S.door - 1.0, j1 + .02, zz, S.door + 1.0, j1 + .16, zz + 2.6, col);
      for (const a of [i + .6, i + 2.4, i1 - 1.4, S.door + 1.6]) Pr.reeds(W, a, j1 + .35, z + 4, 3);
    }
    W.box(i - .08, j - .08, z + LH, i1 + .08, j1 + .08, z + LH + 2.4, C.trim);
    // the veranda: boards, posts with braces, a balcony with turned rails on its roof
    { const VD = 1.7, zd = z + 3, PT = C.trim, fl = []; for (let a = i; a < i1; a += .5) fl.push([a, j1 + .1, a + .04, j1 + VD, "#8d7965"]);
      W.box(i - .1, j1 + .1, z, i1 + .1, j1 + VD, zd, "#b8a48c", {deco: {top: fl, front: [[i - .1, z, i1 + .1, z + 1, "#7e6a58"]]}}); W.box(S.door - .9, j1 + VD, z, S.door + .9, j1 + VD + .4, z + 1.5, "#a8947c");
      const n = Math.round(w / 1.95), ps = []; for (let k = 0; k <= n; k++) { let a = i + (w - .2) * k / n; if (Math.abs(a + .1 - S.door) < .8) continue; ps.push(a); }
      for (const a of ps) { W.box(a, j1 + VD - .24, zd, a + .2, j1 + VD - .04, z + LH - 2.4, PT); if (a > i + .5) W.box(a - .26, j1 + VD - .18, z + LH - 5.4, a - .01, j1 + VD - .1, z + LH - 2.42, PT); if (a < i1 - .5) W.box(a + .21, j1 + VD - .18, z + LH - 5.4, a + .46, j1 + VD - .1, z + LH - 2.42, PT); }
      W.box(i - .1, j1 + .09, z + LH - 2.4, i1 + .1, j1 + VD, z + LH + .4, K.shade(C.frame, 1), {deco: {front: [[i - .1, z + LH - .6, i1 + .1, z + LH + .4, PT]], right: [[j1 + .09, z + LH - .6, j1 + VD, z + LH + .4, PT]]}});
      const zb = z + LH + .42; for (let a = i; a < i1; a += .36) W.box(a, j1 + VD - .12, zb, a + .08, j1 + VD - .04, zb + 8, PT); for (let b = j1 + .3; b < j1 + VD - .2; b += .36) W.box(i1 - .02, b, zb, i1 + .06, b + .08, zb + 8, PT); W.box(i - .1, j1 + VD - .16, zb + 8, i1 + .1, j1 + VD, zb + 9.4, PT); W.box(i1 - .06, j1 + .12, zb + 8, i1 + .1, j1 + VD - .17, zb + 9.4, PT);
      if (!empty && NIGHT) { for (const a of [i + 1.6, i1 - 1.6]) { W.box(a - .1, j1 + .8, z + LH - 8, a + .1, j1 + 1, z + LH - 2.5, "!#ffe2c4"); W.halo(a, j1 + .9, z + LH - 6, 30, "#ffc08a", .6); } W.pool(S.door, j1 + 1.8, z, 120, "#ffc08a", .5); } }
    const sto = [], blades = [];
    list.forEach((s, k) => {
      const z0 = z + LH + 2.4 + k * H, z1 = z0 + H - 2.4, fac = s.kind === "factory", chat = s.kind === "chats";
      const body = fac ? C.fac : C.wall, frame = fac ? C.facFrame : C.frame, zw0 = z0 + Math.min(9, H * .22), zw1 = z1 - Math.min(7, H * .18);
      const glass = face => (w0, w1) => {
        const g = [], mid = (w0 + w1) / 2, rr = Pr.rnd(prov + k + face + w0)();
        if (fac) { g.push([w0, zw0, w1, zw1, "#121a30"]); if (rr > .15) g.push([w0 + .05, zw0 + 3, mid - .03, zw0 + 11, "!#7fd6ff"], [mid + .03, zw0 + 3, w1 - .05, zw0 + 11, rr > .5 ? "!#5fb8f0" : "!#b5f0ff"]); }
        else if (rr > .3) { const warm = warmPick(rr, chat); const hz = zw0 + (zw1 - zw0) * .62; g.push([w0, zw0, w1, hz, "!" + warm], [w0, hz, w1, zw1, "!" + K.shade(warm, .7)]); if (rr > .62) g.push([mid - .1, zw0, mid + .1, zw0 + 7, ["#4a74d8", "#3fae6a", "#e8608a", "#7a5ce0"][Math.floor(rr * 40) % 4]], [mid - .08, zw0 + 7, mid + .08, zw0 + 11, ["#f2b48a", "#a86a44", "#7a4a32"][Math.floor(rr * 30) % 3]]); }
        else g.push([w0, zw0, w1, zw1, "#24305a"], [w0, zw0 + (zw1 - zw0) * .5, w1, zw1, "#2e3a68"]);
        g.push([mid - .02, zw0, mid + .02, zw1, frame], [w0, zw0 + (zw1 - zw0) * .62, w1, zw0 + (zw1 - zw0) * .62 + .6, frame]);
        if (chat) g.push([w0, zw1 - 4, w1, zw1, "!#e0473a"]);
        return g;
      };
      const fs = spans(i, i1);
      Bd.deepWall(W, "front", i, i1, j1, z0, z1, fs, zw0, zw1, {col: body, frame, trim: fac ? C.wall : C.sill || C.trim, r, lap: lap(body), glass: glass("f"), lintel: K.shade(body, .78)});
      Bd.deepWall(W, "right", j, j1, i1, z0, z1, spans(j, j1), zw0, zw1, {col: body, frame, trim: fac ? C.wall : C.sill || C.trim, r, lap: lap(body), glass: glass("r"), lintel: K.shade(body, .78)});
      // the string course between storeys; a factory storey gets its cyan strip in it (D62)
      W.box(i - .06, j - .06, z1, i1 + .06, j1 + .06, z1 + 2.4, fac ? C.facFrame : C.trim, fac ? {deco: {front: [[i, z1 + .8, i1, z1 + 1.6, "!#9be7ff"]], right: [[j, z1 + .8, j1, z1 + 1.6, "!#9be7ff"]]}} : {});
      const top = z1 + 2.4;
      sto.push({faces: [[P(i, j1, z0), P(i1, j1, z0), P(i1, j1, top), P(i, j1, top)], [P(i1, j1, z0), P(i1, j, z0), P(i1, j, top), P(i1, j1, top)]],
        windows: fs.map(([w0, w1]) => [P(w0, j1 - r, zw0), P(w1, j1 - r, zw0), P(w1, j1 - r, zw1), P(w0, j1 - r, zw1)]),
        // where the app mounts an alarm light: on the front face near its left end, away from the blade sign
        mount: P(i + .55, j1 + .05, z0 + (z1 - z0) * .62)});
      blades.push(blade(s, k, i1, j1 - .5, z0 + Math.min(22, H * .55), Math.min(9.5, H * .24), NIGHT));
    });
    const zr = z + LH + 2.4 + list.length * H;
    // corner pilasters standing proud the full height, a cornice and a parapet
    const spansZ = [[z + 4, z + LH], ...list.map((s, k) => { const z0 = z + LH + 2.4 + k * H; return [z0, z0 + H - 2.4]; })];
    for (const [za, zb] of spansZ) { W.box(i1 - .3, j1 - .3, za, i1 + .06, j1 + .06, zb, C.trim); W.box(i - .06, j1 - .3, za, i + .3, j1 + .06, zb, C.trim); W.box(i1 - .3, j - .06, za, i1 + .06, j + .3, zb, C.trim); }
    W.box(i - .22, j - .22, zr, i1 + .22, j1 + .22, zr + 3, C.trim, {deco: {front: [[i - .22, zr, i1 + .22, zr + .8, K.shade(C.trim, .8)]], right: [[j - .22, zr, j1 + .22, zr + .8, K.shade(C.trim, .8)]]}});
    for (let a = i + .3; a < i1 - .2; a += .8) W.box(a, j1 + .07, zr - 4.4, a + .2, j1 + .2, zr - .02, C.trim); for (let b = j + .3; b < j1 - .2; b += .8) W.box(i1 + .07, b, zr - 4.4, i1 + .2, b + .2, zr - .02, C.trim);
    const zt = zr + 3.4;
    W.box(i, j, zr + 3, i1, j1, zt, C.roof);
    for (const [a0, b0, a1, b1] of [[i - .1, j - .1, i1 + .1, j + .2], [i - .1, j - .1, i + .2, j1 + .1], [i - .1, j1 - .2, i1 + .1, j1 + .1], [i1 - .2, j - .1, i1 + .1, j1 + .1]]) W.box(a0, b0, zr + 3, a1, b1, zr + 7, C.trim);
    // roof gear: AC units, a water tank, an antenna mast (its lamp blinks in the app), a chimney where a factory works
    for (const [a, b, hh] of [[i1 - 2.2, j + .9, 15], [i1 - 1.4, j + .9, 12]]) { W.box(a, b, zt, a + .62, b + .62, zt + hh, "#a0584a", {deco: {front: [[a, zt + hh - 3, a + .62, zt + hh - 1.4, "#7c4238"]], right: [[b, zt + hh - 3, b + .62, zt + hh - 1.4, "#7c4238"]]}}); W.box(a + .16, b + .16, zt + hh, a + .46, b + .46, zt + hh + 3, "#8a6a5a"); } if (w > 7) Bd.tank(W, i1 - 1.8, j + 3.2, zt);
    W.box(i + .8, j + .8, zt, i + 1.6, j + 1.6, zt + 2, "#5d6178"); W.box(i + 1.15, j + 1.15, zt + 2, i + 1.25, j + 1.25, zt + 32, "#c9cfdc");
    for (const zc of [zt + 12, zt + 22]) W.box(i + .95, j + 1.15, zc, i + 1.45, j + 1.25, zc + .8, "#c9cfdc");
    const factory = list.some(s => s.kind === "factory");
    if (factory) W.box(i + 2.3, j + 1.2, zt, i + 3.1, j + 2, zt + 22, "#6f7486", {deco: {front: [[i + 2.3, zt + 15, i + 3.1, zt + 18, "#e0473a"]], right: [[j + 1.2, zt + 15, j + 2, zt + 18, "#e0473a"]], top: [[i + 2.4, j + 1.3, i + 3, j + 1.9, "#1a1620"]]}});
    // the lit billboard with the provider's name, its mark in a framed tile at the left (D55, D74)
    roofBoard(W, S, prov, i + .6, i1 - .6, j1, zt, empty);
    return {storeys: sto, blades, antenna: P(i + 1.2, j + 1.2, zt + 32.5), chimney: factory ? P(i + 2.7, j + 1.6, zt + 22) : null};
  }

  function roofBoard(W, S, prov, i0, i1, j, z, dark) {
    for (const a of [i0 + .4, i1 - .5]) W.box(a, j - .5, z, a + .12, j - .38, z + 14, "#2a2433");
    const col = S.board, mk = [], rows = MARKS[prov] || [], px = .09, u0 = i0 + .3, v0 = z + 19.6;
    // the mark: a cream tile with the 7×7 pixels
    mk.push([i0 + .2, z + 8, i0 + .2 + 7 * px + .2, v0 + .4, "#2a1a2e"], [i0 + .26, z + 8.6, i0 + .14 + 7 * px + .2, v0 - .2, dark ? "#8a8498" : "!#fff8ec"]);
    rows.forEach((row, ri) => [...row].forEach((ch, c) => { if (ch === "x") mk.push([u0 + c * px, v0 - 1.4 - (ri + 1) * 1.45, u0 + (c + 1) * px, v0 - 1.4 - ri * 1.45, S.mark]); }));
    const tx = (i0 + .2 + 7 * px + .2 + i1) / 2;
    // the show front behind it, stepped up in the middle
    { const m = (i0 + i1) / 2, T2 = S.col.trim; W.box(i0 - .3, j - .36, z + 3.7, i1 + .3, j - .14, z + 6, T2); for (const [q, z0, z1, c] of [[.3, 23.2, 27, col], [.2, 27, 30.4, col], [.24, 30.4, 32, T2]]) W.box(m - (i1 - i0) * q, j - .36, z + z0, m + (i1 - i0) * q, j - .24, z + z1, c); W.box(m - .16, j - .34, z + 32, m + .16, j - .2, z + 36.6, T2); }
    W.box(i0, j - .38, z + 6, i1, j - .24, z + 22, col, {deco: {front: [[i0, z + 6, i1, z + 7.2, K.shade(col, .7)], [i0, z + 20.8, i1, z + 22, K.shade(col, .7)], ...mk]},
      text: [{f: "front", a: tx, z: z + 9.6, t: S.name, s: Math.min(9, 66 / S.name.length), c: dark ? "#8a8498" : "!#fff8ec", wt: 900, font: GAME, stroke: "#2a1a2e", sw: 1.4}]});
    // an empty tower's board is switched off: no bulbs, no glow
    if (dark) return;
    for (let a = i0 + .3; a < i1; a += .7) W.box(a, j - .24, z + 22, a + .12, j - .1, z + 23, "!#ffeedd");
    W.halo((i0 + i1) / 2, j, z + 14, 60, "#ffc79a", window.__NIGHT ? .35 : .2);
  }

  /* ---------- the Server room (A5): a low pavilion; racks right behind the glass front, a lamp on a bracket ---------- */
  function serverRoom(W, o) {
    const {zs, si0, sj0, si1, sj1, rackGeo, racks} = o, SH = 42, SW = "#5a5478", SD = "#3a3550";
    W.box(si0, sj0, zs, si1, sj1, zs + 1.2, SD);
    W.box(si0, sj0, zs + 1.2, si1, sj0 + 2.4, zs + SH, SW, {shadow: 1.2});
    W.box(si1 - .4, sj0 + 2.4, zs + 1.2, si1, sj1, zs + SH, SW, {deco: {right: [[sj0 + 2.4, zs + 1.2, sj1, zs + 4, SD], ...[0, 1, 2, 3, 4, 5].map(k => [sj0 + 3.4 + k * .4, zs + 26, sj0 + 3.7 + k * .4, zs + 34, "#4a4468"]), [sj0 + .8, zs + 1.2, sj0 + 2, zs + 30, "#2a2640"], [sj0 + .86, zs + 1.2, sj0 + 1.94, zs + 29.4, "#4a4468"], [sj0 + 1.7, zs + 14, sj0 + 1.8, zs + 17, "#c9a46a"]]}});
    // the service door on the side, with its own lamp
    W.box(si1, sj0 + .6, zs, si1 + .5, sj0 + 2.2, zs + 1.2, "#c9c0b0"); W.box(si1, sj0 + .6, zs + 31, si1 + .6, sj0 + 2.2, zs + 32.4, SD); W.box(si1 + .02, sj0 + 1.3, zs + 33, si1 + .24, sj0 + 1.5, zs + 35, "!#ffe2a8"); W.halo(si1 + .3, sj0 + 1.4, zs + 34, 9, "#ffd9a0", .7);
    W.box(si0 + .02, sj0 + 2.4, zs + 1.2, si0 + .3, sj1, zs + SH, SW);
    // the racks: dark, a name low on each, the lights painted by the app; an empty slot is a dark bay
    rackGeo.forEach((g, k) => {
      const r = racks[k];
      const vents = []; for (let q = 0; q < 5; q++) vents.push([g.i0 + .06, g.z0 + 8.8 + q * 3.4, g.i1 - .2, g.z0 + 10.6 + q * 3.4, "#20203a"]);
      if (!r) { W.box(g.i0, g.j0, g.z0, g.i1, g.j1, g.z1, "#1c1a2c"); return; }
      const nm = String(r.name || "").slice(0, 10);
      W.box(g.i0, g.j0, g.z0, g.i1, g.j1, g.z1, "#2c2a40", {deco: {front: vents.concat([[g.i0 + .06, g.z0 + 25, g.i1 - .06, g.z0 + 26.6, "#1a1828"]])},
        text: nm ? [{f: "front", a: (g.i0 + g.i1) / 2, z: g.z0 + 3.6, t: nm, s: Math.min(1.6, 8.4 / (nm.length * .62)), c: "!#c9c4dc", wt: 600, font: MONO}] : []});
    });
    W.group(R => {
      R.box(si0 - .1, sj0 - .1, zs + SH - 2, si1 + .1, sj1 + .1, zs + SH + 1.4, "#4a4468", {deco: {top: [[si0 + .3, sj0 + .3, si1 - .3, sj1 - .3, "#55507a"]], front: [[si0 - .1, zs + SH - 2, si1 + .1, zs + SH - 1.2, "#2e2a44"]]}});
      const zr = zs + SH + 1.4;
      for (const [a0, b0, a1, b1] of [[si0 - .1, sj0 - .1, si1 + .1, sj0 + .15], [si0 - .1, sj0 - .1, si0 + .15, sj1 + .1], [si0 - .1, sj1 - .15, si1 + .1, sj1 + .1], [si1 - .15, sj0 - .1, si1 + .1, sj1 + .1]]) R.box(a0, b0, zr, a1, b1, zr + 3, "#5a5478");
      for (let b = sj0 + .4; b < sj1 - .5; b += .72) R.box(si0 + .3, b, zr, si1 - 1.9, b + .66, zr + 1.4 + (b < (sj0 + sj1) / 2 ? (b - sj0) : (sj1 - b)) * 1.5, Math.round((b - sj0) * 2.8) % 2 ? "#5e5880" : "#524c74");
      for (const [a, b] of [[si0 + 1.2, sj0 + 1.2], [si0 + 3.2, sj0 + 1.2]]) { R.box(a - .1, b - .1, zr, a + .1, b + .1, zr + 30, "#7a6654"); for (const zz of [19, 26]) { R.box(a - .07, b - .7, zr + zz, a + .07, b + .7, zr + zz + 1.8, "#8c765f"); for (const q of [-.62, -.28, .2, .54]) R.box(a - .05, b + q, zr + zz + 1.8, a + .05, b + q + .1, zr + zz + 4.4, "#c9a8ff"); } }
      R.box(si1 - 1.6, sj0 + .6, zr, si1 - .6, sj0 + 1.6, zr + 10, "#8a8496", {deco: {front: [[si1 - 1.5, zr + 4, si1 - .7, zr + 8, "#5a5470"]], right: [[sj0 + .7, zr + 4, sj0 + 1.5, zr + 8, "#5a5470"]]}}); R.box(si1 - 1.7, sj0 + .5, zr + 10, si1 - .5, sj0 + 1.7, zr + 11, "#6a6478");
      R.box(si0 + 4.8, sj0 + .3, zr, si0 + 5.2, sj0 + 1.9, zr + 1.6, "#3a3550"); R.box(si0 + 5.2, sj0 + 1.5, zr, si1 - 1.7, sj0 + 1.9, zr + 1.6, "#3a3550");
    });
    // a small SERVER ROOM plaque on the side wall: quiet, the name only
    { const tw = K.measure("SERVER ROOM", 3.6, GAME, 900) / 16 + .8; W.box(si1, sj0 + 4.4 - tw / 2, zs + 15, si1 + .14, sj0 + 4.4 + tw / 2, zs + 22, window.__NIGHT ? "!#d3b0ff" : "#c9a0ff", {deco: {right: [[sj0 + 4.4 - tw / 2, zs + 15, sj0 + 4.4 + tw / 2, zs + 15.8, "#8a6ac0"]]}, text: [{f: "right", a: sj0 + 4.4, z: zs + 16.8, t: "SERVER ROOM", s: 3.6, c: "!#2a1a2e", wt: 900, font: GAME}]}); }
    if (window.__NIGHT) { W.halo(si1 + .2, sj0 + 4.4, zs + 18, 40, "#b78aff", .55); W.pool(si1 + .8, sj0 + 4.4, zs, 44, "#b78aff", .35); }
    // the lamp by the door on its bracket: its glass is dark here, the app lights it
    W.box(si0 + .45, sj1, zs + 38.2, si0 + .85, sj1 + .06, zs + 41.6, SD); W.box(si0 + .6, sj1 + .06, zs + 40, si0 + .7, sj1 + .46, zs + 40.8, SD); W.box(si0 + .48, sj1 + .26, zs + 39.2, si0 + .82, sj1 + .6, zs + 40, SD);
    W.box(si0 + .51, sj1 + .29, zs + 36.2, si0 + .79, sj1 + .57, zs + 39.2, {front: "#6a5a3a", right: "#5a4a30", top: SD}); W.box(si0 + .48, sj1 + .26, zs + 35.6, si0 + .82, sj1 + .6, zs + 36.2, SD);
    Pr.bird(W, si1 - .5, sj1 + .06, zs + SH + 1.4, {kind: "gull"});
  }

  /* ---------- the kit of the frontier town ---------- */
  const PLANKS = ["#b8a48c", "#ab967e", "#c2af98"], POST = "#8c765f", DARK = "#4a382e", WARM = "#ffd2a6";
  // a wheel in the plane of a front (ax "i") or a right face (ax "j"): c its middle along that face, at the plane
  function wheel(w, ax, at, c, z, r, col, spokes = 4) {
    const ops = [], n = 16, N = ax === "i" ? [0, 1, 0] : [1, 0, 0], pt = (t, q) => ax === "i" ? P(c + Math.cos(t) * q / 16, at, z + r + Math.sin(t) * q) : P(at, c + Math.cos(t) * q / 16, z + r + Math.sin(t) * q);
    const disc = q => { const o = []; for (let k = 0; k < n; k++) o.push(...pt(k / n * Math.PI * 2, q)); return o; };
    ops.push(["p", disc(r), K.lit(K.shade(col, .62), N), null, .3], ["p", disc(r * .76), K.lit(spokes ? "#3a2c28" : K.shade(col, .82), N), null, 0]);
    for (let k = 0; k < spokes; k++) { const t = k / spokes * Math.PI + .3, a = pt(t, r * .8), b = pt(t + Math.PI, r * .8); ops.push(["l", ...a, ...b, K.lit(col, N), Math.max(.8, r * .17), null, null]); }
    ops.push(["p", disc(r * .26), K.lit(col, N), null, 0]);
    if (ax === "i") w.raw(ops, c - r / 16, at - .02, z, c + r / 16, at + .02, z + 2 * r); else w.raw(ops, at - .02, c - r / 16, z, at + .02, c + r / 16, z + 2 * r);
  }
  // boxes in an animal's or a wagon's own directions: u forwards, v to its side
  const along = (w, a, b, z, dir, s = 1) => (u0, v0, h0, u1, v1, h1, c, o) => { u0 *= s; v0 *= s; u1 *= s; v1 *= s; h0 *= s; h1 *= s;
    if (dir === "i+") w.box(a + u0, b + v0, z + h0, a + u1, b + v1, z + h1, c, o); else if (dir === "i-") w.box(a - u1, b + v0, z + h0, a - u0, b + v1, z + h1, c, o); else if (dir === "j+") w.box(a + v0, b + u0, z + h0, a + v1, b + u1, z + h1, c, o); else w.box(a + v0, b - u1, z + h0, a + v1, b - u0, z + h1, c, o); };
  function horse(w, a, b, z, dir, col, o = {}) {
    const B = along(w, a, b, z, dir, o.s || 1.22), mane = o.mane || K.shade(col, .45), leg = K.shade(col, .82), dn = o.graze ? -13 : 0;
    for (const u of [-.6, .4]) for (const v of [-.22, .08]) { B(u, v, 2, u + .15, v + .14, 11, leg); B(u - .01, v - .01, 0, u + .16, v + .15, 2, o.sock || "#3a2c28"); }
    B(-.7, -.25, 11, .6, .25, 20, col); B(-.86, -.07, 7, -.7, .07, 19, mane);
    if (dn) { B(.6, -.12, 9, .82, .12, 17, col); B(.78, -.13, 3, 1, .13, 11, col); B(.8, -.12, 0, 1, .12, 3, K.shade(col, .7)); B(.6, -.05, 17, .8, .05, 19, mane); }
    else { B(.42, -.13, 20, .7, .13, 29, col); B(.36, -.05, 20, .42, .05, 30, mane); B(.5, -.14, 27, .94, .14, 33, col); B(.94, -.12, 27, 1.06, .12, 31, K.shade(col, .7)); for (const v of [-.12, .05]) B(.5, v, 33, .57, v + .07, 35.4, mane); B(.42, -.05, 33, .5, .05, 34.4, mane); }
    if (o.saddle) { B(-.24, -.28, 12, .16, .28, 20.6, o.saddle); B(-.2, -.2, 20.6, .12, .2, 23, "#5a3a28"); }
    const q = dir[0] === "i"; w.shadow(a - (q ? .8 : .25), b - (q ? .25 : .8), a + (q ? .8 : .25), b + (q ? .25 : .8), 16, z, .8);
  }
  function ox(w, a, b, z, dir, col, loose) {
    const B = along(w, a, b, z, dir, 1.15); for (const u of [-.6, .42]) for (const v of [-.26, .1]) B(u, v, 0, u + .18, v + .16, 9, K.shade(col, .8));
    B(-.72, -.32, 9, .66, .32, 21, col); B(-.8, -.05, 8, -.72, .05, 20, K.shade(col, .7)); B(.66, -.2, 12, 1.02, .2, 22, K.shade(col, .92)); B(1.02, -.16, 12, 1.1, .16, 17, "#d8c0ae");
    for (const v of [-.34, .2]) B(.76, v, 19.6, .86, v + .14, 21.4, "#efe6d8"); for (const v of [-.38, .32]) B(.76, v, 21.4, .84, v + .06, 25, "#efe6d8"); if (!loose) B(.5, -.34, 18, .62, .34, 23, "#7a5a40");
    w.shadow(a - .8, b - .3, a + .9, b + .3, 14, z, .8);
  }
  // a house with a false front: a plain shed behind, a tall painted board before it. face "j" looks down-left, "i" down-right;
  // u along the front, v from the back to the front plane
  function shop(w, o) {
    const {face, u0, u1, v0, v1, z, h, fh, col, trim, NIGHT} = o, j = face === "j", F = j ? "front" : "right", S = j ? "right" : "front", side = o.side || "#a08b75", mid = (u0 + u1) / 2;
    const B = (a, v, z0, b, y, z1, c, q) => j ? w.box(a, v, z0, b, y, z1, c, q) : w.box(v, a, z0, y, b, z1, c, q), D = (f, d, t) => ({deco: {[f]: d}, text: t});
    const lap = (a, b, z0, z1, c, s = 3.4) => { const q = []; for (let y = z0 + s; y < z1 - .5; y += s) q.push([a, y, b, y + .5, c]); return q; };
    B(u0 - .12, v0 - .12, z, u1 + .12, v1 + .06, z + 2.4, "#8a7a6a", {shadow: 1.3});
    const gl = NIGHT ? "!#ffd2a0" : "#8fb4c4", vm = (v0 + v1) / 2;
    B(u0, v0, z + 2.4, u1, v1 - .25, z + h, side, D(S, [...lap(v0, v1 - .25, z + 2.4, z + h, K.shade(side, .84)), ...(o.blind ? [] : [[vm - .55, z + 13, vm + .55, z + 28, K.shade(trim, .8)], [vm - .43, z + 14.2, vm + .43, z + 26.8, gl], [vm - .04, z + 14.2, vm + .04, z + 26.8, K.shade(trim, .8)]])]));
    for (let k = 0; k < 4; k++) B(u0 - .16 + k * (u1 - u0) * .115, v0 - .16, z + h + k * 2.7, u1 + .16 - k * (u1 - u0) * .115, v1 - .26, z + h + (k + 1) * 2.7, k % 2 ? K.shade(o.roof || "#8d7868", .9) : o.roof || "#8d7868");
    // the front: boards, windows with frames, the door
    const d = [...lap(u0 - .12, u1 + .12, z + 2.4, z + fh, K.shade(col, .88))];
    for (const [a, za, ww, hh] of o.wins || []) d.push([a - ww / 2 - .12, za - 1.4, a + ww / 2 + .12, za + hh + 1.8, trim], [a - ww / 2, za, a + ww / 2, za + hh, gl], [a - .04, za, a + .04, za + hh, trim], [a - ww / 2, za + hh * .56, a + ww / 2, za + hh * .56 + .9, trim]);
    if (o.door != null) { const a = o.door, q = o.dw || .62, dh = o.dh || 30; d.push([a - q - .12, z + 2.4, a + q + .12, z + dh + 1.8, trim], [a - q, z + 2.4, a + q, z + dh, o.swing || NIGHT ? (NIGHT ? "!#e8a878" : "#4a342c") : o.doorc || "#6a4a3a"]); if (!o.swing && !o.barn) d.push([a - q + .14, z + 15, a + q - .14, z + dh - 3, gl], [a + q - .16, z + 11, a + q - .08, z + 13, "#e8dcc8"]);
      if (o.barn) d.push([a - q, z + 2.4, a + q, z + dh, NIGHT ? "!#8a5038" : "#4a2e28"], [a - q, z + dh - 8, a + q, z + dh, NIGHT ? "!#6a3a2c" : "#33201e"]);
      if (o.barn) for (const s of [0, 1]) { const x0 = s ? a + q + .12 : a - 2 * q - .12, x1 = x0 + q; d.push([x0, z + 2.4, x1, z + dh, o.doorc], [x0, z + 2.4, x0 + .1, z + dh, trim], [x1 - .1, z + 2.4, x1, z + dh, trim], [x0, z + 14, x1, z + 15.6, trim], [x0, z + dh - 1.6, x1, z + dh, trim], [x0, z + 2.4, x1, z + 4, trim]); } }
    B(u0 - .14, v1 - .25, z + 2.4, u1 + .14, v1, z + fh, col, D(F, d));
    // the barn stands open: a half door across, and who lives there looks out over it
    if (o.barn) { const a = o.door, q = o.dw, C = "#c08a68", M = "#5a3a30", hb = (u0, v0, h0, u1, v1, h1, c, x) => B(a + v0, v1f + u0, z + h0, a + v1, v1f + u1, z + h1, c, x), v1f = v1;
      B(a - q, v1 + .01, z + 2.4, a + q, v1 + .12, z + 13, o.trim, D(F, [[a - q + .1, z + 4, a + q - .1, z + 11.6, o.doorc]])); B(a - q - 1.15, v1 + .13, z, a - q - .3, v1 + .75, z + 8, "#d3b78c");
      hb(.01, -.2, 13.2, .4, .2, 25, C); hb(.05, -.24, 22, .8, .24, 30, C); hb(.8, -.2, 22, 1, .2, 27.6, "#f0dcc8"); hb(.02, -.06, 30, .5, .06, 32, M); for (const v of [-.22, .1]) hb(.08, v, 30, .2, v + .12, 33.6, C); }
    if (o.swing) for (const s of [-1, 1]) B(s < 0 ? o.door - .56 : o.door + .04, v1 + .01, z + 9, s < 0 ? o.door - .04 : o.door + .56, v1 + .1, z + 22, o.swing, D(F, [0, 1, 2].map(k => [s < 0 ? o.door - .5 : o.door + .1, z + 11 + k * 3.4, s < 0 ? o.door - .1 : o.door + .5, z + 12.4 + k * 3.4, K.shade(o.swing, .7)])));
    // its top: a cornice on brackets, and a step or a round in the middle
    B(u0 - .3, v1 - .3, z + fh, u1 + .3, v1 + .2, z + fh + 2.6, trim); for (let a = u0 + .1; a < u1; a += (u1 - u0 - .3) / 4) B(a, v1 + .01, z + fh - 3.4, a + .14, v1 + .17, z + fh - .02, trim);
    if (o.top === "step") { const q = (u1 - u0) * .27; B(mid - q, v1 - .25, z + fh + 2.6, mid + q, v1, z + fh + 9, col); B(mid - q - .14, v1 - .3, z + fh + 9, mid + q + .14, v1 + .14, z + fh + 11, trim); }
    if (o.top === "round") for (const [q, k] of [[.36, 0], [.28, 1], [.16, 2]]) B(mid - (u1 - u0) * q, v1 - .25, z + fh + 2.6 + k * 3, mid + (u1 - u0) * q, v1, z + fh + 5.6 + k * 3, k === 2 ? trim : col);
    // the name on its board
    if (o.name) { const s = o.s || 7, bw = Math.min(u1 - u0 - .2, K.measure(o.name, s, GAME, 900) / 16 + .7), zb = z + o.nz; B(mid - bw / 2, v1 + .01, zb, mid + bw / 2, v1 + .16, zb + s * 1.5, j || NIGHT ? o.board : K.tint(o.board, .16), {deco: {[F]: [[mid - bw / 2, zb, mid + bw / 2, zb + .9, trim], [mid - bw / 2, zb + s * 1.5 - .9, mid + bw / 2, zb + s * 1.5, trim]]}, text: [{f: F, a: mid, z: zb + s * .4, t: o.name, s, c: "!" + (NIGHT ? K.shade(o.ink, .86) : o.ink), wt: 900, font: GAME}]}); if (NIGHT) w.halo(...(j ? [mid, v1 + .3] : [v1 + .3, mid]), zb + s * .7, bw * 9, WARM, .22); }
    // the roof over the boardwalk, on turned posts
    if (o.awn) { const p = o.ad || 1.36, za = z + o.awn; B(u0 - .1, v1 + .01, za + 1.6, u1 + .1, v1 + p * .5, za + 3.2, o.awc || K.shade(side, .94)); B(u0 - .1, v1 + .01, za, u1 + .1, v1 + p, za + 1.6, o.awc || side, D(F, [[u0 - .1, za, u1 + .1, za + .6, trim]])); const n = Math.max(2, Math.round((u1 - u0) / 2.3) + 1); for (let k = 0; k < n; k++) { const a = u0 + .02 + (u1 - u0 - .18) * k / (n - 1); B(a, v1 + p - .18, z + (o.pz || 0), a + .14, v1 + p - .04, za - .01, trim); }
      if (o.rail) { for (let k = 0; k <= 12; k++) { const a = u0 - .02 + (u1 - u0 - .02) * k / 12; B(a, v1 + p - .1, za + 1.62, a + .06, v1 + p - .02, za + 10, trim); } B(u0 - .08, v1 + p - .13, za + 10, u1 + .08, v1 + p, za + 11.4, trim); } }
    if (NIGHT) { for (const [a, za, ww, hh] of o.wins || []) w.halo(...(j ? [a, v1] : [v1, a]), za + hh / 2, 11 + ww * 5, WARM, .4); if (o.door != null) w.pool(...(j ? [o.door, v1 + 1.6] : [v1 + 1.6, o.door]), z, 60, WARM, .5); }
  }
  // a rail to tie a horse to, a trough beside it
  function hitch(w, a, b, z, ax, L) { const B = (u0, v0, h0, u1, v1, h1, c) => ax === "i" ? w.box(a + u0, b + v0, z + h0, a + u1, b + v1, z + h1, c) : w.box(a + v0, b + u0, z + h0, a + v1, b + u1, z + h1, c); for (const u of [-L / 2, L / 2 - .14]) B(u, -.07, 0, u + .14, .07, 16, POST); B(-L / 2 - .12, -.09, 13, L / 2 + .12, .09, 15.4, "#a48c72"); }
  function trough(w, a, b, z, ax) { const L = .95, q = .32, i = ax === "i"; const [x, y] = i ? [L, q] : [q, L]; w.box(a - x, b - y, z, a + x, b + y, z + 8, "#96806a", {deco: {top: [[a - x + .1, b - y + .1, a + x - .1, b + y - .1, "#6fb0c4"]], front: [[a - x, z + 3.4, a + x, z + 4.2, "#6e5a48"]], right: [[b - y, z + 3.4, b + y, z + 4.2, "#6e5a48"]]}}); }
  // an oil lamp on a post
  function oilLamp(w, a, b, z, NIGHT) { w.box(a - .1, b - .1, z, a + .1, b + .1, z + 31, POST); w.box(a - .18, b - .18, z, a + .18, b + .18, z + 3, "#6e5a48"); w.box(a - .16, b - .16, z + 31, a + .16, b + .16, z + 32.6, "#3e3438"); w.box(a - .14, b - .14, z + 32.6, a + .14, b + .14, z + 39, NIGHT ? "!#ffe2c4" : "#fbeee0"); w.box(a - .2, b - .2, z + 39, a + .2, b + .2, z + 40.6, "#3e3438"); w.box(a - .08, b - .08, z + 40.6, a + .08, b + .08, z + 42.4, "#3e3438"); if (NIGHT) { w.halo(a, b, z + 36, 30, "#ffc08a", .8); w.pool(a, b, z, 112, "#ffb880", .55); } }

  /* ---------- the water tower at the head of the street, and the notice board at its foot: what waits for you ---------- */
  function waterTower(W, ci, cj, z, n, NIGHT) {
    const on = n > 0, YEL = "#FFD83D", t = Math.SQRT2 - 1, D = Math.SQRT1_2, ops = [];
    const V = r => [[r, -t * r], [r, t * r], [t * r, r], [-t * r, r], [-r, t * r], [-r, -t * r], [-t * r, -r], [t * r, -r]].map(([a, b]) => [ci + a, cj + b]), NR = [[1, 0, 0], [D, D, 0], [0, 1, 0]];
    const fill = (C, k) => C[0] === "!" ? C.slice(1) : K.lit(C, NR[k]);
    const ring = (r0, z0, r1, z1, C) => { const A = V(r0), Q = V(r1); for (let k = 0; k < 3; k++) ops.push(["p", [...P(...A[k], z0), ...P(...A[k + 1], z0), ...P(...Q[k + 1], z1), ...P(...Q[k], z1)], fill(typeof C === "function" ? C(k) : C, k), null, .4]); };
    const disc = (r, zz, C) => ops.push(["p", V(r).flatMap(([a, b]) => P(a, b, zz)), K.lit(C, [0, 0, 1]), null, .4]);
    const L = (a, b, z0, c, d, z1, col, wd) => ops.push(["l", ...P(a, b, z0), ...P(c, d, z1), K.lit(col, [0, 1, 0]), wd, null, null]);
    // four legs that lean in, braced crosswise; the ladder
    const H = 66, R = 1.62, r1 = 1.12, leg = (sa, sb, zz) => { const f = (zz - z) / H, q = R + (r1 - R) * f; return [ci + sa * q, cj + sb * q]; };
    const post = (sa, sb) => { BX(ops, ci + sa * R - .24, cj + sb * R - .24, z, ci + sa * R + .24, cj + sb * R + .24, z + 3, "#9a8a7a"); for (let k = 0; k < 9; k++) { const [a, b] = leg(sa, sb, z + 3 + (H - 3) * (k + .5) / 9); BX(ops, a - .14, b - .14, z + 3 + (H - 3) * k / 9, a + .14, b + .14, z + 3 + (H - 3) * (k + 1) / 9, k % 2 ? "#a08c76" : "#978370"); } };
    const brace = (p, q) => { for (const [a, b] of [[6, 34], [36, 64]]) { L(...leg(...p, z + a), z + a, ...leg(...q, z + b), z + b, "#8a7562", 1.8); L(...leg(...q, z + a), z + a, ...leg(...p, z + b), z + b, "#8a7562", 1.8); } L(...leg(...p, z + 35), z + 35, ...leg(...q, z + 35), z + 35, "#7e6a58", 2.6); };
    post(-1, -1); brace([-1, -1], [1, -1]); brace([-1, -1], [-1, 1]); post(1, -1); post(-1, 1); BX(ops, ci - .16, cj - .16, z, ci + .16, cj + .16, z + H, "#6f8a94"); brace([1, -1], [1, 1]); brace([-1, 1], [1, 1]); post(1, 1);
    const zp = z + H; BX(ops, ci - 1.62, cj - 1.62, zp, ci + 1.62, cj + 1.62, zp + 3.4, "#8d7965"); BX(ops, ci - 1.8, cj - 1.8, zp + 3.4, ci + 1.8, cj + 1.8, zp + 5, "#b09c86");
    // the tank: staves and hoops
    const z0 = zp + 5, z1 = z0 + 44, RT = 1.6, on2 = (k, u0, u1, za, zb, C) => { const A = V(RT + .01), q = (u, zz) => P(A[k][0] + (A[k + 1][0] - A[k][0]) * u, A[k][1] + (A[k + 1][1] - A[k][1]) * u, zz); ops.push(["p", [...q(u0, za), ...q(u1, za), ...q(u1, zb), ...q(u0, zb)], fill(C, k), null, 0]); };
    ring(RT, z0, RT, z1, "#c4b199"); for (let k = 0; k < 3; k++) for (let u = 0; u < 5; u++) { if (u % 2) on2(k, u / 5, (u + 1) / 5, z0, z1, "#b7a38b"); } for (const zz of [5, 20, 35]) for (let k = 0; k < 3; k++) on2(k, 0, 1, z0 + zz, z0 + zz + 2, "#6a5a54");
    // its roof of shingles, and the lamp on it: yellow only while something waits
    ring(1.82, z1, 1.82, z1 + 2, "#6d5146"); ring(1.82, z1 + 2, .5, z1 + 19, k => "#96614c"); ring(1.42, z1 + 7.4, 1.36, z1 + 8.4, "#7c4e3e"); ring(.96, z1 + 13.2, .9, z1 + 14.2, "#7c4e3e"); disc(.5, z1 + 19, "#7c4e3e");
    const zl = z1 + 19, LC = on ? "!" + YEL : NIGHT ? "!#eef0fb" : "!#f4f6f6"; ring(.5, zl, .5, zl + 2, "#4a3e42"); ring(.42, zl + 2, .42, zl + 14, LC); for (let k = 0; k < 4; k++) { const [a, b] = V(.43)[k]; ops.push(["l", ...P(a, b, zl + 2), ...P(a, b, zl + 14), "#4a3a44", 1.1, null, null]); } ring(.6, zl + 14, .6, zl + 15.4, "#4a3e42"); ring(.56, zl + 15.4, .12, zl + 21, "#5c4c50"); { const [x, y] = P(ci, cj, zl + 21); ops.push(["l", x, y, x, y - 7, "#4a3a44", 1.2, null, null]); }
    W.raw(ops, ci - 1.86, cj - 1.86, z, ci + 1.86, cj + 1.86, zl + 27); W.shadow(ci - 1.6, cj - 1.6, ci + 1.6, cj + 1.6, 46, z, 1.4);
    const zm = zl + 8; if (on) { W.halo(ci, cj, zm, 44, YEL, NIGHT ? .85 : .6); W.halo(ci, cj, zm, 100, YEL, NIGHT ? .35 : .18); } else if (NIGHT) W.halo(ci, cj, zm, 22, "#dfe6ff", .5);
    return {top: zl + 28, lamp: P(ci, cj, zm)};
  }
  // the board: posters on planks. The big one counts; one more for each of the first quests; the last says how many more there are
  function wantedBoard(W, i, j0, j1, z, n, quests, NIGHT) {
    const on = n > 0, INK = "!#33211c", zb = z + 9, zt = z + 62, PAPER = NIGHT ? "!#d9c6ac" : "!#f3e7d3", P2 = NIGHT ? "!#c4b096" : "!#e2d0b4", pin = [], big = String(n), T = [], D = [];
    for (const b of [j0 + .3, j1 - .56]) W.box(i - .1, b, z, i + .14, b + .26, zt + 6, "#7e6a58");
    for (let zz = zb + 5; zz < zt; zz += 7.3) D.push([j0, zz, j1, zz + .6, "#6b5748"]);
    // left (nearer the viewer's left hand: larger j) the count
    const sheet = (b0, b1, z0, z1, c) => { D.push([b0 - .05, z0 - .9, b1 - .05, z1 - .9, "#4f3e34"], [b0, z0, b1, z1, c]); pin.push([b0 + .14, z1 - 1.8], [b1 - .14, z1 - 1.8]); };
    const txt = (t, b, zz, s, c) => T.push({f: "right", a: b, z: zz, t, s, c, wt: 900, font: GAME});
    const c1 = j1 - .3, c0 = c1 - 2.7, cm = (c0 + c1) / 2; sheet(c0, c1, zb + 3, zt - 3, on ? "!#FFD83D" : PAPER);
    txt("WANTED", cm, zt - 11.4, 7.4, INK); txt(big, cm, zb + 15, big.length > 1 ? 21 : 28, INK); txt(n === 1 ? "QUEST" : "QUESTS", cm, zb + 6, 6, INK); D.push([c0 + .25, zt - 13.4, c1 - .25, zt - 12.6, INK]);
    const rows = n === 0 ? ["ALL QUIET", "NOTHING WAITS"] : !quests.length ? ["SEE THE", "QUEST LOG"] : [...quests.map(q => String(q).toUpperCase()), ...(n > quests.length ? [`+${n - quests.length} MORE`] : [])];
    const b0 = j0 + .3, b1 = c0 - .24, gap = 2.4, rh = (zt - zb - 6 - gap * (rows.length - 1)) / rows.length, fit = (t, s, wd) => Math.min(s, s * wd * 16 / Math.max(1, K.measure(t, s, GAME, 900)));
    rows.forEach((t, k) => { const z1 = zt - 3 - k * (rh + gap), z0 = z1 - rh, more = on && quests.length && k === quests.length, off = [.0, .12, .05][k % 3]; const x0 = more ? b0 + 1 : b0 + off, x1 = b1 - (more ? .3 : .12 - off); sheet(x0, x1, z0, z1, more ? P2 : PAPER);
      const ws = t.split(/[\s]+/), one = fit(t, 8, x1 - x0 - .4); let L = [t]; if (one < 6.4 && ws.length > 1) { let best = null; for (let q = 1; q < ws.length; q++) { const A = ws.slice(0, q).join(" "), C = ws.slice(q).join(" "), s = Math.min(fit(A, 8, x1 - x0 - .4), fit(C, 8, x1 - x0 - .4), rh * .36); if (!best || s > best[0]) best = [s, A, C]; } if (best[0] > one) L = best.slice(1); }
      const s = Math.min(...L.map(q => fit(q, 8, x1 - x0 - .4)), rh * (L.length > 1 ? .38 : .62)), m = (z0 + z1) / 2; L.forEach((q, e) => txt(q, (x0 + x1) / 2, L.length > 1 ? m + (e ? -s * .98 : s * .22) : m - s * .36, s, INK)); });
    W.box(i, j0, zb, i + .16, j1, zt, "#8c7561", {deco: {right: [...D, ...pin.map(([b, zz]) => [b - .05, zz, b + .05, zz + 1, "#6a5a5a"])]}, text: T});
    // a little roof over it
    W.box(i - .3, j0 - .25, zt + 6, i + .5, j1 + .25, zt + 7.8, "#7c4e3e"); W.box(i - .14, j0 - .2, zt + 7.8, i + .34, j1 + .2, zt + 9.6, "#96614c"); for (const b of [j0 + .3, j1 - .56]) W.box(i - .06, b + .04, zt, i + .1, b + .22, zt + 5.98, "#7e6a58");
    if (NIGHT) { for (const b of [j0 + 1.7, j1 - 1.6]) { W.box(i + .2, b - .1, zt + 2.6, i + .44, b + .1, zt + 5.9, "!#ffe8d0"); W.halo(i + .4, b, zt - 6, 44, on && b > j0 + 3 ? "#ffd070" : "#ffd2a6", .5); } W.pool(i + 1.8, (j0 + j1) / 2, z, 96, on ? "#ffd070" : "#ffd2a6", .5); }
  }

  /* ---------- the telegraph, the wind pump ---------- */
  function telePole(w, a, b, z) { w.box(a - .1, b - .1, z, a + .1, b + .1, z + 74, "#8b7763"); for (const zz of [62, 69]) { w.box(a - .07, b - .75, z + zz, a + .07, b + .75, z + zz + 1.8, "#7a6654"); for (const q of [-.68, -.34, .26, .6]) w.box(a - .04, b + q, z + zz + 1.8, a + .04, b + q + .09, z + zz + 4, "#cfe0e0"); } w.shadow(a - .1, b - .1, a + .1, b + .1, 40, z, 1); }
  function wire(w, a0, b0, z0, a1, b1, z1, sag, NIGHT) { const ops = [], n = 12, pt = t => P(a0 + (a1 - a0) * t, b0 + (b1 - b0) * t, z0 + (z1 - z0) * t - sag * 4 * t * (1 - t)); for (let k = 0; k < n; k++) ops.push(["l", ...pt(k / n), ...pt((k + 1) / n), NIGHT ? "#5a5478" : "#54464a", .7, null, .85]); w.raw(ops, Math.min(a0, a1), Math.min(b0, b1) - .01, Math.min(z0, z1) - sag, Math.max(a0, a1), Math.max(b0, b1) + .01, Math.max(z0, z1)); }
  function windPump(w, a, b, z, still) {
    const ops = [], H = 92, R = 1, q = zz => R - .78 * zz / H, c = K.lit("#a8957f", [0, 1, 0]), c2 = K.lit("#8d7a67", [1, 0, 0]), L = (sa, sb, z0, ta, tb, z1, col, wd) => ops.push(["l", ...P(a + sa * q(z0), b + sb * q(z0), z + z0), ...P(a + ta * q(z1), b + tb * q(z1), z + z1), col, wd, null, null]);
    for (const [p, r] of [[[-1, -1], [1, -1]], [[-1, -1], [-1, 1]], [[1, -1], [1, 1]], [[-1, 1], [1, 1]]]) { for (const zz of [0, 26, 50, 72]) { const e = Math.min(H, zz + 24); L(...p, zz, ...r, e, c2, 1); L(...r, zz, ...p, e, c2, 1); L(...p, e, ...r, e, c2, 1.5); } }
    for (const [x, y] of [[-1, -1], [1, -1], [-1, 1], [1, 1]]) L(x, y, 0, x, y, H, x + y > 0 ? c : c2, 2.4);
    BX(ops, a - .3, b - .3, z + H, a + .3, b + .3, z + H + 2, "#8d7965"); BX(ops, a - .06, b - .8, z + H + 6, a + .06, b + .3, z + H + 8, "#6a5c5c"); BX(ops, a - .05, b - 1.7, z + H + 2, a + .05, b - .8, z + H + 13, "#b8604a");
    // the wheel looks down the street: blades with gaps between them
    const zc = z + H + 7, r = 20, at = b + .36, pt = (t, d) => P(a + Math.cos(t) * d / 16, at, zc + Math.sin(t) * d); if (!still) { for (let k = 0; k < 14; k++) { const t = k / 14 * Math.PI * 2; ops.push(["p", [...pt(t - .05, 5), ...pt(t + .1, 5), ...pt(t + .17, r), ...pt(t - .15, r)], K.lit(k % 2 ? "#e6ddd0" : "#cfc5b8", [0, 1, 0]), null, 0]); } for (let k = 0; k < 14; k++) { const t = k / 14 * Math.PI * 2; ops.push(["l", ...pt(t, 13), ...pt(t + Math.PI / 7, 13), K.lit("#7e6f68", [0, 1, 0]), .9, null, null]); } BX(ops, a - .12, at - .05, zc - 2, a + .12, at + .1, zc + 2, "#7a4a3e"); }
    w.raw(ops, a - 1.05, b - 1.05, z, a + 1.05, b + 1.05, zc + r); w.shadow(a - .9, b - .9, a + .9, b + .9, 40, z, 1);
    return {at: P(a, at, zc), r, light: K.lit("#e6ddd0", [0, 1, 0]), dark: K.lit("#cfc5b8", [0, 1, 0]), rim: K.lit("#7e6f68", [0, 1, 0]), hub: K.lit("#7a4a3e", [0, 1, 0])};
  }

  /* ---------- the railway: engine, tender, wagon, coach; all heading down-left (+j) ---------- */
  function engine(w, a, b, z, NIGHT) {   // b: the buffers at its front
    const R = "#a83f34", BK = "#3c3a44", BR = "#c9926a", X = a + .62;
    w.box(a - .55, b - 5, z + 5, a + .55, b - .5, z + 8.4, "#2f2c34"); for (let k = 0; k < 4; k++) w.box(a - .62 + k * .06, b - .5 + k * .13, z + 1.6, a + .62 - k * .06, b - .36 + k * .13, z + 8 - k * 1.5, R);
    w.box(a - .46, b - 3.5, z + 8.4, a + .46, b - .55, z + 22, BK, {deco: {right: [-3, -2.2, -1.4].map(q => [b + q, z + 8.4, b + q + .1, z + 22, BR]), front: [[a - .3, z + 11, a + .3, z + 19.6, "#565460"]]}}); w.box(a - .36, b - 3.5, z + 22, a + .36, b - .6, z + 24, "#4a4852");
    for (const [q, h, c] of [[.15, 9, BK], [.24, 6, BK], [.32, 4, R]].map((v, k) => [v[0], v[1], v[2], k])) { const zz = z + 24 + [0, 9, 15][[.15, .24, .32].indexOf(q)]; w.box(a - q, b - 1.2 - q, zz, a + q, b - 1.2 + q, zz + h, c); }
    w.box(a - .2, b - 2.2, z + 24, a + .2, b - 1.8, z + 29, BR); w.box(a - .22, b - 3, z + 24, a + .22, b - 2.56, z + 31, BR); w.box(a - .16, b - .52, z + 22.2, a + .16, b - .3, z + 27.4, "#4a4852", {deco: {front: [[a - .11, z + 23, a + .11, z + 26.6, NIGHT ? "!#fff2e2" : "#f4efe6"]]}});
    // the cab
    w.box(a - .62, b - 5, z + 8.4, a + .62, b - 3.5, z + 19, R, {deco: {right: [[b - 4.8, z + 10.4, b - 3.7, z + 17.4, "#8e342b"]]}}); for (const [p, q] of [[-.62, -5], [.5, -5], [-.62, -3.62], [.5, -3.62]]) w.box(a + p, b + q, z + 19, a + p + .12, b + q + .12, z + 33, "#7a2e27"); w.box(a - .44, b - 4.9, z + 19, a + .44, b - 4.8, z + 33, NIGHT ? "!#d88a5a" : "#5a3a34"); w.box(a - .78, b - 5.2, z + 33, a + .78, b - 3.3, z + 35.4, "#3c3a44"); w.box(a - .5, b - 5.1, z + 35.4, a + .5, b - 3.4, z + 37, "#4a4852");
    for (const [q, r] of [[-3.9, 6.4], [-2.8, 6.4]]) wheel(w, "j", X, b + q, z + .6, r, R, 5); for (const q of [-1.6, -.9]) wheel(w, "j", X - .02, b + q, z + .6, 3.6, "#c4574a", 4); w.box(X + .03, b - 4, z + 6.2, X + .1, b - 1.7, z + 7.6, "#b9b2b4");
    w.shadow(a - .6, b - 5, a + .6, b, 24, z, .7);
    if (NIGHT) { w.halo(a, b - .2, z + 24.6, 24, "#ffe6cc", .9); w.halo(a + .5, b - 4.2, z + 24, 26, "#ff9a5a", .6); w.pool(a, b + 2, z, 90, "#ffd9b8", .5); }
  }
  function tender(w, a, b, z) { w.box(a - .58, b - 2.2, z + 5, a + .58, b, z + 20, "#a83f34", {deco: {right: [[b - 2, z + 8, b - .2, z + 17, "#8e342b"], [b - 1.9, z + 8.8, b - .3, z + 16.2, "#a83f34"]], front: [[a - .58, z + 18.6, a + .58, z + 20, "#c9926a"]]}}); for (const [x, y, q, h] of [[-.2, -1.5, .3, 4], [.15, -.9, .3, 5], [-.1, -.5, .28, 3.4], [.2, -1.7, .24, 3], [.05, -1.2, .3, 6.4]]) w.box(a + x - q, b + y - q, z + 20, a + x + q, b + y + q, z + 20 + h, "#3a3238"); for (const q of [-1.7, -.6]) wheel(w, "j", a + .6, b + q, z + .6, 4, "#c4574a", 4); w.shadow(a - .6, b - 2.2, a + .6, b, 18, z, .7); }
  function oreWagon(w, a, b, z) { const r = Pr.rnd("wagon"); w.box(a - .55, b - 3.6, z + 4.6, a + .55, b, z + 7, "#4a3e42"); w.box(a - .62, b - 3.5, z + 7, a + .62, b - .1, z + 15, "#97816b", {deco: {right: [[b - 3.5, z + 10.6, b - .1, z + 11.4, "#6f5c4c"], ...[-3.3, -2.3, -1.4, -.4].map(q => [b + q, z + 7, b + q + .14, z + 15, "#6f5c4c"])], front: [[a - .62, z + 10.6, a + .62, z + 11.4, "#6f5c4c"]], top: [[a - .5, b - 3.36, a + .5, b - .24, "#5a4840"]]}});
    for (let k = 0; k < 30; k++) { const x = a - .38 + r() * .76, y = b - 3.2 + r() * 2.8, q = .13 + r() * .09, h = 1.6 + 3.4 * (1 - Math.abs(y - b + 1.8) / 1.9) * r(); w.box(x - q, y - q, z + 15, x + q, y + q, z + 16 + h, k % 5 === 1 ? "!#3fc8c0" : k % 5 === 3 ? "!#c46a44" : k % 9 === 0 ? "!#9a7cff" : ["#8a7468", "#74604f", "#9a8476"][k % 3]); }
    for (const q of [-2.9, -.8]) wheel(w, "j", a + .57, b + q, z + .4, 3.8, "#8a7a74", 4); w.shadow(a - .6, b - 3.5, a + .6, b, 14, z, .7); }
  function coach(w, a, b, z, NIGHT) { const C = "#3f6f86", T2 = "#efe3cc", g = NIGHT ? "!#ffd8ac" : "#cfe0e2", L = 6, wn = []; for (let k = 0; k < 6; k++) wn.push([b - L + .55 + k * .86, z + 17, b - L + 1.1 + k * .86, z + 26, T2], [b - L + .61 + k * .86, z + 17.8, b - L + 1.04 + k * .86, z + 25.2, g]);
    w.box(a - .55, b - L - .3, z + 5, a + .55, b + .1, z + 7.6, "#3a3238"); w.box(a - .66, b - L, z + 7.6, a + .66, b - .4, z + 31, C, {deco: {right: [[b - L, z + 14, b - .4, z + 15, T2], [b - L, z + 28.4, b - .4, z + 29.4, T2], ...wn], front: [[a - .28, z + 8, a + .28, z + 27, "#2f5668"], [a - .2, z + 17, a + .2, z + 25, g]]}}); w.box(a - .76, b - L - .2, z + 31, a + .76, b, z + 33, "#d9cdb8"); w.box(a - .48, b - L, z + 33, a + .48, b - .2, z + 35.6, "#c4b8a4"); for (const q of [-.66, .58]) w.box(a + q, b - .12, z + 7.6, a + q + .08, b - .04, z + 31, "#3a3238"); w.box(a - .66, b - .1, z + 16, a + .66, b - .04, z + 17, "#3a3238");
    for (const q of [-5.2, -4.2, -1.6, -.7]) wheel(w, "j", a + .67, b + q, z + .5, 3.6, "#8a7a74", 4); if (NIGHT) { w.halo(a + .7, b - 3, z + 21, 46, WARM, .45); w.pool(a + 1.8, b - 3, z, 70, WARM, .35); } w.shadow(a - .6, b - L, a + .6, b, 26, z, .7); }
  /* the tunnel's mouth in the rock: a dark way in, steps of stone round it; the near post and the beam stand before the train */
  function tunnelBack(w, a, j, z, NIGHT) {
    const D = "!" + (NIGHT ? "#0e0a12" : "#241519"), D2 = "!" + (NIGHT ? "#191120" : "#3a2226");
    w.box(a - 1.5, j + .01, z, a + 1.5, j + .03, z + 60, D, {deco: {front: [[a - 1.5, z, a - 1.05, z + 60, D2]]}});
    for (let k = 0; k < 6; k++) w.box(a - 1.95 - (k % 2) * .12, j + .01, z + k * 11, a - 1.45, j + .5, z + k * 11 + 11, ["#a8877a", "#b8968a", "#9c7a70"][k % 3]);
  }
  function tunnelFront(w, a, j, z) {
    for (let k = 0; k < 6; k++) w.box(a + 1.45, j + .01, z + k * 11, a + 1.95 + (k % 2) * .12, j + .5, z + k * 11 + 11, ["#b8968a", "#a8877a", "#9c7a70"][k % 3]);
    w.box(a - 2.2, j + .01, z + 60, a + 2.2, j + .62, z + 69, "#b8968a"); w.box(a - .42, j + .01, z + 58, a + .42, j + .76, z + 72, "#c9a89a");
  }
  function steam(w, a, b, z, k, s, NIGHT) { const r = Pr.rnd("steam" + k); for (let q = 0; q < 9; q++) { const t = q / 8, d = (.2 + t * .6) * s, x = a - t * t * 1.5 * s + (r() - .5) * .3 * s, y = b - t * t * 1.9 * s + (r() - .5) * .3 * s, zz = z + t * 36 * s; w.box(x - d, y - d, zz, x + d, y + d, zz + (6 + t * 7) * s, NIGHT ? K.shade("#e6d4cc", .92 - t * .22) : "#fdf8f2", {opacity: .78 - t * .6, noStroke: true}); } if (NIGHT) { w.halo(a, b, z + 6, 34 * s, "#ffb27a", .55); w.halo(a - .4, b - .6, z + 22 * s, 40 * s, "#ffcaa0", .28); } }
  function stopBlock(w, a, b, z) { for (const q of [-.6, .42]) { w.box(a, b + q, z, a + .2, b + q + .18, z + 12, POST); w.box(a + .2, b + q, z, a + .75, b + q + .18, z + 5, POST); } w.box(a - .16, b - .8, z + 5.6, a, b + .8, z + 10.6, "#a83f34", {deco: {right: [[b - .8, z + 5.6, b - .4, z + 10.6, "#efe3cc"], [b + .4, z + 5.6, b + .8, z + 10.6, "#efe3cc"]]}}); }
  function spring(w, c, j, z, NIGHT) {   // a cave mouth in the rock's foot, in steps, dry
    const D = "!" + (NIGHT ? "#120c16" : "#2c1a1e"), D2 = "!" + (NIGHT ? "#1c1220" : "#452626");
    for (const [q, h0, h1] of [[1.75, 0, 17], [1.45, 17, 24], [1, 24, 29]]) w.box(c - q, j + .01, z + h0, c + q, j + .05, z + h1, D, {deco: {front: [[c - q, z + h0, c - q + .3, z + h1, D2]]}});
    for (const [u, v, q, h] of [[-2.15, .1, .4, 15], [-2.35, .6, .3, 8], [1.85, .1, .45, 12], [2.1, .7, .32, 7]]) w.box(c + u - q * .5, j + v, z, c + u + q, j + v + q * 1.3, z + h, "#c4694a", {deco: {top: [[c + u - q * .3, j + v + .06, c + u + q * .8, j + v + q, "#d98a63"]]}});
  }
  function bufferStop(w, a, b, z) { for (const q of [-.5, .36]) { w.box(a + q, b - .16, z, a + q + .14, b + .1, z + 13, POST); w.box(a + q, b + .1, z, a + q + .14, b + .9, z + 5, POST); } w.box(a - .75, b - .3, z + 8, a + .75, b - .16, z + 13, "#a83f34", {deco: {front: [[a - .3, z + 8, a + .3, z + 13, "#efe3cc"]]}}); }

  /* ---------- wagons ---------- */
  function stagecoach(w, a, b, z, NIGHT) {   // heads down-right (+i); a: its middle, horses included
    const C = "#8e3b4a", T2 = "#efe3cc", x = a - 1.5, g = NIGHT ? "!#ffd8ac" : "#4a3a44";
    w.box(x - 1.3, b - .34, z + 7, x + 1.5, b + .34, z + 9, "#6a4a3a"); w.box(x - 1, b - .5, z + 9, x + .8, b + .5, z + 27, C, {deco: {front: [[x - .92, z + 17, x - .5, z + 25, g], [x - .3, z + 10.4, x + .22, z + 25.6, "#762f3d"], [x - .22, z + 17, x + .14, z + 25, g], [x + .36, z + 17, x + .74, z + 25, g], [x - 1, z + 14, x + .8, z + 15, T2]], right: [[b - .3, z + 17, b + .3, z + 25, g]]}});
    w.box(x - 1.1, b - .58, z + 27, x + .9, b + .58, z + 29, "#6d2c39"); for (const [u, v, q, h, c] of [[-.6, -.1, .34, 6, "#a07a58"], [.1, .1, .28, 5, "#5e7a80"], [.5, -.2, .2, 7, "#b8977a"]]) w.box(x + u - q, b + v - q * .8, z + 29, x + u + q, b + v + q * .8, z + 29 + h, c); w.box(x + .8, b - .46, z + 12, x + 1.25, b + .46, z + 19, "#6a4a3a"); w.box(x - 1.45, b - .42, z + 9, x - 1, b + .42, z + 17, "#7a5a44");
    wheel(w, "i", b + .56, x - .7, z, 7.4, "#dcc7a8", 6); wheel(w, "i", b + .56, x + .95, z, 5.6, "#dcc7a8", 6); w.box(x + 1.4, b - .05, z + 8, a + 2.2, b + .05, z + 9.4, "#7a5a44");
    w.shadow(x - 1.2, b - .5, x + 1.3, b + .5, 24, z, .8); if (NIGHT) { w.box(x + .9, b + .47, z + 20, x + 1.08, b + .62, z + 24, "!#ffe2c4"); w.halo(x + 1, b + .6, z + 22, 22, "#ffc08a", .8); }
    horse(w, a + 1.75, b - .36, z, "i+", "#7a4e38", {s: 1.05}); horse(w, a + 1.75, b + .36, z, "i+", "#5e4038", {s: 1.05, sock: "#e6d8c8"});
  }
  function oxCart(w, a, b, z) {
    const x = a - 1.2, r = Pr.rnd("cart"); w.box(x - 1, b - .5, z + 8, x + .8, b + .5, z + 10, "#8a6e56"); for (const q of [-.5, .42]) w.box(x - 1, b + q, z + 10, x + .8, b + q + .08, z + 16, "#a88c70", {deco: {front: [[x - 1, z + 12.6, x + .8, z + 13.4, "#7a604a"]]}}); w.box(x - 1.06, b - .5, z + 10, x - .98, b + .5, z + 16, "#a88c70"); w.box(x + .74, b - .5, z + 10, x + .82, b + .5, z + 16, "#a88c70");
    for (const [u, v, h] of [[-.6, -.16, 10], [-.1, .1, 12], [.4, -.1, 9.4], [-.5, .2, 8]]) w.box(x + u - .3, b + v - .22, z + 10, x + u + .3, b + v + .22, z + 10 + h, ["#e4d3ba", "#d8c4a8", "#cdb79a"][Math.floor(r() * 3)], {deco: {front: [[x + u - .06, z + 10 + h - 3, x + u + .06, z + 10 + h, "#a08468"]]}});
    wheel(w, "i", b + .56, x - .1, z, 9, "#b49a7c", 6); w.box(x + .8, b - .05, z + 9, a + 1.4, b + .05, z + 10.4, "#7a604a"); ox(w, a + 1.15, b, z, "i+", "#9a6a4e"); w.shadow(x - 1, b - .5, x + .8, b + .5, 16, z, .8);
  }
  // the chuck wagon that sells tacos: hoops with canvas, a counter let down on the street side, an awning on two poles
  function chuckWagon(w, a, b, z, NIGHT) {
    const L = 2.05, O = "#d9643f", CR = "#f6ead6"; w.box(a - L, b - .8, z + 9, a + L, b + .8, z + 19, O, {deco: {front: [[a - L, z + 9, a + L, z + 10.4, K.shade(O, .7)], [a - L, z + 17.4, a + L, z + 19, CR]], right: [[b - .8, z + 9, b + .8, z + 10.4, K.shade(O, .7)], [b - .8, z + 17.4, b + .8, z + 19, CR]]}});
    // the canvas, rounded in steps, laced over its hoops; the hatch with what is cooking
    const hoop = q => { const o = []; for (let k = 0; k <= 4; k++) o.push([a - L + .02 + k * (2 * L - .16) / 4, q[0], a - L + .14 + k * (2 * L - .16) / 4, q[1], "#dccbb0"]); return o; };
    w.box(a - L - .1, b - .84, z + 19, a + L + .1, b + .84, z + 45, NIGHT ? {front: "!#cfae8c", right: "#d8bfa4", top: "#e6d2bc"} : CR, {deco: {front: [...hoop([z + 19, z + 45]), [a - 1.35, z + 20, a + 1.35, z + 31, "#5a3a30"], [a - 1.27, z + 20.6, a + 1.27, z + 30.4, "!#ffcfa0"], [a - 1, z + 21, a - .5, z + 25.6, "!#7a4634"], [a - .3, z + 21, a + .1, z + 27, "!#c8553a"], [a + .3, z + 21, a + .5, z + 26, "!#5a3a30"], [a + .7, z + 21, a + 1.1, z + 24.6, "!#8a9a58"]], right: [[b - .5, z + 21, b + .5, z + 38, "#c9b497"], [b - .4, z + 22, b + .4, z + 37, "#7a5a4a"]]}, text: [{f: "front", a, z: z + 36.4, t: "TACO BYTE", s: 7.4, c: "!#b03a24", wt: 900, font: GAME}]});
    w.box(a - L - .1, b - .66, z + 45, a + L + .1, b + .66, z + 49, CR); w.box(a - L - .1, b - .4, z + 49, a + L + .1, b + .4, z + 51.4, "#fdf4e4");
    w.box(a - 1.4, b + .85, z + 18.4, a + 1.4, b + 1.3, z + 19.8, "#c9ad8c"); for (const [q, h, c] of [[-1, 3, "#c8553a"], [-.6, 2, "#efe3cc"], [.8, 3.6, "#5e7a80"]]) w.box(a + q, b + .95, z + 19.8, a + q + .2, b + 1.15, z + 19.8 + h, c);
    w.box(a - 1.5, b + .85, z + 31.6, a + 1.5, b + 1.75, z + 33, CR, {deco: {top: Array.from({length: 7}, (_, k) => [a - 1.5 + k * .44, b + .85, a - 1.28 + k * .44, b + 1.75, "#d9573c"]), front: Array.from({length: 7}, (_, k) => [a - 1.5 + k * .44, z + 31.6, a - 1.28 + k * .44, z + 33, "#d9573c"])}}); for (const q of [-1.45, 1.37]) w.box(a + q, b + 1.64, z, a + q + .08, b + 1.72, z + 31.6, POST);
    wheel(w, "i", b + .86, a - 1.5, z, 7.6, "#dcc7a8", 6); wheel(w, "i", b + .86, a + 1.5, z, 6.4, "#dcc7a8", 6); w.box(a + L, b - .06, z + 8, a + L + 1.1, b + .06, z + 9.6, "#8a6e56"); w.box(a + L + .2, b - .5, z, a + L + .7, b + .1, z + 9, "#a08468");
    w.shadow(a - L, b - .8, a + L, b + .8, 34, z, .7); w.pool(a, b + 2, z, NIGHT ? 92 : 40, "#ffbf8a", NIGHT ? .6 : .2); if (NIGHT) w.halo(a, b + .9, z + 25, 34, "#ffbf8a", .6);
  }

  /* ---------- the smaller places ---------- */
  function smithy(w, S, z, NIGHT) {   // open on both its sides to the street: the forge, the anvil, the tools on the wall
    const {i0, j0, i1, j1} = S, H = 50, W1 = "#b0644a", W2 = K.shade(W1, .84), RF = ["#6f8a8e", "#64807f"], GL = NIGHT ? "!#c8401e" : "!#ff7a40", HOT = NIGHT ? "!#e8603a" : "!#ffb08a", IR = "#5a5866";
    const laps = (p, q, d) => { const o = []; for (let y = z + 6; y < z + H - 1; y += 4) o.push([p, y, q, y + .6, d]); return o; };
    w.box(i0 - .1, j0 - .1, z, i1 + .1, j1 + .1, z + 2, "#8d7a6a", {shadow: 1.2, deco: {top: [[i0 + .3, j0 + .3, i1 - .1, j1 - .1, "#a38972"]]}});
    // the two walls at the back, warm where the fire shines on them
    const wl = NIGHT ? "#d98a5e" : "#c98a66";
    w.box(i0, j0, z + 2, i1, j0 + .2, z + H, {front: wl, right: W1, top: W1}, {deco: {front: laps(i0, i1, K.shade(wl, .84))}}); w.box(i0, j0 + .2, z + 2, i0 + .2, j1, z + H, {front: W1, right: wl, top: W1}, {deco: {right: laps(j0 + .2, j1, K.shade(wl, .84))}});
    for (const [a, b] of [[i1 - .24, j1 - .24], [i0 + .22, j1 - .24], [i1 - .24, j0 + .22]]) w.box(a, b, z + 2, a + .24, b + .24, z + H, "#7c5a48");
    // tools on the wall: tongs, hammers, horseshoes
    for (const [q, h, wd] of [[2.7, 13, .08], [3.1, 11, .08], [3.5, 14, .08], [3.9, 10, .08]]) { w.box(i0 + q, j0 + .21, z + 26, i0 + q + wd, j0 + .27, z + 26 + h, "#e0c4a0"); w.box(i0 + q - .1, j0 + .21, z + 24, i0 + q + wd + .1, j0 + .29, z + 28, IR); } w.box(i0 + 2.5, j0 + .21, z + 40, i0 + 4.3, j0 + .3, z + 41.4, "#7c5a48");
    // the forge: brick, its mouth open to the street, coals on top, a hood and a chimney through the roof
    const f0 = i0 + .5, f1 = i0 + 2.3, g0 = j0 + .9, g1 = j0 + 2.5;
    w.box(f0, g0, z + 2, f1, g1, z + 17, "#a4523f", {deco: {front: [[f0 + .3, z + 4, f1 - .3, z + 13, "#3a2020"], [f0 + .4, z + 4, f1 - .4, z + 11, GL], [f0 + .65, z + 4, f1 - .65, z + 8.4, HOT]], right: [[g0 + .3, z + 4, g1 - .3, z + 13, "#3a2020"], [g0 + .4, z + 4, g1 - .4, z + 11, GL], [g0 + .6, z + 4, g1 - .6, z + 8, HOT]], top: [[f0 + .2, g0 + .2, f1 - .2, g1 - .2, GL], [f0 + .5, g0 + .5, f1 - .6, g1 - .5, HOT]]}});
    w.box(f0 + .1, g0 + .1, z + 33, f1 - .1, g1 - .3, z + 39, IR); w.box(f0 + .4, g0 + .2, z + 39, f1 - .4, g1 - .6, z + H, IR);
    // the anvil on its block, a bucket, a bar of hot iron on it
    const x = i1 - 1.5, y = j1 - 1.35; w.box(x - .3, y - .3, z + 2, x + .3, y + .3, z + 9, "#8a6a50"); w.box(x - .2, y - .16, z + 9, x + .2, y + .16, z + 12, IR); w.box(x - .55, y - .22, z + 12, x + .45, y + .22, z + 15.6, "#6e6c7c"); w.box(x - .1, y - .06, z + 15.6, x + .75, y + .06, z + 16.6, GL);
    w.box(i0 + 2.9, j1 - .9, z + 2, i0 + 3.4, j1 - .4, z + 8, "#7c5a48", {deco: {top: [[i0 + 2.98, j1 - .82, i0 + 3.32, j1 - .48, "#6fb0c4"]]}});
    // the roof: grey-green sheets, high enough to see in under it; the chimney
    w.box(i0 - .2, j0 - .2, z + H, i1 + .3, j1 + .25, z + H + 2, "#7c5a48"); for (let k = 0; k < 4; k++) w.box(i0 - .2, j0 - .2 + k * .5, z + H + 2 + k * 2.6, i1 + .3, j1 + .25 - k * .5, z + H + 4.6 + k * 2.6, RF[k % 2]);
    { const c0 = j0 + 1.35, zt = z + H + 12.42; w.box(f0 + .4, c0, zt, f0 + 1.2, c0 + .8, zt + 17, "#a4523f", {deco: {front: [[f0 + .4, zt + 13, f0 + 1.2, zt + 17, "#7c4032"]], right: [[c0, zt + 13, c0 + .8, zt + 17, "#7c4032"]]}}); }
    w.box(i1 + .18, j0 + .5, z + H - 9.4, i1 + .3, j1 - .5, z + H - .2, "#4a2c26", {text: [{f: "right", a: (j0 + j1) / 2, z: z + H - 7.2, t: "SMITHY", s: 6.8, c: "!#f6e8d2", wt: 900, font: GAME}]});
    w.halo((f0 + f1) / 2 + .3, g1, z + 13, NIGHT ? 54 : 26, "#ff5a3a", NIGHT ? .5 : .4); if (NIGHT) { w.pool(i0 + 2.6, j1 + .8, z, 104, "#ff8a4a", .6); w.pool(i1 + .8, j0 + 2.2, z, 84, "#ff8a4a", .4); }
  }
  function chapel(w, S, z, NIGHT) {   // the school on weekdays: white boards, a bell in its turret
    const {i0, j0, i1, j1} = S, H = 36, WH = "#ffffff", LN = "#e2dad0", RF = "#7a4a44", m = (i0 + i1) / 2, gl = NIGHT ? "!#ffd8ac" : "#7fa3b8", lap = (a, b, z0, z1) => { const o = []; for (let y = z0 + 3.4; y < z1; y += 3.4) o.push([a, y, b, y + .5, LN]); return o; };
    w.box(i0 - .15, j0 - .15, z, i1 + .15, j1 + .15, z + 3, "#a8927e", {shadow: 1.5}); const ws = []; for (let k = 0; k < 3; k++) { const b = j0 + 1 + k * 1.6; ws.push([b - .38, z + 11, b + .38, z + 27, "#cfc4b2"], [b - .28, z + 12, b + .28, z + 26, gl], [b - .28, z + 18.4, b + .28, z + 19.2, "#cfc4b2"]); }
    w.box(i0, j0, z + 3, i1, j1, z + H, WH, {deco: {front: [...lap(i0, i1, z + 3, z + H), [m - .72, z + 3, m + .72, z + 27, "#cfc4b2"], [m - .58, z + 3, m - .03, z + 25.4, "#8e4a40"], [m + .03, z + 3, m + .58, z + 25.4, "#8e4a40"], ...[-1.45, 1.05].flatMap(q => [[m + q - .06, z + 12, m + q + .46, z + 25, "#cfc4b2"], [m + q, z + 13, m + q + .4, z + 24, gl]])], right: [...lap(j0, j1, z + 3, z + H), ...ws]}}); w.box(m - 1, j1, z, m + 1, j1 + .7, z + 2.2, "#b8a48c");
    // the gable: white on the front, the roof falling to the right in courses
    for (let k = 0; k < 7; k++) { const e = k * .29; w.box(i0 + e, j0, z + H + k * 3.4, i1 - e, j1, z + H + (k + 1) * 3.4, WH, {deco: {front: [[i0 + e, z + H + k * 3.4, i1 - e, z + H + k * 3.4 + .5, LN]]}}); w.box(i1 - e - .05, j0 - .2, z + H + k * 3.4 - 1.2, i1 - e + .24, j1 + .2, z + H + (k + 1) * 3.4 - 1, k % 2 ? RF : K.shade(RF, .9)); w.box(i0 + e - .29, j0 - .2, z + H + k * 3.4 - (k ? 0 : 1.2), i0 + e, j1 + .2, z + H + (k + 1) * 3.4, RF); }
    w.box(m - 1.62, j0 - .2, z + H + 23, m + 1.62, j1 + .2, z + H + 25.4, RF); w.box(m - .9, j0 - .2, z + H + 25.4, m + .9, j1 + .2, z + H + 27.6, "#6c403b");
    // the turret with the bell, its spire
    const zt = z + H + 27.6, jb = j1 - 1.2; w.box(m - .62, jb - .62, zt, m + .62, jb + .62, zt + 9, WH, {deco: {front: lap(m - .62, m + .62, zt, zt + 9), right: lap(jb - .62, jb + .62, zt, zt + 9)}}); for (const [a, b] of [[-.62, -.62], [.46, -.62], [-.62, .46], [.46, .46]]) w.box(m + a, jb + b, zt + 9, m + a + .16, jb + b + .16, zt + 22, WH); w.box(m - .2, jb - .2, zt + 12, m + .2, jb + .2, zt + 18, "#a87a5e"); w.box(m - .28, jb - .28, zt + 10.6, m + .28, jb + .28, zt + 12, "#a87a5e"); w.box(m - .74, jb - .74, zt + 22, m + .74, jb + .74, zt + 24, WH); for (let k = 0; k < 6; k++) { const q = .66 - k * .11; w.box(m - q, jb - q, zt + 24 + k * 4.6, m + q, jb + q, zt + 24 + (k + 1) * 4.6, k % 2 ? "#6c403b" : RF); } w.box(m - .05, jb - .05, zt + 51.6, m + .05, jb + .05, zt + 58, "#4a3e42");
    if (NIGHT) { for (let k = 0; k < 3; k++) w.halo(i1, j0 + 1 + k * 1.6, z + 19, 20, WARM, .5); w.pool(m, j1 + 1.4, z, 60, WARM, .4); }
  }
  function outhouse(w, a, b, z) { w.box(a - .5, b - .5, z, a + .5, b + .5, z + 34, "#a18c77", {shadow: 1, deco: {front: [[a - .36, z + 1, a + .36, z + 28, "#8a7562"], [a - .3, z + 1, a + .3, z + 27, "#96816c"], [a - .1, z + 21, a + .12, z + 24, "#3a2c28"], [a - .04, z + 24, a + .12, z + 25, "#3a2c28"]], right: [-.25, 0, .25].map(q => [b + q, z, b + q + .05, z + 34, "#857059"])}}); w.box(a - .66, b - .62, z + 34, a + .66, b + .66, z + 36, "#7d6a5a"); w.box(a - .66, b - .62, z + 36, a + .3, b + .66, z + 38, "#8d7868"); }
  function tankStand(w, a, b, z, s = 1) { for (const [p, q] of [[-.7, -.7], [.54, -.7], [-.7, .54], [.54, .54]]) w.box(a + p * s, b + q * s, z, a + (p + .16) * s, b + (q + .16) * s, z + 20, POST); w.box(a - .8 * s, b - .8 * s, z + 20, a + .8 * s, b + .8 * s, z + 22, "#97816b"); const st = (c0) => Array.from({length: 4}, (_, k) => [c0 - .7 * s + k * .36 * s + .3 * s, z + 22, c0 - .7 * s + k * .36 * s + .36 * s, z + 42, "#96806a"]); w.box(a - .7 * s, b - .7 * s, z + 22, a + .7 * s, b + .7 * s, z + 42, "#b39e87", {deco: {front: [...st(a), [a - .7 * s, z + 27, a + .7 * s, z + 28.4, "#6a5a54"], [a - .7 * s, z + 36, a + .7 * s, z + 37.4, "#6a5a54"]], right: [...st(b), [b - .7 * s, z + 27, b + .7 * s, z + 28.4, "#6a5a54"], [b - .7 * s, z + 36, b + .7 * s, z + 37.4, "#6a5a54"]]}}); w.box(a - .8 * s, b - .8 * s, z + 42, a + .8 * s, b + .8 * s, z + 43.6, "#7c4e3e"); w.box(a - .5 * s, b - .5 * s, z + 43.6, a + .5 * s, b + .5 * s, z + 46.4, "#96614c"); w.shadow(a - .7, b - .7, a + .7, b + .7, 34, z, 1); }
  function fence(w, a0, b0, a1, b1, z) { const i = b0 === b1, L = i ? a1 - a0 : b1 - b0, n = Math.max(1, Math.round(L / 1.6)); for (let k = 0; k <= n; k++) { const t = L * k / n, a = i ? a0 + t : a0, b = i ? b0 : b0 + t; w.box(a - .1, b - .1, z, a + .1, b + .1, z + 17, k % 2 ? "#8c765f" : "#99836c"); } for (const zz of [5.6, 11.6]) i ? w.box(a0, b0 - .05, z + zz, a1, b0 + .05, z + zz + 2, "#a8927a") : w.box(a0 - .05, b0, z + zz, a0 + .05, b1, z + zz + 2, "#a8927a"); }
  function townGate(w, i, j0, j1, z, NIGHT) {   // an arch over the end of the street: read by whoever gets off the train
    const T = "MEATPROXY", m = (j0 + j1) / 2; for (const b of [j0, j1]) { w.box(i - .3, b - .3, z, i + .3, b + .3, z + 4, "#a8927e"); w.box(i - .17, b - .17, z + 4, i + .17, b + .17, z + 64, "#8c765f"); w.box(i - .24, b - .24, z + 64, i + .24, b + .24, z + 66, "#6e5a48"); }
    w.box(i - .1, j0 + .17, z + 44, i + .1, j1 - .17, z + 60, NIGHT ? "!#cdb898" : "!#f1e2c8", {deco: {right: [[j0 + .17, z + 44, j1 - .17, z + 45.6, "#8e3b2e"], [j0 + .17, z + 58.4, j1 - .17, z + 60, "#8e3b2e"]]}, text: [{f: "right", a: m, z: z + 48, t: T, s: Math.min(11, 11 * (j1 - j0 - .8) * 16 / K.measure(T, 11, GAME, 900)), c: "#6a2418", wt: 900, font: GAME}]});
    w.box(i - .14, j0 - .5, z + 60, i + .14, j1 + .5, z + 62.4, "#7e6a58"); if (NIGHT) { for (const b of [m - 1.4, m + 1.4]) { w.box(i + .12, b - .1, z + 38, i + .3, b + .1, z + 43, "!#ffe2c4"); w.halo(i + .3, b, z + 42, 34, WARM, .55); } }
  }
  function haltShelter(w, i0, j0, i1, j1, z, NIGHT) { const C = "#c9b9a2"; w.box(i0, j0, z, i0 + .2, j1, z + 40, {front: C, right: "#d8c9b2", top: C}, {deco: {right: [[j0, z + 13, j1, z + 14, "#8e3b2e"], [j0 + .5, z + 18, j0 + 1.7, z + 32, "#8e3b2e"], [j0 + .62, z + 19.2, j0 + 1.58, z + 30.8, "#f6eede"], [j1 - 1.7, z + 18, j1 - .7, z + 32, "#5a4a44"], [j1 - 1.62, z + 19, j1 - .78, z + 31, NIGHT ? "!#ffd8ac" : "#8fb4c4"]]}}); w.box(i0 + .3, j0 + .4, z + 7, i0 + .95, j1 - .4, z + 9, "#97816b"); for (const b of [j0 + .5, j1 - .7]) w.box(i0 + .35, b, z, i0 + .9, b + .14, z + 7, POST); for (const b of [j0 + .05, j1 - .2]) w.box(i1 - .15, b, z, i1, b + .15, z + 40, POST); w.box(i0 - .3, j0 - .3, z + 40, i1 + .3, j1 + .3, z + 42, "#7c4e3e"); w.box(i0 - .3, j0 - .3, z + 42, i0 + .9, j1 + .3, z + 44.4, "#96614c"); for (const b of [j0 + .6, j1 - .7]) w.box(i1 - .1, b, z + 42.02, i1, b + .1, z + 46, POST); w.box(i1 - .14, j0, z + 46, i1 + .02, j1, z + 55, "#4f8aa6", {text: [{f: "right", a: (j0 + j1) / 2, z: z + 48.6, t: "END OF THE LINE", s: Math.min(6, 6 * (j1 - j0 - .4) * 16 / K.measure("END OF THE LINE", 6, GAME, 900)), c: "!#fbf3e4", wt: 900, font: GAME}]}); w.shadow(i0, j0, i1, j1, 30, z, .8); if (NIGHT) { w.halo(i0 + .7, (j0 + j1) / 2, z + 32, 40, WARM, .5); w.pool(i1, (j0 + j1) / 2, z, 90, WARM, .5); } }
  function laundry(w, a, b, z, L) { for (const q of [0, L]) w.box(a - .08, b + q - .08, z, a + .08, b + q + .08, z + 30, POST); w.box(a - .02, b, z + 27, a + .02, b + L, z + 27.6, "#8a7a6e"); [["#efe6d8", 11, .7], ["#5e7a90", 14, .55], ["#b8604a", 9, .5], ["#efe6d8", 13, .6]].reduce((y, [c, h, q]) => { w.box(a - .03, y, z + 27 - h, a + .03, y + q, z + 27, c); return y + q + .18; }, b + .35); }

  /* ---------- what grows and lies about here ---------- */
  function saguaro(w, a, b, z, H, r) { const c = ["#5d8c62", "#66966a", "#55845c"][Math.floor(r() * 3)], q = .2, rib = (x0, x1, z0, z1) => { const o = []; for (let x = x0 + .09; x < x1 - .04; x += .13) o.push([x, z0, x + .045, z1, K.shade(c, .8)]); return o; }, B = (a0, b0, z0, a1, b1, z1) => w.box(a0, b0, z0, a1, b1, z1, c, {deco: {front: rib(a0, a1, z0, z1), right: rib(b0, b1, z0, z1)}});
    B(a - q, b - q, z, a + q, b + q, z + H); w.box(a - .13, b - .13, z + H, a + .13, b + .13, z + H + 2, K.tint(c, .12)); const arm = (s, ax, h0, h1) => { const e = .62; if (ax) { B(s > 0 ? a + q : a - e, b - .12, z + h0, s > 0 ? a + e : a - q, b + .12, z + h0 + 4.4); B(a + s * e - (s > 0 ? .02 : .24), b - .13, z + h0, a + s * e + (s > 0 ? .24 : .02), b + .13, z + h1); } else { B(a - .12, s > 0 ? b + q : b - e, z + h0, a + .12, s > 0 ? b + e : b - q, z + h0 + 4.4); B(a - .13, b + s * e - (s > 0 ? .02 : .24), z + h0, a + .13, b + s * e + (s > 0 ? .24 : .02), z + h1); } };
    if (H > 26) { const x = r() < .5; arm(1, x, H * .36, H * (.62 + r() * .18)); arm(-1, x, H * .5, H * (.76 + r() * .14)); } if (r() < .5) w.box(a - .06, b - .06, z + H + 2, a + .06, b + .06, z + H + 3.6, "#f4b0b8"); w.shadow(a - q, b - q, a + q, b + q, H, z, .9); }
  function joshua(w, a, b, z, H, r) {   // a crooked trunk, a few arms, each with a mop of spiky leaves
    const c = "#8d7256", G = ["#7d9468", "#88a072", "#6f875d"], tuft = (x, y, zz, q) => { const col = G[Math.floor(r() * 3)]; w.box(x - q, y - q * .6, zz + 1, x + q, y + q * .6, zz + 5.5, col); w.box(x - q * .6, y - q, zz + 1, x + q * .6, y + q, zz + 5.5, col); w.box(x - q * .62, y - q * .62, zz + 5.5, x + q * .62, y + q * .62, zz + 10, K.tint(col, .1)); w.box(x - q * .2, y - q * .2, zz + 10, x + q * .2, y + q * .2, zz + 13, K.tint(col, .2)); };
    w.box(a - .15, b - .15, z, a + .15, b + .15, z + H * .5, c); w.box(a - .09, b - .11, z + H * .5, a + .15, b + .13, z + H * .8, K.tint(c, .06)); tuft(a + .03, b, z + H * .8, .36);
    for (const [u, v, h0, h1] of [[.62, .04, .4, .62], [-.58, -.05, .5, .74], [.05, .58, .34, .5]]) { w.box(Math.min(a, a + u) - .07, Math.min(b, b + v) - .07, z + H * h0, Math.max(a, a + u) + .07, Math.max(b, b + v) + .07, z + H * h0 + 3.6, c); w.box(a + u - .09, b + v - .09, z + H * h0, a + u + .09, b + v + .09, z + H * h1, c); tuft(a + u, b + v, z + H * h1, .3); }
    w.shadow(a - .16, b - .16, a + .16, b + .16, H, z, 1);
  }
  function prickly(ops, a, b, z, r) { const c = ["#7a9c68", "#6e9262"][Math.floor(r() * 2)], pad = (x, y, zz, wd, h, i) => { i ? BX(ops, x - wd, y - .07, zz, x + wd, y + .07, zz + h, c) : BX(ops, x - .07, y - wd, zz, x + .07, y + wd, zz + h, c); }; pad(a - .28, b - .1, z, .2, 7, 1); pad(a - .4, b - .12, z + 7, .17, 6, 1); pad(a + .12, b - .05, z, .24, 9, 1); pad(a + .02, b, z + 9, .18, 7, 1); pad(a + .3, b, z + 8, .17, 6.4, 1); pad(a + .1, b + .3, z, .2, 6.6, 0); BX(ops, a + .26, b - .05, z + 14.4, a + .36, b + .05, z + 16, "#e8788a"); BX(ops, a - .44, b - .15, z + 13, a - .34, b - .06, z + 14.4, "#e8788a"); }
  function barrelCactus(ops, a, b, z, r) { const s = .2 + r() * .08, h = 8 + r() * 4, c = "#5f9068", d = []; for (let x = -s + .05; x < s; x += .12) d.push(x); BX(ops, a - s * .8, b - s * .8, z, a + s * .8, b + s * .8, z + h, c); BX(ops, a - s, b - s, z + 1.4, a + s, b + s, z + h - 1.6, c, {deco: {front: d.map(x => [a + x, z + 1.4, a + x + .04, z + h - 1.6, K.shade(c, .76)]), right: d.map(x => [b + x, z + 1.4, b + x + .04, z + h - 1.6, K.shade(c, .76)])}}); BX(ops, a - .1, b - .1, z + h, a + .1, b + .1, z + h + 1.4, "#ee8a94"); }
  function agave(ops, a, b, z, s, r) { const n = 11, off = r() * 6, c = ["#93b0a2", "#86a698", "#a2bbaa"][Math.floor(r() * 3)], L = []; for (let k = 0; k < n; k++) { const t = off + k / n * Math.PI * 2, l = (.55 + (k % 2) * .2) * s; L.push([Math.cos(t), Math.sin(t), l, (k % 2 ? 6 : 11) * s, k]); } L.sort((p, q) => p[0] + p[1] - q[0] - q[1]); for (const [u, v, l, h, k] of L) { const w = .11 * s, x = -v, y = u; ops.push(["p", [...P(a + x * w, b + y * w, z), ...P(a + u * l * .5 + x * w, b + v * l * .5 + y * w, z + h * .8), ...P(a + u * l, b + v * l, z + h), ...P(a + u * l * .5 - x * w, b + v * l * .5 - y * w, z + h * .8), ...P(a - x * w, b - y * w, z)], K.lit(k % 2 ? c : K.shade(c, .84), [.3, .3, .8]), null, .2]); } }
  function dryGrass(ops, a, b, z, r) { const n = 4 + Math.floor(r() * 4); for (let k = 0; k < n; k++) { const x = a + (r() - .5) * .55, y = b + (r() - .5) * .55, q = .035 + r() * .03; BX(ops, x - q, y - q, z, x + q, y + q, z + 3 + r() * 5.4, ["#c9b08e", "#b59a78", "#d6c1a2", "#a89272"][k % 4]); } }
  function tumbleweed(ops, a, b, z, r) { const s = .3 + r() * .12, h = s * 28, c = "#a88a68"; BX(ops, a - s * .7, b - s * .7, z, a + s * .7, b + s * .7, z + h, K.shade(c, .8)); BX(ops, a - s, b - s * .7, z + h * .18, a + s, b + s * .7, z + h * .8, c); BX(ops, a - s * .7, b - s, z + h * .18, a + s * .7, b + s, z + h * .8, c); for (let k = 0; k < 12; k++) { const t = r() * 6.3, u = r() * 6.3, x = a + Math.cos(t) * s, y = b + Math.sin(t) * s, zz = z + h * r(), x2 = a + Math.cos(u) * s, y2 = b + Math.sin(u) * s; ops.push(["l", ...P(x, y, zz), ...P(x2, y2, z + h * r()), K.lit(k % 2 ? "#7e6248" : "#cbb090", [0, 1, 0]), .8, null, null]); } }
  function bones(ops, a, b, z) { const C = "#f4ede0"; for (let k = 0; k < 4; k++) { const x = a - .1 + k * .3; BX(ops, x, b - .34, z, x + .07, b - .26, z + 7 - k * .6, C); BX(ops, x, b - .3, z + 6.6 - k * .6, x + .07, b + .3, z + 7.8 - k * .6, C); BX(ops, x, b + .24, z, x + .07, b + .32, z + 7 - k * .6, C); } BX(ops, a - .2, b - .06, z + 7.6, a + 1.05, b + .06, z + 8.8, C); BX(ops, a - .72, b - .15, z, a - .34, b + .15, z + 5, C, {deco: {front: [[a - .64, z + 2.6, a - .52, z + 4, "#4a3a38"]]}}); for (const s of [-1, 1]) { BX(ops, a - .44, b + s * .3 - .14, z + 4, a - .36, b + s * .3 + .14, z + 5.4, C); BX(ops, a - .44, b + s * .46 - .04, z + 5, a - .36, b + s * .46 + .04, z + 8.6, C); } }
  function stones(ops, a, b, z, s, r) { const C = ["#c0684a", "#b35c42", "#d08360"]; BX(ops, a - .4 * s, b - .34 * s, z, a + .36 * s, b + .3 * s, z + 6 * s, C[Math.floor(r() * 3)]); BX(ops, a - .24 * s, b - .26 * s, z + 6 * s, a + .2 * s, b + .14 * s, z + 9 * s, C[2]); BX(ops, a + .4 * s, b - .06 * s, z, a + .66 * s, b + .22 * s, z + 3.4 * s, C[1]); }
  function deadTree(w, a, b, z) { const c = "#a89482", B = (x0, y0, z0, x1, y1, z1) => w.box(a + x0, b + y0, z + z0, a + x1, b + y1, z + z1, c); B(-.15, -.15, 0, .15, .15, 18); B(-.12, -.12, 18, .12, .12, 34); B(.12, -.07, 21, .62, .07, 24); B(.5, -.07, 24, .64, .07, 36); B(-.6, -.07, 27, -.12, .07, 29.6); B(-.62, -.07, 29.6, -.5, .07, 42); B(-.08, .12, 14, .08, .5, 16.6); B(-.07, .4, 16.6, .07, .52, 26); w.shadow(a - .12, b - .12, a + .12, b + .12, 36, z, 1); }
  function vulture(w, a, b, z) { const c = "#4a3e46"; w.box(a - .2, b - .22, z + 2, a + .2, b + .16, z + 10, c, {deco: {front: [[a - .05, z + 2, a + .05, z + 8, "#5c4e56"]]}}); w.box(a - .25, b - .2, z + 4, a - .2, b + .1, z + 11, "#3c3238"); w.box(a + .2, b - .2, z + 4, a + .25, b + .1, z + 11, "#3c3238"); w.box(a - .14, b - .06, z + 10, a + .14, b + .2, z + 11.6, "#efe6dc"); w.box(a - .08, b + .04, z + 11.6, a + .08, b + .24, z + 15, "#d88a7a", {deco: {front: [[a - .06, z + 13, a - .02, z + 14, "!#1a1216"], [a + .02, z + 13, a + .06, z + 14, "!#1a1216"]]}}); w.box(a - .03, b + .24, z + 11.6, a + .03, b + .36, z + 13.4, "#e6d8c8"); for (const q of [-.1, .04]) w.box(a + q, b - .02, z, a + q + .06, b + .1, z + 2, "#b8978a"); }
  function dog(w, a, b, z) {   // sits, head up, looking down the street (+i)
    const c = "#b9835a", d = "#8a5c40", e = "#f0e2cf";
    w.box(a - .5, b - .24, z, a + .04, b + .24, z + 8, c); for (const v of [-.32, .2]) w.box(a - .3, b + v, z, a + .16, b + v + .12, z + 3.4, K.shade(c, .88));
    w.box(a - .16, b - .19, z + 8, a + .3, b + .19, z + 14, c); w.box(a + .04, b - .19, z + 4, a + .32, b + .19, z + 8, c, {deco: {right: [[b - .1, z + 4, b + .1, z + 8, e]]}}); for (const v of [-.19, .05]) w.box(a + .16, b + v, z, a + .32, b + v + .14, z + 4, e);
    w.box(a - .06, b - .24, z + 14, a + .4, b + .24, z + 22.4, c, {deco: {right: [[b - .17, z + 18.4, b - .08, z + 20, "!#2a1c1a"], [b + .08, z + 18.4, b + .17, z + 20, "!#2a1c1a"]], front: [[a + .2, z + 18.4, a + .3, z + 20, "!#2a1c1a"]]}}); w.box(a + .4, b - .13, z + 14.6, a + .64, b + .13, z + 18, e, {deco: {right: [[b - .06, z + 16.6, b + .06, z + 18, "!#2a1c1a"]]}});
    for (const v of [-.32, .24]) w.box(a - .02, b + v, z + 16, a + .16, b + v + .08, z + 23, d); w.box(a - .74, b - .05, z, a - .5, b + .05, z + 7, d); w.shadow(a - .5, b - .25, a + .3, b + .25, 14, z, .8);
  }
  function lizard(w, a, b, z) { const c = "#4fa08c"; w.box(a - .24, b - .07, z, a + .14, b + .07, z + 1.6, c, {deco: {top: [[a - .2, b - .02, a + .12, b + .02, "#bfe6d0"]]}}); w.box(a + .14, b - .06, z + .3, a + .3, b + .06, z + 2.2, c); w.box(a - .56, b - .03, z, a - .24, b + .03, z + 1, c); for (const [p, q] of [[-.14, .07], [.06, .07], [-.14, -.17], [.06, -.17]]) w.box(a + p, b + q, z, a + p + .06, b + q + .1, z + .8, c); }
  // wheel tracks: pairs of darker lines along the street
  function ruts(ops, L, s0, col, al) { const pts = []; for (let k = 1; k < L.length; k++) { const p = L[k - 1], q = L[k], l = Math.hypot(q[0] - p[0], q[1] - p[1]); for (let t = 0; t < l; t += .5) pts.push([p[0] + (q[0] - p[0]) * t / l, p[1] + (q[1] - p[1]) * t / l]); } const N = pts.map((p, k) => { const a = pts[Math.max(0, k - 1)], b = pts[Math.min(pts.length - 1, k + 1)], l = Math.hypot(b[0] - a[0], b[1] - a[1]) || 1; return [(b[0] - a[0]) / l, (b[1] - a[1]) / l]; }); const pt = (k, s) => P(pts[k][0] - N[k][1] * s, pts[k][1] + N[k][0] * s, GZ - .38); for (const s of [s0 - .5, s0 + .5]) for (let k = 1; k < pts.length; k++) { if (hsh(k >> 2, Math.round(s * 10)) % 6 === 0) continue; const e = Math.sin(k * .21 + s0 * 3) * .13, f = Math.sin((k - 1) * .21 + s0 * 3) * .13; ops.push(["p", [...pt(k - 1, s + f - .09), ...pt(k, s + e - .09), ...pt(k, s + e + .09), ...pt(k - 1, s + f + .09)], K.lit(col, [0, 0, 1]), al, 0]); } }
  // a barrow of things about a yard: split wood in a stack, a wagon wheel that leans, sacks
  function woodStack(w, a, b, z, L) { for (let q = 0; q < 3; q++) for (let k = 0; k < Math.round(L / .34); k++) w.box(a + k * .34, b - .4, z + q * 4.4, a + k * .34 + .31, b + .4, z + q * 4.4 + 4.2, "#8f6a50", {deco: {front: [[a + k * .34 + .04, z + q * 4.4 + .5, a + k * .34 + .27, z + q * 4.4 + 3.7, k % 2 ? "#d8b795" : "#cba684"]]}}); w.shadow(a, b - .4, a + L, b + .4, 12, z, .8); }
  function sacks(w, a, b, z) { for (const [u, v, q, h0, h1, c] of [[0, 0, .3, 0, 7, "#d9c6aa"], [.5, .12, .28, 0, 6.4, "#cdb898"], [.24, .06, .26, 7, 12.6, "#e2d2ba"]]) { w.box(a + u - q, b + v - q * .8, z + h0, a + u + q, b + v + q * .8, z + h1, c); w.box(a + u - .06, b + v - .06, z + h1, a + u + .06, b + v + .06, z + h1 + 1.4, "#a48a6c"); } }
  function cartTrack(ops, L, zf, b0, b1, g = 1) {
    const G = K.lit("#7d7888", [0, 0, 1]), S = K.lit("#6a4630", [0, 0, 1]), pts = []; for (let k = 1; k < L.length; k++) { const p = L[k - 1], q = L[k], l = Math.hypot(q[0] - p[0], q[1] - p[1]); for (let t = 0; t < l; t += .25) pts.push([p[0] + (q[0] - p[0]) * t / l, p[1] + (q[1] - p[1]) * t / l]); } pts.push(L[L.length - 1]);
    const N = pts.map((p, k) => { const a = pts[Math.max(0, k - 1)], b = pts[Math.min(pts.length - 1, k + 1)], l = Math.hypot(b[0] - a[0], b[1] - a[1]) || 1; return [(b[0] - a[0]) / l, (b[1] - a[1]) / l]; });
    const pt = (k, s, f = 0) => { const [a, b] = pts[k], [u, v] = N[k]; return P(a - v * s + u * f, b + u * s + v * f, zf(a, b) + (f ? 0 : .5)); };
    const on = k => pts[k][1] >= b0 && pts[k][1] < b1;
    for (let k = 1; k < pts.length - 1; k += 2) if (on(k)) ops.push(["p", [...pt(k, -.6 * g, -.08 * g), ...pt(k, .6 * g, -.08 * g), ...pt(k, .6 * g, .08 * g), ...pt(k, -.6 * g, .08 * g)], S, null, 0]);
    for (const s of [-.42 * g, .42 * g]) for (let k = 1; k < pts.length; k++) if (on(k) && on(k - 1)) ops.push(["p", [...pt(k - 1, s - .05), ...pt(k, s - .05), ...pt(k, s + .05), ...pt(k - 1, s + .05)], G, null, .3]);
  }

  /* the office's front, in front of the clerk: the counter with its scales and ledger, the posts, the transom with the sign */
  function officeFront(W, O, NIGHT) {
    const {i0, j1, i1, z} = O, H = 52, WALL = "#efe3c4", CT = z + 11;
    W.box(i0 + .3, j1 - .3, z + 2, i1 - .3, j1, CT, "#b9845a", {deco: {front: [0, 1, 2, 3, 4, 5].map(k => [i0 + .5 + k * .7, z + 3.6, i0 + .56 + k * .7, CT - 1.6, "#8a5a3a"])}});
    W.box(i0 + .2, j1 - .5, CT, i1 - .2, j1 + .16, CT + 1.4, "#a8743a", {deco: {front: [[i0 + .2, CT, i1 - .2, CT + .5, "#6e4428"]]}});
    for (const a of [i0, i1 - .4]) W.box(a, j1 - .4, z + 2, a + .4, j1 + .06, z + H, WALL, {deco: {front: [[a, z + 2, a + .4, z + 10, "#c9bfae"]]}});
    W.box(i0 + .4, j1 - .3, z + 43, i1 - .4, j1, z + H, WALL);
    // the sign: dark green, ASSAY OFFICE in gold
    const tw = K.measure("ASSAY OFFICE", 4.6, GAME, 900) / 16 + .9, mid = (i0 + i1) / 2;
    W.box(mid - tw / 2, j1, z + 43.6, mid + tw / 2, j1 + .18, z + 51, "#2f5a44", {deco: {front: [[mid - tw / 2, z + 43.6, mid + tw / 2, z + 44.4, "#b8845a"], [mid - tw / 2, z + 50.2, mid + tw / 2, z + 51, "#b8845a"]]},
      text: [{f: "front", a: mid, z: z + 45.6, t: "ASSAY OFFICE", s: 4.6, c: "!#f4e8c8", wt: 900, font: GAME}]});
    // on the counter: the ledger open, the scales (brass) with a gem in one pan, a desk lamp with a green shade
    const zc = CT + 1.4;
    W.box(i0 + .5, j1 - .44, zc, i0 + 1.5, j1 - .04, zc + .6, "#fff8ec", {deco: {top: [[i0 + .98, j1 - .44, i0 + 1.02, j1 - .04, "#c9bfae"], [i0 + .6, j1 - .3, i0 + .9, j1 - .27, "#8a8496"], [i0 + 1.1, j1 - .3, i0 + 1.4, j1 - .27, "#8a8496"]]}});
    const sx = i0 + 2.2, B0 = "#b8845a";
    W.box(sx - .25, j1 - .36, zc, sx + .25, j1 - .1, zc + 1, B0); W.box(sx - .04, j1 - .26, zc + 1, sx + .04, j1 - .2, zc + 9, B0);
    W.box(sx - .62, j1 - .26, zc + 8.4, sx + .62, j1 - .2, zc + 9.2, B0);
    for (const a of [sx - .55, sx + .55]) { W.box(a - .01, j1 - .24, zc + 4.6, a + .01, j1 - .22, zc + 8.4, "#8a6a2a"); W.box(a - .22, j1 - .34, zc + 3.8, a + .22, j1 - .12, zc + 4.6, B0); }
    W.box(sx + .42, j1 - .3, zc + 4.6, sx + .62, j1 - .14, zc + 6, "!" + GEMS[0]);
    const lx = i1 - 1.1;
    W.box(lx - .15, j1 - .4, zc, lx + .15, j1 - .1, zc + .6, "#3a3550"); W.box(lx - .03, j1 - .28, zc + .6, lx + .03, j1 - .22, zc + 5.4, "#3a3550");
    W.box(lx - .25, j1 - .44, zc + 5, lx + .25, j1 - .06, zc + 7, "#2f7a4a");
    if (NIGHT) { W.box(lx - .19, j1 - .4, zc + 4.8, lx + .19, j1 - .1, zc + 5, "!#fff0b0"); W.halo(lx, j1 - .25, zc + 3.6, 12, "#ffe0a0", .7); }
  }

  /* ---------- the review department: two rows of grey cubicles under strip lights, open at the front and the top so the
     people and their paper read from the campus. in: {waiting: pull requests to read, busy: how many are reading} ---------- */
  function reviewOffice(W, O, R, NIGHT) {
    const {i0, j0, i1, j1, z} = O, H = 40, WALL = "#d6d0bc", IN = "#cfc9b4", CAP = "#8f8a7a", PART = "#9c9a96", PCAP = "#7c7a78", DESK = "#c8b898";
    const zf = z + 1.6, waiting = Math.max(0, R.waiting | 0), busy = Math.max(0, Math.min(4, R.busy == null ? 4 : R.busy | 0));
    // the floor: worn carpet tiles
    const tiles = []; for (let a = 0; a < Math.floor(i1 - i0); a++) for (let b = 0; b < Math.floor(j1 - j0); b++) if ((a + b) % 2) tiles.push([i0 + .3 + a, j0 + .3 + b, i0 + 1.3 + a, j0 + 1.3 + b, "#7f8490"]);
    for (const [a, b, x, y] of [[4.2, 5, 2.6, .5], [8.3, 4.2, 1.6, 1], [.4, 4.7, 1.7, .8], [6.6, 2.5, 1, .5], [8.4, 5, 1.9, .5]]) tiles.push([i0 + a, j0 + b, i0 + a + x, j0 + b + y, "#d8b594"], [i0 + a + .3, j0 + b - .16, i0 + a + x - .4, j0 + b, "#d8b594"]);
    W.box(i0 - .15, j0 - .15, z, i1 + .15, j1 + .15, zf, "#8a8f9a", {shadow: 1.2, deco: {top: tiles, front: [[i0 - .15, z, i1 + .15, z + 1, "#a89f8c"]], right: [[j0 - .15, z, j1 + .15, z + 1, "#a89f8c"]]}});
    // the two back walls: a window with blinds, a clock at five to five, a chart going nowhere, a poster
    const day = NIGHT ? "#3a4470" : "#a9c4d8", blinds = (a0, a1) => { const o = [[a0 - .1, zf + 15, a1 + .1, zf + 31, "#a8a290"], [a0, zf + 16, a1, zf + 30, day]]; for (let q = 0; q < 6; q++) o.push([a0, zf + 17 + q * 2.2, a1, zf + 17.9 + q * 2.2, "#e8e2d0"]); return o; };
    W.box(i0, j0, zf, i1, j0 + .3, zf + H, {front: IN, right: WALL, top: CAP}, {deco: {front: [[i0, zf, i1, zf + 2, "#8f8a7a"], ...blinds(i0 + 1, i0 + 2.9), ...blinds(i0 + 3.6, i0 + 5.5),
      [i0 + 6.1, zf + 16, i0 + 7.9, zf + 30, "#5a5448"], [i0 + 6.2, zf + 16.8, i0 + 7.8, zf + 29.2, "#f6f3ea"], ...[4, 4.6, 4.2, 4.8, 4.4].map((v, q) => [i0 + 6.35 + q * .28, zf + 18, i0 + 6.55 + q * .28, zf + 18 + v, "#8a9ab0"]), [i0 + 6.35, zf + 26.4, i0 + 7.4, zf + 27.4, "#8a8496"],
      [i0 + 8.5, zf + 18, i0 + 9.9, zf + 32, "#3a3a48"], [i0 + 8.6, zf + 22, i0 + 9.8, zf + 31, "#7a9ab0"], [i0 + 8.6, zf + 22, i0 + 9.8, zf + 25, "#4a6a5a"], [i0 + 8.8, zf + 19.4, i0 + 9.6, zf + 20.4, "#f6f3ea"]]}});
    W.box(i0, j0 + .3, zf, i0 + .3, j1, zf + H, {front: WALL, right: IN, top: CAP}, {deco: {right: [[j0 + .3, zf, j1, zf + 2, "#8f8a7a"], [j0 + 2.2, zf + 16, j0 + 3.2, zf + 30, "#3a3a48"], [j0 + 2.3, zf + 17.2, j0 + 3.1, zf + 28.8, "!#f6f3ea"], [j0 + 2.66, zf + 22.6, j0 + 2.74, zf + 27.6, "!#2a2433"], [j0 + 2.7, zf + 22.4, j0 + 3, zf + 23.6, "!#2a2433"]]}});
    // strip lights along both walls: flat and white, day and night
    W.box(i0 + .8, j0 + .32, zf + H - 4, i1 - .6, j0 + .6, zf + H - 2.6, "!#f4f8ec"); W.box(i0 + .32, j0 + 1, zf + H - 4, i0 + .6, j1 - .6, zf + H - 2.6, "!#f4f8ec");
    if (NIGHT) { for (const a of [i0 + 2, i0 + 5, i0 + 8]) W.halo(a, j0 + .6, zf + H - 4, 26, "#e4f4e0", .5); W.pool((i0 + i1) / 2, (j0 + j1) / 2, zf, 96, "#dff0dc", .42); }

    // paper: a pile, its sheets not quite square
    const pile = (a, b, zz, n, sz = .3) => { for (let k = 0; k < n; k++) { const d = ((k * 7 + Math.round(a * 5)) % 5 - 2) * .025, e = ((k * 3 + Math.round(b * 7)) % 5 - 2) * .02, z0 = zz + k * 1.7;
      W.box(a - sz + d, b - sz * .8 + e, z0, a + sz + d, b + sz * .8 + e, z0 + 1.66, k % 4 === 3 ? "#efe4c0" : "#f6f3ea", {deco: {front: [[a - sz + d, z0 + .7, a + sz + d, z0 + .95, "#cfc9ba"]], right: [[b - sz * .8 + e, z0 + .7, b + sz * .8 + e, z0 + .95, "#cfc9ba"]]}}); } };
    const box = (a, b, zz) => { W.box(a - .38, b - .32, zz, a + .38, b + .32, zz + 6.4, "#c49a66", {deco: {front: [[a - .16, zz + 3.6, a + .16, zz + 4.6, "#7a5a36"]]}}); W.box(a - .42, b - .36, zz + 6.42, a + .42, b + .36, zz + 7.8, "#b48a58"); };

    // six cubicles, two rows of three: whoever sits there faces you over their desk
    const cw = 2.5, ci = i0 + .75, ph = 13, who = [[0, 0], [2, 0], [1, 1], [0, 1]], poses = ["typeB", "type", "snooze", "typeB"];
    for (let r = 0; r < 2; r++) {
      const b0 = j0 + .8 + r * 2.45, b1 = b0 + 1.95, last = ci + 3 * cw;
      if (r) W.box(ci, b0, zf, last, b0 + .1, zf + ph, {front: PART, right: PART, top: PCAP});
      for (let c = 0; c <= 3; c++) W.box(ci + c * cw - (c === 3 ? .1 : 0), b0 + (r ? .1 : 0), zf, ci + c * cw + (c === 3 ? 0 : .1), b1, zf + ph, {front: PART, right: PART, top: PCAP}, {deco: {right: [[b0 + .5, zf + 7, b0 + .8, zf + 10, "#f6f3ea"], [b0 + 1, zf + 6.4, b0 + 1.25, zf + 8.8, "#f2e08a"]]}});
      for (let c = 0; c < 3; c++) {
        const a0 = ci + c * cw + .12, a1 = ci + (c + 1) * cw - .1, am = (a0 + a1) / 2, dz = zf + 8;
        const seat = who.findIndex(([x, y]) => x === c && y === r), here = seat >= 0 && seat < busy;
        // the desk across the front, its own low panel
        W.box(a0, b1 - .55, zf, a1, b1 - .47, dz - .9, "#8c8a88"); W.box(a0, b1 - .72, dz - .9, a1, b1, dz, DESK);
        if (seat >= 0) W.box(am - .3, b0 + .55, zf, am + .3, b0 + 1.02, zf + 4, "#4a4e5c");
        if (here) W.fig(REVIEWERS[seat], {pose: poses[seat], view: "SW", mood: "calm"}, am, b0 + .82, zf + .4);
        // a beige monitor at the side, seen from behind, and the day's paper
        const mx = c % 2 ? a0 + .42 : a1 - .42;
        W.box(mx - .3, b1 - .56, dz, mx + .3, b1 - .14, dz + 6.4, "#d2c8aa", {deco: {front: [[mx - .2, dz + 1.4, mx + .2, dz + 1.8, "#a89e82"], [mx - .2, dz + 2.4, mx + .2, dz + 2.8, "#a89e82"], [mx - .2, dz + 3.4, mx + .2, dz + 3.8, "#a89e82"]]}});
        const px = c % 2 ? a1 - .4 : a0 + .4;
        if (here) { pile(px, b1 - .36, dz, 2 + (seat * 2 + waiting) % 4, .27); W.box(am - .1, b1 - .24, dz, am + .06, b1 - .1, dz + 1.8, ["#e8e2d0", "#6a8ab0", "#e8e2d0", "#8a5a4a"][seat]); }
        else if (seat >= 0) { if (waiting > 4) pile(px, b1 - .36, dz, 3, .27); }   // gone home: a clear desk, unless work waits
        else { pile(px, b1 - .36, dz, 6, .27); pile(am - .1, b1 - .38, dz, 4, .27); box(am - .3, b0 + .75, zf); box(am + .5, b0 + .8, zf); box(am - .1, b0 + .78, zf + 7.8); }
      }
    }

    // the right aisle: filing cabinets, the copier with its tray full, a water cooler, and the pile that is waiting
    const ax = ci + 3 * cw + .35;
    for (let k = 0; k < 2; k++) { const a = ax + .1 + k * .8; W.box(a, j0 + .34, zf, a + .72, j0 + 1, zf + 17, "#a4a08e", {deco: {front: [0, 1, 2, 3].flatMap(q => [[a + .05, zf + .8 + q * 4.1, a + .67, zf + 4.3 + q * 4.1, "#b8b4a2"], [a + .26, zf + 2.4 + q * 4.1, a + .46, zf + 3.1 + q * 4.1, "#6a6658"]])}}); }
    pile(ax + .46, j0 + .66, zf + 17, 5, .28);
    const cz = zf + 12;
    W.box(ax + .3, j0 + 1.75, zf, ax + 1.7, j0 + 2.75, cz, "#c6c4b8", {deco: {front: [[ax + .4, zf + 1.4, ax + 1.6, zf + 4.4, "#b0aea2"], [ax + .4, zf + 5.2, ax + 1.6, zf + 8.2, "#b0aea2"], [ax + 1.2, cz - 2.4, ax + 1.6, cz - 1.2, "!#e0503a"]]}});
    W.box(ax + .3, j0 + 1.75, cz + .02, ax + 1.7, j0 + 2.35, cz + 2.4, "#8a8a8e"); W.box(ax + .05, j0 + 1.95, cz - 5, ax + .3, j0 + 2.55, cz - 4.2, "#9a988c");
    pile(ax + 1, j0 + 2.56, cz, 2, .24);
    W.box(ax + 1.3, j0 + 3.15, zf, ax + 1.75, j0 + 3.6, zf + 9, "#e6e6e2"); W.box(ax + 1.36, j0 + 3.21, zf + 9.02, ax + 1.69, j0 + 3.54, zf + 15, "#8ac4e0");
    // one sheet pile per four pull requests that wait, at least one: the higher, the later it gets
    const towers = Math.max(1, Math.min(4, Math.ceil(waiting / 4)));
    for (let k = 0; k < towers; k++) pile(ax + .42 + (k % 2) * .8, j1 - 1.35 + Math.floor(k / 2) * .72, zf, k === towers - 1 ? 3 + (waiting % 4) * 2 : 9 - k * 1, .32);
    // sheets nobody picked up
    for (const [a, b] of [[ci + 1.2, j1 - .35], [ci + 4.6, j1 - .42], [ax + .2, j0 + 3.2], [ax - .1, j1 - 2.4]]) W.box(a, b, zf + .02, a + .34, b + .24, zf + .2, "#f6f3ea");

    // the front: a low sill with the name on it, a gap for the door; a plant that gave up
    const door = i1 - 2.3;
    W.box(i0, j1 - .1, zf, door, j1 + .1, zf + 8.4, {front: "#8a8474", right: "#8a8474", top: CAP}, {text: [{f: "front", a: (i0 + door) / 2, z: zf + 2.3, t: "DEPARTMENT OF REVIEWS", s: 4.4, c: "!#f2ead0", wt: 900, font: GAME}]});
    W.box(i1 - .5, j1 - .1, zf, i1, j1 + .1, zf + 8.4, {front: "#8a8474", right: "#8a8474", top: CAP});
    W.box(i1 - .1, j0 + .3, zf, i1 + .1, j1 - .1, zf + 8.4, {front: "#8a8474", right: "#8a8474", top: CAP});
    W.box(i1 - .95, j1 - .75, zf, i1 - .55, j1 - .35, zf + 4.4, "#a86a4a"); for (const [a, b, q] of [[0, 0, 9], [-.14, .06, 6.5], [.12, -.08, 7]]) W.box(i1 - .8 + a, j1 - .6 + b, zf + 4.4, i1 - .7 + a, j1 - .5 + b, zf + 4.4 + q, "#a89a5a");
  }

  /* where a fall lands in a lake: foam heaped round it, rings running out, a glow of spray */
  /* a hot-air balloon drifting beside the island, a passenger waving; its burner glows at night */
  function balloon(bi, bj, bz, NIGHT, W) {
    const bal = new K.World(), cols = ["#e0473a", "#fff1dc", "#e0473a", "#fff1dc"];
    [[.5, 6], [.9, 7], [1.4, 8], [1.8, 9], [2.1, 10], [2.2, 12], [2.1, 10], [1.8, 8], [1.3, 6], [.6, 4]].reduce((z, [r, hh], k) => { bal.box(bi - r, bj - r, z, bi + r, bj + r, z + hh, cols[k % 4], {deco: {front: [[bi - .15, z, bi + .15, z + hh, "#f0a85a"]], right: [[bj - .15, z, bj + .15, z + hh, "#f0a85a"]]}}); return z + hh; }, bz);
    for (const [a, b] of [[-.75, -.75], [.75, -.75], [-.75, .75], [.75, .75]]) bal.box(bi + a - .03, bj + b - .03, bz - 41, bi + a + .03, bj + b + .03, bz + 3, "#3a3550");
    bal.box(bi - .3, bj - .3, bz - 9, bi + .3, bj + .3, bz - 4, NIGHT ? "!#ff9a3a" : "#ff9a3a");   // (its glow by night: the app's, so it drifts along with it; 6 Dec)
    // the basket: a floor and four sides up to the passenger's waist
    const wk = (p, q) => [[p, bz - 43.4, q, bz - 41, "#7a5428"], [p, bz - 49, q, bz - 48, "#8c5f2e"], [p, bz - 54, q, bz - 53, "#8c5f2e"]], BW = "#b07c42";
    bal.box(bi - .85, bj - .85, bz - 60, bi + .85, bj + .85, bz - 58, "#7a5428"); bal.box(bi - .85, bj - .85, bz - 58, bi + .85, bj - .75, bz - 41, BW); bal.box(bi - .85, bj - .74, bz - 58, bi - .75, bj + .74, bz - 41, BW);
    bal.fig(B.person("marketing", 2), {pose: "wave", view: "SW", mood: "happy"}, bi - .05, bj - .05, bz - 57.9);
    bal.box(bi - .85, bj + .75, bz - 58, bi + .85, bj + .85, bz - 41, BW, {deco: {front: wk(bi - .85, bi + .85)}}); bal.box(bi + .75, bj - .74, bz - 58, bi + .85, bj + .74, bz - 41, BW, {deco: {right: wk(bj - .74, bj + .74)}});
    const ops = []; for (const it of K.sortItems(bal.items)) for (const q of it.ops) ops.push(q);
    return ops;
  }

  const BW = window.BlockyWorld = window.BlockyWorld || {};
  BW.islands = Object.assign(BW.islands || {}, {western: {campus, NI, NJ, LANES}});
})();
