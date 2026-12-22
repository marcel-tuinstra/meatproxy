/* The campus (D22, D33) as an island in the ocean, built with the world kit (world-kit.js, world-props.js, world-ground.js):
   a harbour village round a bay. One street follows the water from the review department to the lighthouse and joins every
   place: a tower per provider with one storey per project (a blade sign per storey), the Server room on posts in the lagoon
   that cools it, the mine in the mountain's foot with its assay office, the pier its ore leaves from. The lighthouse counts
   what waits for you; its lamp is yellow only then. With night set only real light sources glow (A8).
     BlockyWorld.islands.harbour.campus(svg, {claude: [storey], chatgpt: [storey], waiting, quests, engine, racks, night})
   storey: {name, wait, kind: project|factory|chats, logo}. Positions in tiles (i, j), heights in units (z).

   The walkers' lanes (LANES; CampusRoads in Walking.swift) run on the street: keep these clear of anything standing. */
(function () {
  const K = window.WorldKit, Pr = window.Props, G = window.Ground, Bd = window.Build, B = window.BlockyCast, P = K.P, T = K.T;
  const {GAME, MONO, f, REVIEWERS, blade, serverFront, assayOffice, headframe, sheave, oreCart, swimRounds, CLERK, tower, reviewOffice, inside, segD, lineD, soft, chain, hsh, GEMS, BX, jungleTree, logs, crate, seaRock, bush, oreHeap, pitProps, barrel, waterfall} = window.CampusParts;

  const NI = 118, NJ = 126, HOME = [0, 984, 1760];   // the map in tiles; HOME: the home framing's middle and width (art units)
  /* ---------- the plan, sketched in the home picture (px: 0..1700 x 0..1240) and laid on the tiles: a harbour village round
     a bay that opens to the south, one street along it, the lighthouse at its end, the mountain with the fall and the mine behind ---------- */
  const at = (x, y) => { const u = (x - 850) / 16, v = (y + 372) / 8; return [(u + v) / 2, (v - u) / 2]; };
  const toPx = (a, b) => [(a - b) * 16 + 850, (a + b) * 8 - 372];
  const COAST = [[600, 40], [690, 82], [790, 96], [870, 40], [960, -34], [1050, -20], [1080, 62], [1150, 122], [1230, 96], [1290, 22], [1400, -14], [1480, 40], [1500, 130], [1590, 176], [1700, 120], [1850, 150], [1900, 250], [1850, 340], [1700, 362], [1610, 430], [1660, 520], [1800, 556], [1890, 640], [1806, 736], [1748, 690], [1700, 744], [1640, 716], [1606, 780], [1560, 792], [1480, 836], [1452, 900], [1510, 960], [1548, 1040], [1480, 1090], [1440, 1158], [1330, 1180], [1250, 1222], [1140, 1186], [1060, 1120], [1000, 1080], [950, 1012], [1024, 950], [1100, 904], [1150, 868], [1110, 838],
    [1010, 812], [895, 742], [770, 690], [650, 660], [530, 690], [430, 730], [335, 778], [285, 850], [280, 925], [330, 985], [430, 1015], [540, 1060], [604, 1108], [566, 1166], [470, 1146], [404, 1184], [316, 1120], [236, 1146], [176, 1062], [96, 1068], [44, 984], [-60, 1010], [-150, 930], [-120, 850], [-250, 800], [-290, 720], [-170, 660], [-70, 590], [-190, 520], [-350, 490], [-400, 390], [-290, 330], [-190, 262], [-270, 180], [-150, 104], [-30, 142], [50, 214], [140, 176], [190, 84], [300, 30], [410, 40], [470, 124], [550, 110]];
  const LAGOON = [[1130, 800], [600, 600], [240, 760], [240, 940], [560, 1060], [640, 1130], [740, 1172], [850, 1185], [960, 1175], [1040, 1130], [1000, 1010], [1120, 900]];   // the sheltered water behind the reef
  const REEF = [[655, 1172], [730, 1196], [800, 1208], null, [930, 1212], [985, 1200], [1030, 1186]];
  /* where the walkers walk (Walking.swift, CampusRoads): the street in steps along i and j, and its ways off to the doors */
  const STREET = [[42.4, 82.6], [49.4, 82.6], [49.4, 73], [49.4, 66], [57, 66], [57, 62], [65, 62], [65, 57], [75.6, 57], [75.6, 58.6], [86, 58.6], [86, 62.6], [91.4, 62.6], [91.4, 80.4], [100, 80.4]];
  const SPITWAY = [[49.4, 82.6], [49.4, 96.4], [56.6, 96.4], [56.6, 103.6], [70, 103.6], [70, 106], [77.4, 106]];
  const WAYS = [[[66.5, 57], [66.5, 53.4]], [[85.5, 58.6], [85.5, 56.4]], [[49.4, 86.8], [61, 86.8]], [[57, 62], [57, 56.6]], [[57, 56.6], [47.6, 56.6]], [[62.3, 62], [62.3, 75.4]]];
  const LANES = [...chain(...STREET), ...chain(...SPITWAY), ...WAYS];
  const STREAM = [[45, 63.6], [48.6, 62.4], [52, 63], [53.2, 65], [53, 69], [54.4, 71.4], [55.4, 75]], POOL = [[42.3, 61.9, 3.5], [45.8, 63.6, 2.3], [39.6, 63.6, 1.9]];
  // the lighthouse: the tower's middle on the rock (z), the board on the cliff below it (its foot, zt), all it takes up
  const LH = {i0: 96.2, j0: 72, i1: 106.4, j1: 78.2, i: 100.2, j: 74.5, z: 46, zt: 10};
  const TRACK = [[47.8, 53.1], [47.8, 57.9], [62, 57.9], [62, 74]];   // the ore's way: rails from the mine to the pier's end
  const RO = {i0: 33.4, j0: 75.4, i1: 44, j1: 81}, AO = {i0: 52, j0: 50.6, i1: 57, j1: 53.4}, SR = {i0: 55, j0: 79.5, i1: 62, j1: 85.5};
  const PROVIDERS = {
    claude: {name: "CLAUDE", i: 62, j: 46, w: 8, d: 6, door: 66.5, board: "#e0603a", mark: "#b8603d",
      col: {wall: "#e8916b", trim: "#f6c8a8", frame: "#a0563a", lobby: "#d07c5a", lobbyGlass: "#ffe2b0", fac: "#3b2f3a", facFrame: "#251c25", sill: "#f6c8a8", roof: "#8a5a50", base: "#6a4a42"}},
    chatgpt: {name: "CHATGPT", i: 82, j: 50, w: 7, d: 5, door: 85.5, board: "#1f9a7a", mark: "#2f8f7a",
      col: {wall: "#4fc0a0", trim: "#aaf0dc", frame: "#2a8070", lobby: "#3fa088", lobbyGlass: "#e6fff4", fac: "#29363a", facFrame: "#182225", sill: "#aaf0dc", roof: "#3a6a64", base: "#2a5a50"}}
  };
  /* the mine: its portal's middle (i) in the rock face at j edge */
  const MINE = {portal: 47.8, edge: 53};
  const MINERS = [
    {role: "miner", skin: "#a86a44", hair: "#2b1d24", hairStyle: "buzz", top: "#3a6ab0", outfit: "overalls", under: "#d9d4cf", legs: "#3a6ab0", shoes: "#3a2a20", brows: "#1a1116", hat: "hardhat", hatColor: "#ff7a3a", hatTop: "#ffb48a", headlamp: true, beard: "#2b1d24", wide: 1.1},
    {role: "miner", skin: "#f2c4a0", hair: "#c9702a", hairStyle: "short", top: "#d9702a", outfit: "overalls", under: "#9aa3b4", legs: "#d9702a", shoes: "#3a2a20", brows: "#9a4a1a", hat: "hardhat", hatColor: "#ff7a3a", hatTop: "#ffb48a", headlamp: true}];
  // named, so the app asks the art engine for their frames as {name} (engine.js figure)

  function campus(svg, opts = {}) {
    const NIGHT = !!opts.night;
    Object.assign(B.CAST, {clerk: CLERK, minerA: MINERS[0], minerB: MINERS[1], reviewerA: REVIEWERS[0], reviewerB: REVIEWERS[1], reviewerC: REVIEWERS[2], reviewerD: REVIEWERS[3]});
    window.__NIGHT = NIGHT;
    try { return build(svg, opts, NIGHT); } finally { window.__NIGHT = false; }
  }

  function build(svg, opts, NIGHT) {
    const th = {grass: ["#a9c066", "#a3bb61"], grassDark: "#8aa851", flowers: ["#fff8ec", "#ff9ab0", "#fff8ec", "#ff8f7a"], walk: "#d4c9b6", joint: "#b8ac98", kerb: "#e6dac2", road: "#565a6e", line: "#f2e6c4",
      path: "#dfbd86", plaza: ["#e8d8bc", "#dccaa8"], edge: "#d9c08c", stone: "#9a8e80", yard: ["#c9bda6", "#c0b49c"], jungle: ["#1f5238", "#1b4a33"], bank: "#b59a68", clean: true, strata: [[-9999, "#524a46"]]};
    const W = new K.World(), m = G.map(NI, NJ);
    const SEA = NIGHT ? "#0e2a4a" : "#1d6fa3", N1 = (a, b, s) => (Math.sin(a * .31 * s + 1.7) + Math.sin(b * .37 * s + .6) + Math.sin((a + b) * .23 * s + 2.1) + Math.sin((a - b) * .29 * s)) / 4;
    const clamp = (v, a, b) => Math.max(a, Math.min(b, v)), sm = t => { t = clamp(t, 0, 1); return t * t * (3 - 2 * t); };
    const coastL = soft([...COAST, COAST[0]], 2), road = soft(STREET, 3), spit = soft(SPITWAY, 3), stream = soft(STREAM, 2);
    const X0 = -26, Y0 = -26, XN = NI + 52, YN = NJ + 52, land = new Uint8Array(XN * YN);
    const ISLETS = [[...at(-430, 870), 2.8], [...at(1960, 860), 2.2]];
    for (let i = X0; i < X0 + XN; i++) for (let j = Y0; j < Y0 + YN; j++) {
      const [x, y] = toPx(i + .5, j + .5), g = (a, b, s) => (hsh(Math.floor(a / s) + 50, Math.floor(b / s) + 90) % 100) / 100 - .5, wx = N1(i, j, 2.1) * 26 + g(i, j, 3) * 34 + g(i + 1, j + 2, 5) * 22, wy = N1(j + 9, i, 2.3) * 15 + g(i, j, 3) * 18;
      if (inside(x + wx, y + wy, coastL) || ISLETS.some(([a, b, r]) => Math.hypot(i + .5 - a, j + .5 - b) < r + N1(i, j, 3) * .6)) land[(i - X0) * YN + j - Y0] = 1;
    }
    const raw = (i, j) => i >= X0 && j >= Y0 && i < X0 + XN && j < Y0 + YN && land[(i - X0) * YN + j - Y0] === 1;
    for (let q = 0; q < 2; q++) for (let i = X0; i < X0 + XN; i++) for (let j = Y0; j < Y0 + YN; j++) { const n = [[1, 0], [-1, 0], [0, 1], [0, -1]].filter(([a, b]) => raw(i + a, j + b)).length, k = (i - X0) * YN + j - Y0; if (land[k] && n < 2) land[k] = 0; else if (!land[k] && n > 2) land[k] = 1; }
    const isLand = raw;
    const rim = []; for (let i = X0; i < X0 + XN; i++) for (let j = Y0; j < Y0 + YN; j++) if (isLand(i, j) && (!isLand(i + 1, j) || !isLand(i - 1, j) || !isLand(i, j + 1) || !isLand(i, j - 1))) rim.push([i, j]);
    const coast = new Float32Array(XN * YN); for (let i = X0; i < X0 + XN; i++) for (let j = Y0; j < Y0 + YN; j++) { let d = 1e9; for (const [a, b] of rim) { const q = (a - i) * (a - i) + (b - j) * (b - j); if (q < d) d = q; } coast[(i - X0) * YN + j - Y0] = Math.sqrt(d); }
    const dc = (i, j) => coast[(clamp(i, X0, X0 + XN - 1) - X0) * YN + clamp(j, Y0, Y0 + YN - 1) - Y0];

    /* ---------- the mountain: one steep peak with ridges and a lower shoulder; the river leaves it by a cleft, falls on a
       ledge, turns there and falls again into the pool; to the right it comes down in ledges to the one over the mine ---------- */
    const LEV = [0, 14, 34, 57, 80, 102, 124, 145, 164, 182, 199, 215, 230, 244, 257, 270], PK = [37, 45.6];
    const RIVER = [[39, 52.5], [39.6, 54.4], [41.6, 56], [42.6, 58.6]], CLEFT = {i0: 38, i1: 40, j0: 49, j1: 52, z: 138}, LEDGE = 84;
    const lev = e => LEV.filter(l => l <= e).pop() || 0;
    const mountain = (i, j) => {
      const a = i + .5, b = j + .5, dx = a - PK[0], dy = b - PK[1], an = Math.atan2(dy, dx), ridge = 1 + .15 * Math.sin(3 * an + .9) + .1 * Math.sin(5 * an + 2.3), w = N1(a, b, 1.9) * 1.6 + ((hsh(i >> 1, j >> 1) % 9) - 4) * .16;
      if (j >= 59 && i > 35 || (i >= 46 && j >= 53) || (i >= 44 && j >= 57) || (i >= 51 && j > 48)) return 0;
      const q = Math.hypot(dx * .96, dy) / ridge + w;
      let e = 296 * Math.pow(Math.max(0, 1 - q / 18.5), 1.66);
      e = Math.max(e, 168 * Math.pow(Math.max(0, 1 - (Math.hypot(a - 30, b - 41) + w) / 12), 1.2), 70 * Math.pow(Math.max(0, 1 - (Math.hypot(a - 53, b - 34) + w) / 13), .8), 62 * Math.pow(Math.max(0, 1 - (Math.hypot(a - 14, b - 56) + w) / 13), .8));
      e *= clamp((dc(i, j) + 1) / 6.5, 0, 1);   // no wall straight up from the beach
      const inR = (i0, j0, i1, j1) => i >= i0 && i < i1 && j >= j0 && j < j1;
      // the cleft's two walls, higher on the left; behind it the rock goes on up
      if (inR(35, 47, 38, 52)) return Math.max(lev(e), j < 50 ? 182 : j < 51 ? 164 : 145);
      if (inR(38, 47, 40, 49)) return Math.max(lev(e), 182);
      if (inR(40, 47, 42, 52)) return i < 41 ? (j < 51 ? 164 : 145) : j < 50 ? 145 : 110;
      // the ledge the water turns on: low rims of different heights, stepping down on both sides
      if (inR(37, 52, 45, 59)) { const r = lineD(a, b, RIVER); return i === 37 ? (j < 55 ? 102 : j < 57 ? 80 : 57) : i < 40 && j > 56 ? (i < 39 ? 34 : 57) : i === 44 ? (j < 54 ? 80 : j < 57 ? 57 : 34) : LEDGE + (r > 1.9 ? 9 : 5) + (hsh(i, j) % 3) * 2; }
      if (inR(35, 52, 37, 59)) return j < 54 ? 80 : j < 56 ? 57 : j < 58 ? 34 : 14;
      if (inR(42, 46, 45, 52)) return i < 43 ? 102 : i < 44 ? 80 : j < 49 ? 80 : 57;
      if (inR(45, 47, 50, 53)) return 57;
      if (inR(50, 47, 52, 53)) return i < 51 ? (j < 51 ? 34 : 14) : 14;
      return Math.min(lev(e), i > 43 && j > 44 ? 102 : 999);
    };
    /* ---------- open ground: the sand round the bay, the street, a patch before each house; the jungle takes all the rest ---------- */
    const PADS = [[66, 51.5, 6.4], [71, 55, 4], [86, 55.5, 5.6], [38.6, 78.6, 7.4], [46, 80, 5], [50.5, 56.5, 5], [56, 55, 5], [43.6, 63.4, 6.4], [80, 60, 4.5], [92, 67, 4.4], [59.6, 56.4, 3.4]];
    const openAt = (i, j) => { const a = i + .5, b = j + .5, w = N1(a, b, 2.6) * 1.5; return PADS.some(([p, q, r]) => Math.hypot(a - p, b - q) + w < r) || lineD(a, b, road) + w < 3.6 || lineD(a, b, spit) + w < 3; };
    const bayD = (i, j) => { const [x, y] = toPx(i, j); return x > 230 && x < 1230 && y > 600; };
    const beachW = (i, j) => { const [x, y] = toPx(i, j); if (y < 420) return .9 + N1(i, j, 2) * .8; return (bayD(i, j) ? 4.6 : x < 230 ? 3.6 : 2.8) + N1(i, j, 1.7) * 1.7; };
    /* the headland: bare rock up from the sea on all sides, a high flat top for the tower, a terrace before it where the board is read */
    const inHead = (i, j, x, y) => Math.pow(Math.abs((x - 1262) / 270), 2.4) + Math.pow(Math.abs((y - 1052) / 178), 2.4) + N1(i, j, 2.4) * .22 < 1;
    const headZ = (i, j, d) => {
      const n = hsh(i >> 1, (j + (i >> 1)) >> 1) % 5;
      if (i >= 96 && i < 108 && j >= 71 && j < 78) return 46;
      if (i >= 90 && i < 107 && j >= 78 && j < 83) return 10;
      if (i < 96 && j < 80) return i < 93 ? (j > 69 ? (d < 1.3 ? 3 : 5) : null) : i < 94 ? 10 : i < 95 ? 15 : j > 72 ? 25 : 17;
      const pd = Math.hypot(Math.max(96 - i, 0, i - 107), Math.max(71 - j, 0, j - 77)), qd = j >= 78 && i < 108 ? Math.hypot(Math.max(90 - i, 0, i - 106), Math.max(j - 82, 0)) : 99;
      return Math.max(3, d < 1.3 ? 3 : Math.min(qd < 99 ? 11 - qd * 1.9 : 99, j < 78 || i >= 107 ? 46 - pd * 7.4 - Math.max(0, N1(i, j, 2.8)) * 14 : 99) + (n - 2) * 2.4);
    };
    m.each((i, j) => {
      if (!isLand(i, j)) return;
      const d = dc(i, j), bw = beachW(i, j), [x, y] = toPx(i + .5, j + .5), islet = ISLETS.some(([p, q, z]) => Math.hypot(i - p, j - q) < z + 2), hm = mountain(i, j);
      if (hm > 0) { const rim = Math.min(mountain(i + 1, j), mountain(i, j + 1)) < hm - 8, g = N1(i, j, 1.6) + (hsh(i, j) % 10) / 40 - hm / 330, green = hm < 160 && g > (hm > 120 ? .1 : rim ? .02 : -.42);
        m.set(i, j, "rock", {h: 1 + hm, c: green ? ["#7fa552", "#789f4e", "#86aa56"][hsh(i, j) % 3] : hm >= 199 ? ["#d9d0c4", "#e0d8cc", "#d0c6b9"][hsh(i, j) % 3] : hm >= 145 ? ["#c3b8aa", "#cabfb1", "#b9ae9f"][hsh(i, j) % 3] : ["#b0a597", "#b8ad9f"][hsh(j, i) % 2], side: ["#a89c8e", "#b0a496", "#a09486"][hsh(i >> 1, j >> 1) % 3], moss: green ? "#6b9447" : null, bare: true, bands: true}); }
      else if ((inHead(i, j, x, y) || (j > 69 && x > 940 && x < 1600 && y > 868) || (x > 1390 && x < 1640 && y > 838 && j > 60)) && headZ(i, j, d) != null) { const z = headZ(i, j, d), top = z === 46, ter = z === 10 && j >= 78, green = top ? hsh(i, j) % 7 > 0 : (ter ? N1(i, j, 2.2) > .12 && j > 80 : z > 4 && N1(i, j, 2.6) > -.02); m.set(i, j, "rock", {h: z, c: green ? ["#9fb765", "#a8be6c", "#96af5e"][hsh(i, j) % 3] : ["#a59a90", "#978c83", "#aea398"][hsh(j, i) % 3], side: ["#8f847a", "#978b80", "#877c73"][hsh(i >> 1, j >> 1) % 3], moss: green ? "#7f9a4c" : null, bare: true, bands: true, base: -2.6}); }
      else if (d < bw || islet) { const wet = d < 1.5; m.set(i, j, "sand", {h: wet ? -.6 : d < bw - 2 ? .4 : 1.2, c: wet ? "#dcc391" : hsh(i, j) % 6 ? "#f5e4b8" : "#f1deae", base: -2.6, edge: "#c9ad78", lip: "#dcc391", side: "#e4d09f"}); }
      else if (openAt(i, j)) { const e = N1(i, j, 2.2) + (hsh(i, j) % 10) / 30; m.set(i, j, "sand", e > .28 ? {h: 1.8, c: ["#a9c066", "#b3c86f"][hsh(i, j) % 2], side: "#cdb684"} : {h: 1.8, c: hsh(i, j) % 6 ? "#ecd8a6" : "#e6d09c", side: "#d9c492"}); }
      else m.set(i, j, "jungle", {h: 2});
    });
    // flat ground under each house, the packed street, the stream
    const flat = (i0, j0, i1, j1, z = 1.8) => { for (let i = Math.floor(i0); i < i1; i++) for (let j = Math.floor(j0); j < j1; j++) { const t = m.get(i, j); if (t === "void") continue; if (t === "jungle" || t === "rock") m.set(i, j, "sand", null), m.meta[i][j] = {c: "#e6d09c", side: "#d9c492"}; m.meta[i][j].h = z; } };
    for (const S of Object.values(PROVIDERS)) flat(S.i, S.j, S.i + S.w, S.j + S.d + 1);
    flat(RO.i0 - .5, RO.j0 - .5, RO.i1 + .5, RO.j1 + 1); flat(51, 50, 58, 55);
    m.each((i, j, t, mt) => { if (t === "void" || (t === "rock" && !(mt.h === 10 && j >= 78) && !(i > 88 && i < 94 && j > 65))) return; const a = i + .5, b = j + .5, d = Math.min(lineD(a, b, road), lineD(a, b, STREET) + .5), e = Math.min(lineD(a, b, spit), lineD(a, b, SPITWAY) + .3, ...WAYS.map(w => segD(a, b, ...w) + .1));
      if (t === "rock" && !(mt.h === 10 && b < 82) && !(i < 94 && j < 82)) return;
      if ((i >= 51 && i < 64 && j > 84 && j < 89) || (i > 59 && i < 64 && j >= 66 && j < 78)) return;   // (a deck lies there)
      if (d < 1.42 || e < 1.02) { m.set(i, j, "path", {h: t === "rock" ? 10 : 1.4, c: ["#c98768", "#c48162", "#ce8e6e"][hsh(i, j) % 3], side: "#b67757", bare: true}); m.meta[i][j].base = -2.6; m.meta[i][j].moss = null; } });
    // the way up to the terrace, and the rock steps from there to the tower's door
    m.each((i, j, t) => { if (t === "path" && i >= 89 && i < 94 && j >= 66 && j < 79) m.meta[i][j].h = +clamp(1.4 + (j + .5 - 67) * .86, 1.4, 10).toFixed(2); });
    for (let j = 78; j < 82; j++) for (const i of [105, 106]) if (isLand(i, j)) { m.set(i, j, "rock"); m.meta[i][j] = {h: [37, 28, 19, 10][j - 78], c: "#c6b9a8", side: "#8f847a", bare: true, bands: true, base: -2.6}; }
    // the river: the pool under the fall, the stream; its last tiles run out over the sand at the lagoon's level
    m.each((i, j, t, mt) => { if (t === "void" || (t === "rock" && mt.h > 20)) return; const a = i + .5, b = j + .5; if (lineD(a, b, stream) < 1.2 + N1(i, j, 3) * .5 || (j > 58 && POOL.some(([p, q, z]) => Math.hypot(a - p, (b - q) * 1.15) < z + N1(i, j, 3) * .7)) || (j >= 59 && j < 62 && i > 39 && i < 45)) { m.set(i, j, "water"); m.meta[i][j] = {base: -6}; } });
    m.each((i, j, t, mt) => { if (t === "rock" && j > 60) { mt.edge = "#6f655f"; mt.lip = "#857b73"; } });   // (bare rock down to the water, no rim of sand)
    const FALL = {i0: 41, i1: 44, j: 59, z: LEDGE + .6}, FALL2 = {i0: CLEFT.i0, i1: CLEFT.i1, j: CLEFT.j1, z: CLEFT.z + .6};
    for (let j = CLEFT.j0; j < CLEFT.j1; j++) for (let i = CLEFT.i0; i < CLEFT.i1; i++) { m.set(i, j, "water"); m.meta[i][j] = {h: CLEFT.z - 1, side: "#877c72", bands: true, hi: 2}; }
    for (let j = 52; j < 59; j++) for (let i = 38; i < 44; i++) if (lineD(i + .5, j + .5, RIVER) < 1.15 || (j > 56 && i > 40)) { m.set(i, j, "water"); m.meta[i][j] = {h: LEDGE - 1, side: "#877c72", bands: true, hi: 1}; }
    // where the street meets the sand: a line of pale stones
    m.each((i, j, t, mt) => { if (t !== "path") return; const o = (a, b) => { const q = m.get(i + a, j + b); return q !== "path" && q !== "water"; }, c = "#fff0d8", w = .2; mt.deco = [[-1, 0, [i, j, i + w, j + 1]], [1, 0, [i + 1 - w, j, i + 1, j + 1]], [0, -1, [i, j, i + 1, j + w]], [0, 1, [i, j + 1 - w, i + 1, j + 1]]].filter(q => o(q[0], q[1])).map(q => [...q[2], c]); if (hsh(i, j) % 3 === 0) mt.deco.push([i + .3, j + .4, i + .46, j + .5, "#dba183"]); });
    // specks of jungle or grass left over inside the village: gone
    { const seen = new Set(); m.each((i, j, t) => { if (t !== "jungle" || seen.has(i * 999 + j)) return; const q = [[i, j]], c = []; seen.add(i * 999 + j); while (q.length) { const [a, b] = q.pop(); c.push([a, b]); for (const [x, y] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) { const k = (a + x) * 999 + b + y; if (m.get(a + x, b + y) === "jungle" && !seen.has(k)) { seen.add(k); q.push([a + x, b + y]); } } } if (c.length < 26) for (const [a, b] of c) { m.set(a, b, "sand"); m.meta[a][b] = {h: 1.8, c: "#a9c066", side: "#cdb684"}; } }); }
    const isJ = (i, j) => m.get(i, j) === "jungle", OPEN = ["sand", "path", "water"];
    const PZ = 9, SPAN = new Map();   // decks over the water: how high you walk there
    const span = (i0, j0, i1, j1, z) => { for (let a = Math.floor(i0); a < i1; a++) for (let b = Math.floor(j0); b < j1; b++) SPAN.set(a + "," + b, z); };

    /* ---------- the jungle: one thick mass of crowns, up to the backs of the houses; it lies in low hills ---------- */
    const open = []; m.each((i, j, t) => { if (OPEN.includes(t) && [[1, 0], [-1, 0], [0, 1], [0, -1]].some(([a, b]) => isJ(i + a, j + b))) open.push([i, j]); });
    const deep = (a, b) => { let d = 1e9; for (const [i, j] of open) { const q = (a - i - .5) * (a - i - .5) + (b - j - .5) * (b - j - .5); if (q < d) d = q; } return Math.sqrt(d); };
    const dO = new Map(); m.each((i, j, t, mt) => { if (t !== "jungle") return; const d = deep(i + .5, j + .5); dO.set(i + "," + j, d); const e = Math.round(34 * sm((d - 5) / 9) * clamp(.55 + N1(i, j, 1.2) * .9, 0, 1) / 5) * 5; mt.h = 2 + e; mt.side = "#2f4a33"; if (d < 1.7) mt.c = ["#4d8a42", "#468240"][hsh(i, j) % 2]; });
    const HOUSES = [...Object.values(PROVIDERS).map(S => [S.i, S.j, S.i + S.w, S.j + S.d]), [RO.i0, RO.j0, RO.i1, RO.j1], [AO.i0, AO.j0, AO.i1, AO.j1], [SR.i0, SR.j0, SR.i1, SR.j1], [LH.i0, LH.j0, LH.i1, LH.j1]];
    const offH = (a, b) => Math.min(...HOUSES.map(([p, q, r, s]) => Math.hypot(Math.max(p - a, 0, a - r), Math.max(q - b, 0, b - s))));
    // how high something may grow here without reaching over a tower's lowest blade sign (its picture: from x to x + 88, its lower
    // edge falling to y; the longest name a sign can hold)
    const BLADES = [[296, 951, 70, 46], [552, 1127, 89, 50]], bladeTop = (a, b, r) => { const x = (a - b) * 16, y = (a + b - 2 * r) * 8; let h = 999; for (const [x0, y1, i1, j0] of BLADES) if (a > i1 - 1 && b > j0 && x + r * 32 > x0 && x - r * 32 < x0 + 88) h = Math.min(h, (y - y1 + Math.max(0, x0 + 88 - x - r * 32) / 2) / 1.08 - 3); return h; };
    // is there open ground right behind it (up in the picture)? then it is a thing in front, sorted with the people
    const inFront = (a, b) => { for (let t = 1; t < 7; t++) for (const [p, q] of [[0, 0], [1, 0], [0, 1]]) if (OPEN.includes(m.get(Math.floor(a - t + p), Math.floor(b - t + q)))) return true; return false; };
    // a tree before a house (seen from the front, and near enough to reach over its picture) is painted after that house
    const before = (a, b, r, H) => { let k = 0; for (const [p, q, x, y] of HOUSES) if ((a > x || b > y) && a > p && b > q && a - r - (b + r) < x - q && a + r - (b - r) > p - y && (a + b - x - y) * 8 < H * 1.08 + 20) k = Math.max(k, x + y + .75); return k; };
    const rt = Pr.rnd("trees"), trees = [], GREEN = ["#2b8549", "#247a45", "#37974f", "#1f6e45", "#45a34e", "#2a8a60", "#58ad4c"];
    for (let gi = 0; gi < NI; gi += 1.55) for (let gj = 0; gj < NJ; gj += 1.55) {
      const a = gi + .1 + rt() * 1.35, b = gj + .1 + rt() * 1.35, t = m.get(Math.floor(a), Math.floor(b)), u = rt(), v = rt();
      if (t !== "jungle") continue;
      const d = dO.get(Math.floor(a) + "," + Math.floor(b)), sea1 = dc(a, b), h1 = offH(a, b); if (d < .75 || h1 < 1.25) continue;
      const front = inFront(a, b) || before(a, b, 1.7, 80) > 0, n = N1(a, b, 1.3), big = u < .12 && d > 3.5 && h1 > 2.4;
      let H = 34 + n * 16 + v * 26 + (big ? 28 : 0), r = 1 + v * .62 + (big ? .5 : 0);
      if (front) { H = Math.min(H, 12 + d * 7); if (d < 4) r = Math.min(r, .95 + v * .3); }
      if (sea1 < 5) H = Math.min(H, 12 + sea1 * 8);
      if (h1 < 2.4) r = Math.min(r, .9);
      const cap = bladeTop(a, b, r); H = Math.min(H, cap / 1.85);
      // where only low things fit: ferns and round bushes of their own size, no trees cut short
      if (H < 20) { const L = Math.min(bladeTop(a, b, .7), 11 + v * 6); if (u < .85 && L > 6) trees.push({a, b, front, low: true, fern: u < .5 || L < 10, H: L, r: .4 + v * .22, c: GREEN[Math.floor(v * 7)]}); continue; }
      r = Math.min(r, .55 + H / 42);
      const c = GREEN[Math.floor(clamp((N1(a + 40, b, 2) + 1) / 2 * .6 + u * .45, 0, .999) * GREEN.length)];
      const isP = bladeTop(a, b, 1.8) > 60 && !(front && d < 3) && h1 > 2.6 && (d < 3 ? u > .72 : u > .93);
      if (isP) trees.push({a: a + .1, b: b - .3, H: 11, r: .7, c, front, low: true});   // undergrowth at a palm's foot
      trees.push({a, b, H, r, c, front, rim: d < 2.6, palm: isP, bloom: u > .4 && u < .43});
    }
    // the mountain's ledges carry shrubs and small trees; none where the fall, the shaft and the portal are
    m.each((i, j, t, mt) => { const u = rt(), v = rt(), w = rt(); if (t !== "rock" || mt.h > 150 || mt.h < 12 || j > 70 || mt.hi || (i > 88 && i < 102)) return; const free = (i > 36 && i < 52 && j > 43); if (free ? !(mt.moss && u < .1 && !(i >= 39 && i < 52)) : u > (mt.moss ? (mt.h > 90 ? .14 : .24) : .03)) return;
      const fr = i > 36 && j > 50; trees.push({a: i + .5, b: j + .5, low: free || v < .35, fern: w < .4, H: free || v < .35 ? 9 + w * 5 : 20 + v * 14, r: free || v < .35 ? .4 + w * .2 : .6 + w * .4, c: GREEN[Math.floor(v * 6)], front: false, rim: true, palm: false}); });
    // a few palms on the far beaches and the islets, seen from the village as a fringe
    m.each((i, j, t) => { if (t !== "sand") return; const u = rt(), v = rt(), w = rt(), [x, y] = toPx(i, j), d = dc(i, j), islet = ISLETS.some(([p, q, z]) => Math.hypot(i - p, j - q) < z); if (islet ? d >= 1 && u < .4 : (y < 330 && d > 1 && u < .2) || (x < 60 && y > 640 && d > 2 && u < .13) || (x > 1600 && y > 560 && d > 1.4 && u < .2)) trees.push({a: i + .2 + v * .6, b: j + .2 + w * .6, front: y > 560, palm: true, H: 0, r: 1, beach: true}); });
    trees.sort((p, q) => (p.a + p.b) - (q.a + q.b));
    const zOf = (a, b) => { const q = m.meta[Math.floor(a)][Math.floor(b)]; return q.h != null ? q.h : 1; };
    // in front: bunches of trees, two diagonals deep and a dozen tiles wide, each its own sprite
    const byDiag = [], bunches = new Map();
    for (const q of trees) {
      const s = q.front ? Math.max(q.a + q.b, before(q.a, q.b, 1.7, 80)) : q.a + q.b, key = Math.floor(s / 2) + "," + Math.floor((q.a - q.b + 200) / 14);
      const ops = q.front ? (bunches.get(key) || bunches.set(key, []).get(key)) : (byDiag[Math.floor(s) + 3] = byDiag[Math.floor(s) + 3] || []);
      if (q.low) (q.fern ? fern : bush)(ops, q.a, q.b, zOf(q.a, q.b), q, rt); else if (q.palm) palm(ops, q.a, q.b, zOf(q.a, q.b), (q.beach ? 40 : 36 + q.H * .6) + rt() * 16, rt); else jungleTree(ops, q, zOf(q.a, q.b), rt);
    }

    /* the stream lies in the ground (painted with it, row by row): river blue at the pool, over its last tiles the lagoon's own
       turquoise, at the lagoon's level, so there is no edge where they meet */
    const mix = (p, q, t) => { const n = c => c[0] === "#" ? [1, 3, 5].map(k => parseInt(c.slice(k, k + 2), 16)) : c.match(/[\d.]+/g).slice(0, 3).map(Number), A = n(p), B = n(q); return "#" + A.map((v, k) => Math.round(v + (B[k] - v) * t).toString(16).padStart(2, "0")).join(""); };
    const rs = Pr.rnd("stream"), brook = [], isBrook = (i, j) => m.get(i, j) === "water", C0 = K.lit("#4aa9cf", [0, 0, 1]), CL = NIGHT ? "#2f7f96" : "#8fe6d8";
    m.each((i, j) => { if (!isBrook(i, j)) return; const hi = m.meta[i][j].hi, zw = hi === 2 ? FALL2.z : hi ? FALL.z : -2.45, t = hi || i < 49 ? 0 : clamp((j + (i - 53) * .4 - 67.6) / 4.6, 0, 1), c = mix(C0, CL, sm(t)), l = []; if (rs() < .55) { const a = i + rs() * .6, b = j + rs() * .8; l.push(["p", [P(a, b, zw), P(a + .34, b, zw), P(a + .34, b + .07, zw), P(a, b + .07, zw)].flat(), NIGHT ? "#6aa8d0" : "#e4f8ff", .6, 0]); }
      (brook[i + j] = brook[i + j] || []).push(["p", [P(i, j, zw), P(i + 1, j, zw), P(i + 1, j + 1, zw), P(i, j + 1, zw)].flat(), c, null, .5], ...l); if (!hi) m.meta[i][j] = {h: -2.5, base: -2.6, c: "#8fd0d0", bare: true, edge: "#8fd0d0", lip: "#8fd0d0"}; });
    // the dark mouth of the cleft the river comes out of
    const mouth = [["p", [P(CLEFT.i0, CLEFT.j0, CLEFT.z), P(CLEFT.i1, CLEFT.j0, CLEFT.z), P(CLEFT.i1 - .1, CLEFT.j0, CLEFT.z + 17), P(CLEFT.i1 - .7, CLEFT.j0, CLEFT.z + 27), P(CLEFT.i0 + .5, CLEFT.j0, CLEFT.z + 24), P(CLEFT.i0 + .15, CLEFT.j0, CLEFT.z + 12)].flat(), NIGHT ? "#15131f" : "#3a3540", null, 0]];
    G.terrain(W, m, th, {after: d => { for (const q of brook[d] || []) W.base.push(q); if (d === CLEFT.i1 - 1 + CLEFT.j0 - 1) W.base.push(...mouth); for (const q of byDiag[d] || []) W.base.push(q); }});
    for (const q of byDiag.slice(NI + NJ).flat()) if (q) W.base.push(q);
    /* ---------- the sea: flat, in steps from the surf to the deep; the app paints the rest of its window in the same blue ---------- */
    sea(W, {X0, Y0, XN, YN, isLand, dc, N1, SEA, NIGHT, at, toPx, inside, lineD, LAGOON, REEF});
    const h = (i, j) => { const q = SPAN.get(Math.floor(i) + "," + Math.floor(j)); return q != null ? q : W.h(i, j); };
    const kind = (i, j) => m.get(Math.floor(i), Math.floor(j));
    const objs = [];
    const obj = (fn, o = {}) => {
      const sub = new K.World(), ret = fn(sub);
      if (!sub.items.length) { W.adopt(sub); return ret; }
      const it = K.World.merge(sub);
      it.id = o.id || null; it.alpha = o.alpha; it.layer = o.layer || 0; it.open = o.open; it.solid = o.solid;
      objs.push(it); W.adopt(sub);
      return ret;
    };
    const npcs = [], spots = [], critters = [];
    const npc = (role, seed, pose, view, i, j, z, mood) => { npcs.push({role, seed: String(seed), pose, view, i, j, z, mood: mood || "calm"}); spot(pose, i, j, z, view); };
    const spot = (act, i, j, z, view, ai = i, aj = j) => { if (!spots.some(s => Math.hypot(s.i - i, s.j - j) < .3)) spots.push({act, i, j, z, view, ai, aj}); };

    /* ---------- the two towers, on the street behind the beach ---------- */
    const storeys = [], towers = [], labels = [], topParts = [], footprints = {}, streams = {}, grounds = {};
    const tp = (id, markup) => topParts.push({id, markup});
    for (const prov of ["claude", "chatgpt"]) {
      const S = PROVIDERS[prov], list = opts[prov] || [], z = 1.8;
      const H = list.length <= 6 ? 40 : Math.max(30, 40 - (list.length - 6) * 2.5);
      const t = obj(w => tower(w, prov, S, list, z, H, NIGHT), {id: "building:" + prov});
      grounds["building:" + prov] = 1.8; footprints["building:" + prov] = [S.i - .3, S.j - .3, S.i + S.w + .3, S.j + S.d + .3];
      t.storeys.forEach((s, k) => storeys.push({building: prov, index: k, kind: list[k].kind || "project", faces: s.faces, windows: s.windows, mount: s.mount}));
      towers.push({building: prov, antenna: t.antenna, chimney: t.chimney, empty: list.length === 0});
      t.blades.forEach((bl, k) => { tp(`plaque:${prov}:${k}`, bl.markup); tp(`plaquenum:${prov}:${k}`, bl.num); labels.push({building: prov, rect: bl.rect}); });
      streams[prov] = [[S.door, S.j + S.d + .6], ...(prov === "claude" ? [[66.5, 57]] : [[85.5, 58.6], [75.6, 58.6], [75.6, 57]]), [65, 57], [65, 62], [57, 62], [57, 66], [49.4, 66], [49.4, 87], [58.6, 87], [58.6, SR.j1 + .3]];
    }

    /* ---------- the Server room: on posts in the lagoon that cools it, at the end of its boardwalk ---------- */
    const wood = Pr.rnd("wood"), PLANK = ["#b98a5c", "#a97c50", "#c49666"], decks = new K.World();
    // a deck's planks lie across it; posts under its front edges
    const deck = (i0, j0, i1, j1, z, ax, zs = () => z) => {
      for (let a = i0 + .25; a < i1; a += 2.4) if (ax !== "i" || zs(a) >= z) decks.box(a, j1 - .4, -9, a + .3, j1 - .1, z - 2, "#6a4a30"); for (let b = j0 + .25; b < j1; b += 2.4) if (ax !== "j" || zs(b) >= z) decks.box(i1 - .4, b, -9, i1 - .1, b + .3, z - 2, "#6a4a30");
      if (ax === "j") for (let b = j0; b < j1 - .01; b += .5) { const q = zs(b + .25); decks.box(i0, b + .02, q - 2, i1, b + .48, q, PLANK[Math.floor(wood() * 3)]); }
      else for (let a = i0; a < i1 - .01; a += .5) { const q = zs(a + .25); decks.box(a + .02, j0, q - 2, a + .48, j1, q, PLANK[Math.floor(wood() * 3)]); }
      span(i0, j0, i1, j1, z);
    };
    const flush = () => { W.base.push(...K.World.merge(decks).ops); decks.items.length = 0; };
    const si0 = SR.i0, sj0 = SR.j0, si1 = SR.i1, sj1 = SR.j1, zs = PZ, nR = 6, racksIn = (opts.racks || []).slice(0, 6), rackGeo = [];
    deck(54, 79, 64, 86, PZ, "i"); flush(); deck(51, 86, 64, 88, PZ, "i", a => Math.min(PZ, 2 + (a - 51) * 2.6)); flush();
    for (let a = 51; a < 54; a++) for (let b = 86; b < 88; b++) SPAN.set(a + "," + b, Math.min(PZ, 2 + (a - 50.5) * 2.6));
    for (let k = 0; k < nR; k++) { const a = si0 + .85 + k * .9; rackGeo.push({i0: a, i1: a + .7, j0: sj1 - 1.6, j1: sj1 - .55, z0: zs + 1.2, z1: zs + 32}); }
    obj(w => serverRoom(w, {zs, si0, sj0, si1, sj1, racks: racksIn, rackGeo, NIGHT}), {id: "building:engine"});
    obj(w => serverFront(w, {zs, si0, sj0, si1, sj1}), {id: "engine:front"});
    grounds["building:engine"] = PZ; footprints["building:engine"] = [si0 - .1, sj0 - .1, si1 + .6, sj1 + .2];
    const racks = [], rackPanels = [], rackSpots = rackGeo.map(g => ({i: (g.i0 + g.i1) / 2, j: sj1 - .24, z: zs + 1.2, i0: g.i0, i1: g.i1, front: g.j1, z0: g.z0}));
    rackGeo.forEach((g, c) => {
      const q = (a0, a1, z0, z1) => [P(a0, g.j1, z0), P(a1, g.j1, z0), P(a1, g.j1, z1), P(a0, g.j1, z1)];
      racks.push({c, r: 1, pts: q(g.i0 + .06, g.i1 - .06, g.z0 + 25.2, g.z0 + 26.4)}); racks.push({c, r: 0, pts: q(g.i1 - .16, g.i1 - .08, g.z0 + 4, g.z0 + 20)});
      rackPanels.push({pts: q(g.i0, g.i1, g.z0, g.z1), box: [g.i0, g.i1, g.j1, g.z0, g.z1]});
    });
    const lamp = {i0: si0 + .51, j0: sj1 + .29, z0: zs + 36.2, i1: si0 + .79, j1: sj1 + .57, z1: zs + 39.2};
    const beacon = {pts: [P(lamp.i0, lamp.j0, lamp.z1), P(lamp.i1, lamp.j0, lamp.z1), P(lamp.i1, lamp.j0, lamp.z0), P(lamp.i1, lamp.j1, lamp.z0), P(lamp.i0, lamp.j1, lamp.z0), P(lamp.i0, lamp.j1, lamp.z1)], at: P((lamp.i0 + lamp.i1) / 2, lamp.j1, (lamp.z0 + lamp.z1) / 2)};
    // the cooling: two pipes from its side wall down into the lagoon
    for (const [k, b] of [[0, 84.1], [1, 84.8]]) obj(w => { w.box(si1 + .2, b - .14, zs + 7, 64.3, b + .14, zs + 10, "#8a8fa8"); w.box(64.3, b - .17, -2.6, 64.64, b + .17, zs + 10.6, "#a2a7bd", {deco: {right: [[b - .17, zs + 2, b + .17, zs + 3, "#6a6f88"]], front: [[64.3, zs + 2, 64.64, zs + 3, "#6a6f88"]]}}); }, {id: "pipe:" + k});

    /* ---------- the mountain's work: the portal in its foot, the shaft tower on the ledge above, the assay office beside it ---------- */
    const mineIn = opts.mine || {}, digging = !!mineIn.digging, lessons = Math.max(0, Math.min(12, mineIn.lessons | 0)), mine = {}, hits = {};
    { const z = 1.8, O = {...AO, z};
      obj(w => assayOffice(w, O, lessons, NIGHT), {id: "building:office"}); obj(w => officeFront(w, O, NIGHT), {id: "office:front"});
      grounds["building:office"] = z; footprints["building:office"] = [O.i0 - .1, O.j0 - .1, O.i1 + .1, O.j1 + .4];
      mine.clerk = {i: O.i0 + 2.9, j: O.j1 - .78, z: z + 6, view: "SW", pose: "typeB", cast: CLERK, name: "clerk"};
      const F = {i0: 47, j0: 48, i1: 48.8, j1: 49.8, z: 58};
      const top = obj(w => headframe(w, F), {id: "building:mine"});
      for (let k = 0; k < 4; k++) obj(w => sheave(w, F, k / 4 * Math.PI / 4), {id: k ? "mine:wheel:" + k : "mine:wheel"});
      const pi = MINE.portal, pj = MINE.edge;
      grounds["building:mine"] = z; footprints["building:mine"] = [pi - 1.4, pj, pi + 1.4, pj + 1];
      cartTrack(W.base, soft(TRACK, 3), () => 1.85, 0, 66);
      obj(w => minePortal(w, pi, pj, z, digging, NIGHT), {id: "mine:portal"});
      obj(w => oreCart(w, pi, pj + 2.4, z), {id: "mine:cart"});
      mine.wheel = P((F.i0 + F.i1) / 2, (F.j0 + F.j1) / 2 + .04, F.z + top.wheelZ);
      mine.portal = {i: pi, j: pj, z};
      mine.spots = [{i: pi - .3, j: pj + .9, z, view: "SW", pose: "crouchPull", cast: MINERS[0], name: "minerA"}, {i: pi - 1.9, j: pj + 2.8, z, view: "SW", pose: "crouch", cast: MINERS[1], name: "minerB"}];
      mine.cartRun = [[pi, pj + 2.4, z], [pi, pj + .8, z]];
      hits["building:mine"] = [[F.i0 - 1.8, F.j0 - .2, F.i1 + .2, F.j1 + .2, F.z + 112], [pi - 1.4, pj, pi + 1.4, pj + 1, z + 48]];
      hits["building:office"] = [[O.i0, O.j0, O.i1, O.j1 + .2, z + 68]];
      spot("ask", O.i0 + 3.1, O.j1 + .85, z, "NE");
    }

    const stairs = [];
    /* ---------- the lighthouse on the headland: what waits for you. The quest pillar's job, under its old name "fountain" ---------- */
    const waiting = opts.waiting || 0, quests = (opts.quests || []).slice(0, 2), zl = LH.zt;
    const LT = obj(w => lighthouse(w, LH.i, LH.j, LH.z, waiting, NIGHT), {id: "fountain"});
    obj(w => keepersHouse(w, 103.6, 72.4, 106.2, 74.8, LH.z, NIGHT), {id: "lighthouse:house"});
    obj(w => questBoard(w, 96.7, 104.1, 78, zl + 3.4, waiting, quests, NIGHT), {id: "lighthouse:board"});
    // steps cut in the rock, from the terrace up to the house's door
    for (let k = 0; k < 8; k++) for (const q of K.World.boxOps(105, 78 + (7 - k) * .5, zl + k * 4.5, 107, 78.5 + (7 - k) * .5, zl + (k + 1) * 4.5, k % 2 ? "#cdc0ae" : "#c3b6a4")) stairs.push(q);
    W.base.push(...stairs);
    hits.fountain = [[96.7, 78, 104.1, 78.3, zl + 35], [LH.i - 1.6, LH.j - 1.6, LH.i + 1.6, LH.j + 1.6, LT.top]];
    grounds.fountain = zl; footprints.fountain = [LH.i0, 78, LH.i1, 78.5];
    // (the droplets the app lets fly along the fountain's jets: here the spray of the sea on the headland's foot)
    const jets = [[1090, 1118, 1078, 1140], [1335, 1186, 1350, 1206]].map(([a, b, c, d]) => [[a - 850, b + 372], [c - 850, d + 372]]);

    /* ---------- the Department of Reviews: a grey box among the palms, on dry ground of its own ---------- */
    const reviewsIn = opts.reviews;
    if (reviewsIn) {
      obj(w => reviewOffice(w, {...RO, z: 1.8}, reviewsIn, NIGHT), {id: "building:reviews"});
      grounds["building:reviews"] = 1.8; footprints["building:reviews"] = [RO.i0 - .1, RO.j0 - .1, RO.i1 + .1, RO.j1 + .3];
      hits["building:reviews"] = [[RO.i0, RO.j0, RO.i1, RO.j1, 41.8]];
    } else {   // no department yet: a volleyball net, and the ball in the sand
      for (const [k, b] of [[0, 75.6], [1, 80.4]]) obj(w => w.box(38.6, b - .1, 1.8, 38.8, b + .1, 27, "#8a5a3a"), {id: "net:" + k});
      obj(w => { for (let q = 0; q < 4; q++) w.box(38.66, 75.72, 14.6 + q * 3.2, 38.74, 80.28, 15.4 + q * 3.2, "#fff8ec"); for (let b = 76.4; b < 80.2; b += .7) w.box(38.67, b, 15.4, 38.73, b + .07, 24.2, "#efe6d0"); }, {id: "net"});
      obj(w => w.box(41.2, 79, 1.8, 41.6, 79.4, 6.8, "#fff8ec", {deco: {top: [[41.2, 79.16, 41.6, 79.24, "#e0573f"]], front: [[41.36, 1.8, 41.44, 6.8, "#e0573f"]]}}), {id: "ball", open: true});
    }

    /* ---------- the water: two falls down the mountain, the pool where the ducks live, the stream into the lagoon ---------- */
    const waterT = []; m.each((i, j, t, mt) => { if (t === "water" && !mt.hi && i < 49) waterT.push([i, j]); });
    obj(w => waterfall(w, FALL2, NIGHT, {z: FALL2.z, drop: FALL2.z - FALL.z, arc: .7, solid: true}), {id: "cascade:high"});
    obj(w => waterfall(w, FALL, NIGHT, {z: FALL.z, drop: FALL.z + 2.4, arc: 1, solid: true}), {id: "cascade"});
    obj(w => splash(w, 39.1, 53.5, FALL.z, NIGHT, (a, b) => kind(a, b) === "water"), {id: "cascade:pool"});
    obj(w => splash(w, (FALL.i0 + FALL.i1) / 2, FALL.j + 1.9, -2.4, NIGHT, (a, b) => kind(a, b) === "water"), {id: "cascade:foam"});
    const duckSpots = [[46.2, 63.8, {}], [40.2, 63.5, {white: true, dir: "SE"}], [43.2, 64, {white: true}]];
    for (const [k, [a, b, o]] of duckSpots.entries()) if (kind(a, b) === "water") obj(w => Pr.duck(w, a, b, -2.4, {...o, swims: true}), {id: "duck:" + (o.dir || "SW") + ":" + k});
    const ducks = swimRounds(duckSpots.map(([a, b, o], k) => [a, b, "duck:" + (o.dir || "SW") + ":" + k]).filter(([a, b]) => kind(a, b) === "water"), waterT, [[FALL.i0 - .6, FALL.j, FALL.i1 + .6, FALL.j + 3]]);
    // the bridge where the street crosses the stream
    deck(51, 64.6, 56, 67.4, 5, "i", a => a < 52 || a > 55 ? 3.4 : 5); flush(); span(51, 65, 56, 67, 5);
    for (const [k, b] of [[0, 64.5], [1, 67.3]]) obj(w => { for (const a of [51.1, 53.4, 55.7]) w.box(a - .1, b - .1, 1, a + .1, b + .1, 15, "#7a5638"); w.box(51, b - .07, 12, 55.8, b + .07, 13.6, "#a9774c"); w.box(51.2, b - .05, 8, 55.6, b + .05, 9, "#8a5f3e"); }, {id: "bridge:" + k});

    /* ---------- the pier: where the ore leaves the island ---------- */
    const PI0 = 60.8, PI1 = 63.2, PJ0 = 66, PJ1 = 76.4;
    deck(PI0, PJ0, PI1, PJ1, PZ, "j", b => Math.min(PZ, 1.6 + (b - PJ0) * 3.6)); flush(); cartTrack(W.base, soft(TRACK, 3), (a, b) => Math.min(PZ, 1.7 + (Math.floor((b - PJ0) * 2) / 2 + .25) * 3.6) + .1, 66.1, 99); for (let b = 66; b < 77; b++) { SPAN.delete("60," + b); for (const a of [61, 62]) if (b < 76) SPAN.set(a + "," + b, Math.min(PZ, 1.6 + (b + .5 - PJ0) * 3.6)); }
    { const zg = 1.6, gj = 66.4; for (const [k, a] of [[0, 60.3], [1, 63.7]]) obj(w => { w.box(a - .32, gj - .32, zg, a + .32, gj + .32, zg + 5, "#a89880"); w.box(a - .2, gj - .2, zg + 5, a + .2, gj + .2, zg + 45, "#8a5a3a", {deco: {front: [[a - .2, zg + 20, a + .2, zg + 22.4, "#e0573f"]], right: [[gj - .2, zg + 20, gj + .2, zg + 22.4, "#e0573f"]]}}); }, {id: "gate:" + k});
      obj(w => { w.box(59.4, gj - .24, zg + 45.1, 64.6, gj + .3, zg + 58.6, NIGHT ? "!#d8bd98" : "#efe0c0", {deco: {front: [[59.4, zg + 45.1, 64.6, zg + 46.2, "#74492e"], [59.4, zg + 57.5, 64.6, zg + 58.6, "#74492e"]]}, text: [{f: "front", a: 62, z: zg + 48.6, t: "MEATPROXY", s: 8.4, c: NIGHT ? "!#3a2018" : "#5a3422", wt: 900, font: GAME}]}); w.box(59.2, gj - .5, zg + 58.7, 64.8, gj + .32, zg + 61.2, "#9a6642"); }, {id: "gate:beam", open: true}); }
    obj(w => barge(w, 65.1, 72.6), {id: "boat:barge", open: true});
    obj(w => crate(w, 61.25, 75.5, PZ, .34, "ore"), {id: "crate:0"}); obj(w => crate(w, 61.2, 74.6, PZ, .3), {id: "crate:1"});
    obj(w => rowboat(w, 59.5, 73.4, "j"), {id: "boat:0", open: true}); obj(w => rowboat(w, 66.8, 90.6, "j", "#3f9ab0"), {id: "boat:1", open: true});
    obj(w => sailboat(w, 81.6, 85.6), {id: "boat:2", open: true}); obj(w => sailboat(w, 46.5, 118.5), {id: "boat:3", open: true});

    /* ---------- a buggy on the street, one by the works ---------- */
    const cars = [];
    // (they stand by the street, which is too narrow to drive between the walkers)
    for (const [k, axis, a, b, col] of [[0, "j", 47.1, 77, "#e0573f"], [1, "i", 70.4, 59.2, "#3f9ab0"]]) obj(w => buggy(w, a, b, h(a, b), axis, col, NIGHT), {id: "buggy:" + k});

    /* ---------- lanterns along the whole street, from the paper department to the lighthouse and out on the spit ---------- */
    const LAMPS = [[51.6, 84], [47.2, 78.6], [47.2, 71.4], [51.7, 70], [62.4, 58], [64.4, 55], [73.4, 59.4], [89, 60.4], [89.2, 66.6], [89.8, 74.6], [47.2, 89.6], [53.9, 98.6], [58.7, 105.6], [66.8, 101.9], [54.2, 60.6]];
    for (const [k, [a, b]] of LAMPS.entries()) obj(w => post(w, a, b, h(a, b), NIGHT, .8), {id: "lantern:" + k});
    for (const [k, [a, b]] of [[60.95, 70.4], [60.95, 75.95 - 2.6], [63.7, 87.75], [54.4, 87.75]].entries()) obj(w => post(w, a, b, PZ, NIGHT, .6), {id: "lantern:pier:" + k});

    /* ---------- the beach: little of everything, spread out, each with its reason ---------- */
    const TX = 78.6, TY = 61.7, zt = 1.8;
    obj(w => Pr.foodTruck(w, TX, TY, zt, {name: "TACO BYTE", font: GAME}), {id: "foodtruck"});
    const vents = [{at: P(TX + .05, TY - .05, zt + 38.5), on: "foodtruck"}];
    const onSand = (a, b) => ["sand", "path"].includes(kind(a, b)) && h(a, b) > -.2;
    // palms: each its own trunk and crown, leaning out to the water
    const rp = Pr.rnd("palms"), PALMS = [[50, 62.6, .5, .5, 58], [57.6, 68.4, -.2, 1, 46], [67.4, 66.6, .2, 1, 50], [69.6, 61.2, .2, .5, 44], [87.4, 67.6, -1, .9, 52],
      [51.3, 90.6, .6, -.3, 54], [53, 104.6, -.5, .6, 46], [66.6, 109, -.2, 1.1, 44], [74.6, 108.4, .5, .8, 52], [82, 104.4, 1.1, .2, 45], [46.6, 98.8, -.8, .6, 57], [45.8, 92.8, -.6, .3, 50],
      [31.2, 80.4, -.3, .4, 60], [73.6, 54.6, .4, .3, 40], [94.4, 82.3, -.6, .8, 40], [37.2, 66.4, -.4, .5, 48], [61.2, 55.2, .2, .1, 38]];
    PALMS.forEach(([a, b, dx, dy, H], k) => { const z = h(a, b); if (!onSand(a, b) && kind(a, b) !== "rock") return; const crown = []; obj(w => palmTrunk(w, a, b, z, H, dx, dy), {id: "palm:" + k, solid: [a - .25, b - .25, a + .25, b + .25]}); obj(w => palmCrown(w, a + dx, b + dy, z + H, rp), {id: "crown:" + k, open: true}); });
    // parasols and towels before the truck and the towers
    for (const [k, [a, b, col]] of [[70.4, 64, "#e0573f"], [74, 65.6, "#3f9ab0"], [83.4, 65, "#f08a9a"]].entries()) { const z = h(a, b); obj(w => { w.box(a - .06, b - .06, z, a + .06, b + .06, z + 21.9, "#efe6d0"); }, {id: "parasol:" + k}); obj(w => parasolTop(w, a, b, z + 22, col), {id: "parasol:top:" + k, open: true}); obj(w => towel(w, a + .1, b + .85, z, ["#fff1dc", "#f6c8a8", "#d6f0ee"][k], col), {id: "towel:" + k, open: true}); }
    // the hut on the west beach with its surfboards, the net shed by the pier
    obj(w => hut(w, 53.4, 92.2, 56, 95, h(54, 93), "#c99a62", NIGHT, true), {id: "hut:surf"}); for (const [k, [b, col]] of [[92.8, "#e0573f"], [93.6, "#3f9ab0"], [94.4, "#fff1dc"]].entries()) obj(w => surfboard(w, 56.75, b, h(56.7, b), col), {id: "surf:" + k});
    obj(w => hut(w, 66.2, 62.9, 68, 64.3, h(67, 63.5), "#b98a5c", NIGHT), {id: "hut:nets"});
    // the fire at the end of the spit, driftwood to sit on
    const FR = [77.6, 104.1], zf = h(...FR); obj(w => campfire(w, ...FR, zf, NIGHT), {id: "campfire"});
    obj(w => logs(w, FR[0] - .2, FR[1] - 2.2, zf, "i", 1, 2), {id: "log:0"}); obj(w => logs(w, FR[0] - 2.1, FR[1] + .1, zf, "j", 1, 1.8), {id: "log:1"});
    spot("sit", FR[0] - .7, FR[1] - 1.9, zf + 4.6, "SW", FR[0] - .7, FR[1] - 1.45); spot("sit", FR[0] - 1.8, FR[1] + .1, zf + 4.6, "SE", FR[0] - 1.3, FR[1] + .1);
    // a hammock between two palms, by the water
    { const a = 62.4, b = 100.4, z = h(a, b); for (const [k, q, dx, H] of [[0, -1.75, -.7, 56], [1, 1.75, .9, 66]]) { const zz = h(a + q, b); obj(w => palmTrunk(w, a + q, b, zz, H, dx, .2), {id: "palm:h" + k, solid: [a + q - .25, b - .25, a + q + .25, b + .25]}); obj(w => palmCrown(w, a + q + dx, b + .2, zz + H, rp), {id: "crown:h" + k, open: true}); }
      obj(w => hammock(w, a, b, z, 1.62), {id: "hammock"}); }
    // driftwood, crabs, starfish, rocks with foam
    for (const [k, [a, b, ax, l]] of [[71.4, 67.6, "i", 1.6], [57.8, 91.2, "j", 1.5], [72.6, 101.6, "i", 1.9], [87.6, 70.6, "j", 1.4]].entries()) obj(w => driftwood(w, a, b, h(a, b), ax, l), {id: "driftwood:" + k, open: true});
    for (const [k, [a, b]] of [[67.6, 66], [80.4, 65.8], [58, 94.2], [70, 101.7], [83.4, 104.8], [55.2, 88.9]].entries()) if (onSand(a, b)) obj(w => crab(w, a, b, h(a, b)), {id: "crab:" + k, open: true});
    const STONES = [[1010, 1120, 1.3], [940, 1066, .9], [1150, 1212, 1.2], [1372, 1204, 1.4], [1520, 1168, .9], [1590, 1046, 1.2], [640, 1150, .8], [600, 1176, 1.1], [1640, 836, 1.1], [310, 958, .7], [1532, 896, .8], [1690, 420, 1]];
    for (const [k, [x, y, s]] of STONES.entries()) { const [a, b] = at(x, y); obj(w => seaRock(w, a, b, -2.6, s, NIGHT, k), {id: "stone:" + k, open: true}); }
    // beach grass and flowers in tufts along the street's edge and at the houses' feet
    const rg = Pr.rnd("tufts"); let nT = 0;
    m.each((i, j, t, mt) => { const u = rg(), v = rg(), w0 = rg(); if (t !== "sand" || !mt.c || !/^#(a9c066|b3c86f)$/.test(mt.c) || u > .34 || toPx(i, j)[1] < 440 || [[1, 0], [0, 1], [1, 1]].some(([p, q]) => m.get(i - p, j - q) === "water")) return; const a = i + .25 + v * .5, b = j + .25 + w0 * .5; if (offH(a, b) < .7 || (a > 45.4 && a < 50.4 && b < 58) || trees.some(q => Math.hypot(a - q.a, b - q.b) < q.r + .7) || LAMPS.some(([p, q]) => Math.hypot(a - p, b - q) < .7) || lineD(a, b, TRACK) < 1 || PALMS.some(([p, q]) => Math.hypot(a - p, b - q) < .8) || lineD(a, b, [[57, 62], [57, 56.6], [47.6, 56.6]]) < 1 || lineD(a, b, [[66.5, 57], [66.5, 53]]) < 1 || (Math.abs(a - TX) < 2.8 && Math.abs(b - TY) < 1.9)) return; tuft(W.base, a, b, mt.h, rg); nT++; });

    // the mine's yard: a heap of ore beside the track, pit props, barrels
    obj(w => oreHeap(w, 51.2, 55, 1.8), {id: "ore:heap"}); obj(w => pitProps(w, 45.2, 58.3, 1.8), {id: "ore:props"});
    for (const [k, [a, b]] of [[58.8, 55.2], [59.5, 55.5], [59, 55.9]].entries()) obj(w => barrel(w, a, b, 1.8), {id: "barrel:" + k});

    /* ---------- people ---------- */
    npc("tester", 118, "mug", "NE", 77.2, 65.4, h(77.2, 65.4)); npc("devops", 121, "idle", "NE", 79.3, 65.8, h(79.3, 65.8)); npc("pm", 171, "wave", "SW", 98.5, 82, zl, "happy"); npc("dev", 157, "read", "SE", 58.6, 59.8, h(58.6, 59.8));
    npc("sales", 7, "sit", "SW", FR[0] - .7, FR[1] - 1.9, zf + 4.6); npc("lead", 2, "point", "NW", 47.2, 67.4, h(47.2, 67.4)); npc("marketing", 5, "wave", "SW", 63.3, 76.1, PZ, "happy"); npc("researcher", 2, "read", "SE", 68, 54.9, 1.8); npc("lead", 3, "mug", "SW", 87.6, 58, h(87.6, 58));
    npc("designer", 5, "idle", "NE", 65.4, 105.2, h(65.4, 105.2)); npc("pm", 9, "sit", "SE", FR[0] - 1.8, FR[1] + .1, zf + 4.6);
    for (const [a, b, v] of [[99.8, 82, "NE"], [101.8, 80.6, "NE"], [95.9, 78.8, "NE"], [103, 80, "NW"]]) spot("look", a, b, zl, v);
    // more to do about the bay: the sea from the beach, the pool under the falls, the surf hut, the bridge, the end of the spit
    for (const [act, a, b, v] of [["point", 72.9, 65.9, "SW"], ["idle", 80.9, 64.9, "SW"], ["read", 71.9, 62.9, "SW"], ["look", 45.1, 60.9, "NE"], ["point", 46.9, 61.9, "NE"], ["mug", 57.5, 95.1, "NE"], ["wave", 54.9, 91.1, "SE"], ["read", 51.9, 60.9, "SW"], ["point", 79.9, 103.9, "SE"], ["idle", 47.8, 80.6, "NE"], ["read", 95.3, 82, "SW"]]) if (kind(a, b) !== "water") spot(act, a, b, h(a, b), v);
    for (const [a, b, v] of [[48, 66.4, "NW"], [47.2, 67.4, "NW"]]) if (onSand(a, b)) spot("ducks", a, b, h(a, b), v);
    // gulls, over the water only
    for (const [k, [x, y, z, up]] of [[704, 884, 60, 1], [660, 912, 54, 0], [640, 850, 66, 0], [210, 1180, 70, 1], [1610, 960, 70, 0]].entries()) { const [a, b] = at(x, y + z * 1.08); obj(w => Pr.flyer(w, a, b, z, {up, col: "#fbfaf6", tip: "#4a4460"}), {layer: 2, id: "flyer:" + k}); }
    // and three parrots out of the jungle
    for (const [k, [x, y, z, up, c, d]] of [[420, 430, 90, 1, "#e0473a", "#3f8fd0"], [452, 452, 84, 0, "#3f9d47", "#e0573f"], [396, 460, 96, 1, "#3f8fd0", "#e0473a"]].entries()) { const [a, b] = at(x, y + z * 1.08); obj(w => Pr.flyer(w, a, b, z, {up, col: c, tip: d}), {layer: 2, id: "flyer:p" + k}); }

    /* ---------- the air: a balloon over the jungle ---------- */
    const far = [], BAL = [79.6, 33, 176];
    far.push([balloon(...BAL, NIGHT, W), 2, 1, "balloon"]);
    if (waiting > 0) far.push([beam(LT.lamp, NIGHT), 2, 1, "beam"]);   // (the app turns its own; this one is for a still picture)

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
      const t = m.get(i, j), mt = m.meta[i][j], dry = t === "path" || (t === "sand" && mt.h > -.2) || (t === "rock" && mt.h === 10 && i >= 90 && j >= 78 && j < 83);
      tiles += SPAN.has(i + "," + j) || dry ? "1" : t === "void" ? "0" : "3";
      heights.push(+h(i + .5, j + .5).toFixed(2));
    }
    const moves = /^(car|flyer|bird|squirrel|duck|cloud|mine|crab):/;
    const solids = objs.filter(it => !it.open && !moves.test(it.id || "") && it.b[2] < h((it.b[0] + it.b[3]) / 2 / T, (it.b[1] + it.b[4]) / 2 / T) + 20)
      .map(it => (it.solid || [it.b[0] / T, it.b[1] / T, it.b[3] / T, it.b[4] / T]).map(v => +v.toFixed(3))).concat(critters);
    const r3 = v => +v.toFixed(3);
    const walk = {ni: NI, nj: NJ, tiles, heights, solids, spots: spots.map(s => ({...s, i: r3(s.i), j: r3(s.j), z: r3(s.z), ai: r3(s.ai), aj: r3(s.aj)}))};
    const boxes = objs.filter(it => !(it.id || "").startsWith("car:")).map(it => ({i0: it.b[0] / T, j0: it.b[1] / T, i1: it.b[3] / T, j1: it.b[4] / T, key: keyOf.get(it), id: it.id || null, h: it.b[5]}));
    const out = objs.map(it => ({ops: it.ops, key: keyOf.get(it) + (it.layer === 2 ? 300 : 0), id: it.id || null, alpha: it.alpha}));
    for (const [k, ops] of bunches) out.push({ops, key: +k.split(",")[0] * 2 + 2.6, id: "jungle:" + k, alpha: undefined});
    far.forEach(([ops, layer, alpha, id], k) => out.push({ops, key: 500 + k, id, alpha}));
    // what the app moves (campus-motion.js)
    let motion = null;
    if (opts.motion) {
      out.push(...CampusMotion.swimmers(["fish", "dolphin"], NIGHT));
      const wets = [[], [], []]; m.each((i, j, t, mt) => { if (t === "water" && !SPAN.has(i + "," + j)) wets[mt.hi || 0].push([i, j]); });
      const F1 = [P(FALL.i0, FALL.j, FALL.z), P(FALL.i1, FALL.j, FALL.z)], F2 = [P(FALL2.i0, FALL2.j, FALL2.z), P(FALL2.i1, FALL2.j, FALL2.z)];
      motion = {sea: CampusMotion.seaMap({X0, Y0, XN, YN, isLand}, -2.6), flows: [CampusMotion.flowMap(wets[0], (i, j) => !isLand(i + 1, j) || !isLand(i, j + 1), -2.45, h), CampusMotion.flowMap(wets[1], (i, j) => j === FALL.j - 1, FALL.z, h), CampusMotion.flowMap(wets[2], (i, j) => j === FALL2.j - 1, FALL2.z, h)].filter(Boolean),
        falls: [{a: F2[0], b: F2[1], drop: (FALL2.z - FALL.z) * 1.08, on: "cascade:high", out: 5.6}, {a: F1[0], b: F1[1], drop: (FALL.z + 2.4) * 1.08, on: "cascade", out: 8}],
        fires: [{at: P(...FR, zf + 12), on: "campfire", r: 1}],
        jumps: {fish: [[...at(560, 960), -2.6], [...at(700, 1030), -2.6], [...at(930, 930), -2.6], [...at(860, 1090), -2.6]], dolphin: [[...at(120, 1130), -2.6], [...at(760, 1220), -2.6], [...at(1630, 900), -2.6]]}};
    }

    /* ---------- the two framings: home (the bay; the island runs out of the picture) and world (the whole island) ---------- */
    const home = [HOME[0] - HOME[2] / 2, HOME[1] - HOME[2] / 1.37 / 2, HOME[0] + HOME[2] / 2, HOME[1] + HOME[2] / 1.37 / 2], world = [-1560, 20, 1560, 1960];
    return {P, parts: {island: home, sea: SEA, world, under: W.under, base: W.base, water: W.water, shadows: W.shadowP, light: [...W.pools, ...W.halos], objs: out, boxes, topParts, hits, racks, rackPanels, beacon, labels, storeys, towers, footprints, grounds, streams, lanes: LANES, npcs, rackSpots,
      fountain: P(100.4, 78.2, zl + 18), lamp: LT.lamp, burner: P(BAL[0], BAL[1], BAL[2] - 21), jets, fall: [P(FALL.i0, FALL.j, FALL.z), P(FALL.i1, FALL.j, FALL.z)], cascade: [P(FALL.i0, FALL.j, FALL.z), P(FALL.i1, FALL.j, FALL.z)], vents, cars, ducks, walk, view: home, mine, motion}};
  }

  /* ---------- the sea ---------- */
  function sea(W, o) {
    const {X0, Y0, XN, YN, isLand, dc, N1, SEA, NIGHT, at, toPx, inside, lineD, LAGOON, REEF} = o, Z = -2.6, U = W.under;
    // how far out each colour reaches (tiles from the coast), wider before the front beaches; ends in the app's own blue
    const DAY = [[1.6, "#a4eedd"], [3.6, "#74dfd2"], [6.4, "#4fcbcb"], [9.2, "#37b0c2"], [12.5, "#2b97b6"], [16.5, "#2382ab"]], NGT = [[1.6, "#2f7f96"], [3.6, "#266f8c"], [6.4, "#1f5f80"], [9.2, "#184d70"], [12.5, "#133e61"], [16.5, "#103253"]], B = NIGHT ? NGT : DAY;
    const reef = REEF.map(p => p && at(...p));
    const band = (i, j) => { if (isLand(i, j)) return -1; const [x, y] = toPx(i + .5, j + .5), c = dc(i, j), n = N1(i, j, 1.4) * 1.7 * Math.min(1, c / 4) + (N1(i + 17, j - 9, .55) * 5.5 + N1(j, i + 31, .9) * 3) * Math.max(0, Math.min(1, (c - 2.5) / 7)), wide = .6 + .5 * Math.max(0, Math.min(1, (y - 200) / 700)), rf = lineD(i + .5, j + .5, reef);
      const d = c / wide + n; let k = 0; while (k < B.length && d >= B[k][0]) k++;
      // the lagoon stays turquoise all over, pale over its sand banks; outside the reef it falls away quickly
      if (inside(x + n * 9, y + n * 5, LAGOON)) { const q = c + n * 1.3; k = Math.min(k, q < 1.5 ? 0 : q < 4.6 || N1(i + 30, j, 1.5) > .5 ? 1 : 2); } else if (rf < 2.4 + n * .5) k = Math.min(k, 2); else if (rf < 4.6 + n) k = Math.min(k, 3);
      return k; };
    const q = (a0, b0, a1, b1, c, al = null, seam = 0) => U.push(["p", [P(a0, b0, Z), P(a1, b0, Z), P(a1, b1, Z), P(a0, b1, Z)].flat(), c, al, seam]);
    const G = []; for (let i = 0; i < XN; i++) { G[i] = new Int8Array(YN); for (let j = 0; j < YN; j++) G[i][j] = band(i + X0, j + Y0); }
    for (let i = 0; i < XN; i++) for (let j = 0; j < YN;) { const b = G[i][j]; let e = j + 1; while (e < YN && G[i][e] === b) e++; const c = b < 0 ? 0 : b; if (c < B.length) q(i + X0, j + Y0, i + X0 + 1, e + Y0, B[c][1], null, .5); j = e; }
    const r = Pr.rnd("surf"), F = NIGHT ? ["#8ff0ff", "#5fd0f0", "#48a8d8"] : ["#ffffff", "#f0fffb", "#d8f6f0"];
    // coral under the clear water, dark specks
    for (let k = 0; k < 260; k++) { const i = 40 + r() * 80, j = 55 + r() * 68, [x, y] = toPx(i, j); if (isLand(Math.floor(i), Math.floor(j)) || !inside(x, y, LAGOON) || dc(Math.floor(i), Math.floor(j)) < 2.6 || N1(i, j, 2.4) < .12) continue; const s = .2 + r() * .5; q(i, j, i + s, j + s * .8, NIGHT ? "#1a5a72" : ["#3bb5b6", "#45bdb4", "#5cc7ae"][k % 3], .75); }
    // surf: broken white lines where the colours change near the coast, the brightest on the sand
    for (let i = 1; i < XN - 1; i++) for (let j = 1; j < YN - 1; j++) { const me = G[i][j]; if (me < 0 || me > 2) continue; const c = dc(i + X0, j + Y0); if (me && c > 7) continue; for (const [a, b] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) { const n = G[i + a][j + b]; if (n >= me || (me && n !== me - 1)) continue; if (r() < [0, .4, .75][me]) continue;
      const w = me ? .1 + r() * .1 : .24 + r() * .3, x = i + X0, y = j + Y0, l = me ? r() * .4 : 0; if (a) q(a > 0 ? x + 1 - w : x, y + l, a > 0 ? x + 1 : x + w, y + 1, F[me], (NIGHT ? [.42, .22, .14] : [.95, .6, .4])[me]); else q(x + l, b > 0 ? y + 1 - w : y, x + 1, b > 0 ? y + 1 : y + w, F[me], (NIGHT ? [.42, .22, .14] : [.95, .6, .4])[me]);
      if (NIGHT && me === 0 && toPx(x, y)[1] > 640 && r() < .1) W.halo(x + .5, y + .5, 0, 17, "#38d0ff", .2); } }
    // the reef: one closed line of surf on it, pale water behind it, with the channel to the open sea left free
    { const seen = new Set(); for (let k = 1; k < reef.length; k++) if (reef[k - 1] && reef[k]) { const p = reef[k - 1], t = reef[k], n = 60; for (let s = 0; s <= n; s++) { const i = Math.floor(p[0] + (t[0] - p[0]) * s / n), j = Math.floor(p[1] + (t[1] - p[1]) * s / n); if (!isLand(i, j)) seen.add(i + "," + j); } }
      const has = (i, j) => seen.has(i + "," + j); for (const v of seen) { const [i, j] = v.split(",").map(Number); for (const [a, b] of [[-1, 0], [0, -1], [-1, -1]]) if (!has(i + a, j + b)) q(i + a, j + b, i + a + 1, j + b + 1, B[0][1], .55); }
      for (const v of seen) { const [i, j] = v.split(",").map(Number), c = NIGHT ? "#5fa8c4" : "#ffffff", al = NIGHT ? .6 : .92, w = .42; q(i, j, i + 1, j + 1, B[0][1], .9); if (!has(i, j + 1)) q(i, j + 1 - w, i + 1, j + 1, c, al); if (!has(i + 1, j)) q(i + 1 - w, j, i + 1, j + (has(i, j + 1) ? 1 : 1 - w), c, al); } }
    // the swell: short light strokes, in patches; outside the lagoon long rollers
    for (let k = 0; k < 1100; k++) { const i = X0 + r() * XN, j = Y0 + r() * YN, bd = band(Math.floor(i), Math.floor(j)); if (bd < 1 || N1(i, j, .9) + r() * .5 < .1) continue; const l = (.7 + r() * 1.6) * (bd < 3 ? .6 : 1); q(i, j, i + l, j + .1, NIGHT ? "#6aa8d0" : bd < 3 ? "#dcfaf4" : "#bfeaf4", NIGHT ? .22 : .4); if (r() < .5) q(i + .4, j + .5, i + .4 + l * .6, j + .58, NIGHT ? "#6aa8d0" : "#bfeaf4", NIGHT ? .16 : .3); }
  }

  function palm(ops, a, b, z, H, r) {
    const n = 6, t = r() * Math.PI * 2, L = .35 + r() * .6, dx = Math.cos(t) * L, dy = Math.sin(t) * L, at = k => [a + dx * k * k, b + dy * k * k];
    for (let k = 0; k < n; k++) { const [x, y] = at(k / n), w = .15 - .05 * k / n; BX(ops, x - w, y - w, z + H * k / n, x + w, y + w, z + H * (k + 1) / n, k % 2 ? "#a07a52" : "#8f6b46"); }
    const [x, y] = at(1), zt = z + H, g = ["#4fae4a", "#3f9d47", "#5db84c"][Math.floor(r() * 3)], off = r() * .5;
    const fr = []; for (let k = 0; k < 8; k++) { const q = off + k / 8 * Math.PI * 2; fr.push([Math.cos(q), Math.sin(q), k]); }
    fr.sort((p, q) => (p[0] + p[1]) - (q[0] + q[1]));
    for (const [u, v, k] of fr) { const back = u + v < 0, S = [[.32, 1.5, .2], [.72, 2, .24], [1.12, -1.5, .22], [1.45, -7, .16]]; for (const [d, zz, w] of back ? S.slice().reverse() : S) BX(ops, x + u * d - w, y + v * d - w, zt + zz, x + u * d + w, y + v * d + w, zt + zz + 2.6, k % 2 ? g : K.shade(g, .88)); }
    BX(ops, x - .14, y - .14, zt, x + .14, y + .14, zt + 4.4, K.tint(g, .12));
  }

  /* ---------- the kit of the settlement: posts, gate, boats, buggy, fire, logs ---------- */
  function post(w, a, b, z, NIGHT, k) {
    w.box(a - .13, b - .13, z, a + .13, b + .13, z + 24, "#7a5638"); w.box(a - .2, b - .2, z + 24, a + .2, b + .2, z + 25.4, "#4a3626");
    w.box(a - .17, b - .17, z + 25.4, a + .17, b + .17, z + 32, NIGHT ? "!#ffdcae" : "#ffeecb"); w.box(a - .24, b - .24, z + 32, a + .24, b + .24, z + 33.8, "#4a3626");
    w.halo(a, b, z + 29, NIGHT ? 26 : 10, "#ffb87a", NIGHT ? .8 : .3); w.pool(a, b, z, NIGHT ? 92 * k : 40 * k, "#ffb070", NIGHT ? .55 : .2);
  }
  function rowboat(w, a, b, ax, col = "#e0573f") {
    const z = -2.6; w.box(a - .55, b - 1.3, z, a + .55, b + 1.3, z + 4, col, {deco: {top: [[a - .4, b - 1.1, a + .4, b + 1.1, "#8a6238"]]}}); w.box(a - .4, b - 1.65, z + 1, a + .4, b - 1.3, z + 4.6, col); w.box(a - .4, b + 1.3, z + 1, a + .4, b + 1.65, z + 4.6, col);
    for (const q of [-.55, .45]) w.box(a - .5, b + q, z + 4, a + .5, b + q + .24, z + 5, "#d9b98a");
  }
  function sailboat(w, a, b) {
    const z = -2.6; w.box(a - .7, b - 1.7, z, a + .7, b + 1.7, z + 6, "#f4ead6", {deco: {front: [[a - .7, z, a + .7, z + 2, "#e0573f"]], right: [[b - 1.7, z, b + 1.7, z + 2, "#e0573f"]], top: [[a - .5, b - 1.4, a + .5, b + 1.4, "#c49666"]]}}); w.box(a - .06, b - .1, z + 6, a + .06, b + .06, z + 62, "#6a4a30");
    for (let k = 0; k < 9; k++) w.box(a - .03, b + .1, z + 11 + k * 5.4, a + .03, b + 1.75 - k * .18, z + 16.4 + k * 5.4, k === 3 ? "#e0573f" : "#fff8ec");
    for (let k = 0; k < 7; k++) w.box(a - .03, b - 1.5 + k * .19, z + 11 + k * 5.4, a + .03, b - .14, z + 16.4 + k * 5.4, "#f0e6d0");
  }
  function buggy(w, a, b, z, ax, col, NIGHT) {
    const B = (u0, v0, z0, u1, v1, z1, c, o) => ax === "j" ? w.box(a + v0, b + u0, z + z0, a + v1, b + u1, z + z1, c, o) : w.box(a + u0, b + v0, z + z0, a + u1, b + v1, z + z1, c, o);
    for (const u of [-.85, .55]) for (const v of [-.62, .42]) B(u, v, 0, u + .36, v + .2, 5, "#2a2433");
    B(-1.2, -.55, 3, 1.2, .55, 8, col); B(.5, -.5, 8, 1.1, .5, 10.4, K.shade(col, .85)); B(-.7, -.42, 8, -.3, .42, 14, "#3a3550"); for (const v of [-.5, .42]) { B(-1, v, 8, -.92, v + .08, 23, "#efe6d0"); B(.44, v, 8, .52, v + .08, 23, "#efe6d0"); } B(-1.1, -.6, 23, .62, .6, 24.8, "#f6efdc");
    for (const v of [-.4, .2]) B(1.2, v, 5, 1.24, v + .2, 7, NIGHT ? "!#fff3da" : "#fff8ec");
    w.shadow(a - .9, b - .9, a + .9, b + .9, 12, z, .8);
  }
  function campfire(w, a, b, z, NIGHT) {
    for (let k = 0; k < 10; k++) { const t = k / 10 * Math.PI * 2, x = a + Math.cos(t) * .8, y = b + Math.sin(t) * .8; w.box(x - .17, y - .17, z, x + .17, y + .17, z + 3 + k % 3, "#9a9088"); }
    w.box(a - .5, b - .12, z, a + .5, b + .12, z + 3, "#5a3a26"); w.box(a - .12, b - .5, z + 1, a + .12, b + .5, z + 4, "#6a4630");
    for (const [q, h0, h1, c] of [[.3, 4, 9, "!#e0451f"], [.2, 9, 14, "!#ee6a33"], [.1, 14, 18, "!#f59a62"]]) w.box(a - q, b - q, z + h0, a + q, b + q, z + h1, c);
    w.halo(a, b, z + 9, NIGHT ? 54 : 18, "#ff5a30", NIGHT ? .45 : .4); w.pool(a, b, z, NIGHT ? 150 : 40, "#ff7a48", NIGHT ? .55 : .2);
  }

  /* ---------- the mine's portal in the rock face (it looks down the street, +j): a timber frame round a dark adit ---------- */
  function minePortal(W, pi, jw, z, digging, NIGHT, rails) {
    const TW = "#8a5a32", TD = "#6a4224", ow = 1.05, oh = 34;
    if (rails) {   // the track lies on the ground
    for (const a of [pi - .42, pi + .36]) W.box(a, jw + .05, z, a + .07, jw + 4.2, z + 1, "#8a8496");
    for (let k = 0; k < 8; k++) W.box(pi - .62, jw + .2 + k * .54, z, pi + .62, jw + .36 + k * .54, z + .4, "#5a3a22");
      return;
    }
    W.box(pi - ow, jw, z, pi + ow, jw + .05, z + oh, "!#140e1a", {deco: {front: [[pi - ow, z, pi + ow, z + 6, "#2a2030"], ...(digging ? [[pi - .3, z + 6, pi + .3, z + 14, "!#6a4a2a"]] : [])]}});
    for (const a of [pi - ow - .36, pi + ow]) W.box(a, jw, z, a + .36, jw + .5, z + oh + 2, TW, {deco: {front: [[a, z + 10, a + .36, z + 10.8, TD], [a, z + 22, a + .36, z + 22.8, TD]]}});
    W.box(pi - ow - .7, jw, z + oh + 2, pi + ow + .7, jw + .6, z + oh + 7, TD);
    W.box(pi - 1, jw + .02, z + oh + 7.4, pi + 1, jw + .3, z + oh + 15, NIGHT ? "!#f0e2c0" : "#e2d2ac", {text: [{f: "front", a: pi, z: z + oh + 9.2, t: "MINE", s: 5.4, c: "!#3a2a20", wt: 900, font: GAME}]});
    for (const a of [pi - ow - .18, pi + ow + .18]) { W.box(a - .13, jw + .5, z + 20, a + .13, jw + .76, z + 25, NIGHT ? "!#fff0d8" : "#e8dcc0"); W.box(a - .16, jw + .48, z + 25, a + .16, jw + .78, z + 26, "#3a3550"); if (NIGHT) W.halo(a, jw + .7, z + 22, 24, "#ffc08a", .75); }
    if (NIGHT) { W.pool(pi, jw + 1.6, z, 60, "#ffb880", .5); W.halo(pi, jw + .4, z + oh + 11, 26, "#ffe6c0", .35); }
    if (digging) W.halo(pi, jw + .4, z + 12, NIGHT ? 26 : 12, "#ffc060", .6);
    W.box(pi + ow + .7, jw + .2, z, pi + ow + 1.2, jw + .7, z + 7, "#7a5428");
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
      Bd.ac(R, si0 + .6, sj0 + .5, zr); Bd.ac(R, si0 + 2, sj0 + .5, zr); Bd.ac(R, si0 + 3.4, sj0 + .5, zr);
      Bd.solar(R, si0 + .6, sj0 + 2.4, si0 + 3.6, sj1 - .7, zr); Bd.solar(R, si0 + 3.9, sj0 + 2.4, si1 - .6, sj1 - .7, zr);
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

  /* ---------- the lighthouse (it took over from the quest pillar): a tapering eight-sided tower on the bare rock, the
     keeper's house beside it, the board on the cliff below. Its lamp is yellow, and has a beam, only while something waits ---------- */
  function lighthouse(W, ci, cj, z, n, NIGHT) {
    const on = n > 0, YEL = "#FFD83D", t = Math.SQRT2 - 1, D = Math.SQRT1_2, ops = [];
    // eight corners; the three walls you see look right, straight at you, and to the front
    const V = r => [[r, -t * r], [r, t * r], [t * r, r], [-t * r, r], [-r, t * r], [-r, -t * r], [-t * r, -r], [t * r, -r]].map(([a, b]) => [ci + a, cj + b]), NR = [[1, 0, 0], [D, D, 0], [0, 1, 0]];
    const WH = ["#d3cbbd", "#ece5d8", "#fbf6ea"], RED = ["#b23a2d", "#cb4435", "#de5140"], DK = ["#3c2f38", "#463842", "#52434d"], ST = ["#857b70", "#988d81", "#a59a8c"];
    const fill = (C, k) => typeof C === "string" ? (C[0] === "!" ? C.slice(1) : K.lit(C, NR[k])) : NIGHT ? K.lit(C[2], NR[k]) : C[k];
    const ring = (r0, z0, r1, z1, C) => { const A = V(r0), B = V(r1); for (let k = 0; k < 3; k++) ops.push(["p", [...P(...A[k], z0), ...P(...A[k + 1], z0), ...P(...B[k + 1], z1), ...P(...B[k], z1)], fill(C, k), null, .4]); };
    const disc = (r, zz, C) => ops.push(["p", V(r).flatMap(([a, b]) => P(a, b, zz)), C[0] === "!" ? C.slice(1) : K.lit(C, [0, 0, 1]), null, .4]);
    // a rectangle on wall k of a ring: u from -1 to 1 across the wall
    const onWall = (k, r0, r1, z0, z1, u0, u1, C) => { const A = V(r0), B = V(r1), q = (S, u, zz) => P(S[k][0] + (S[k + 1][0] - S[k][0]) * (u + 1) / 2, S[k][1] + (S[k + 1][1] - S[k][1]) * (u + 1) / 2, zz); ops.push(["p", [...q(A, u0, z0), ...q(A, u1, z0), ...q(B, u1, z1), ...q(B, u0, z1)], fill(C, k), null, 0]); };
    const R0 = 1.72, R1 = 1.1, zb = z + 7, HB = 21.5, N = 7, zg = zb + N * HB, rad = zz => R0 + (R1 - R0) * Math.pow((zz - zb) / (N * HB), .8);
    ring(2, z, 1.94, z + 5, ST); disc(1.94, z + 5, "#b3a898"); ring(1.8, z + 5, 1.76, zb, ST); disc(1.76, zb, "#b3a898");
    for (let k = 0; k < N; k++) ring(rad(zb + k * HB), zb + k * HB, rad(zb + (k + 1) * HB), zb + (k + 1) * HB, k % 2 ? RED : WH);
    const win = (k, zz, w, hh) => { const a = rad(zz), b = rad(zz + hh); onWall(k, a + .01, b + .01, zz - 1.4, zz + hh + 1.4, -w - .12, w + .12, "#5a4a5a"); onWall(k, a + .02, b + .02, zz, zz + hh, -w, w, NIGHT ? "!#ffd9a8" : "#8ab8d0"); };
    onWall(1, rad(zb) + .01, rad(zb + 20) + .01, zb, zb + 20, -.52, .52, "#7a3a30"); onWall(1, rad(zb) + .02, rad(zb + 18) + .02, zb, zb + 18.4, -.4, .4, "#a5483a");
    win(2, zb + 47, .2, 11); win(1, zb + 90, .22, 11); win(2, zb + 133, .24, 10);
    // the gallery on its brackets, its rail; the lamp room; the cap
    ring(R1, zg, 1.5, zg + 4, DK); ring(1.6, zg + 4, 1.6, zg + 6.6, DK); disc(1.6, zg + 6.6, "#6a5a64");
    const zf = zg + 6.6, rail = (ks) => { const A = V(1.5), C = NIGHT ? "#a8a6b8" : "#fbf6ea"; for (const k of ks) { const p = A[k], q = A[(k + 1) % 8]; for (const hh of [4.4, 8]) ops.push(["l", ...P(...p, zf + hh), ...P(...q, zf + hh), C, .9, null, null]); for (const u of [0, .5]) { const a = p[0] + (q[0] - p[0]) * u, b = p[1] + (q[1] - p[1]) * u; ops.push(["l", ...P(a, b, zf), ...P(a, b, zf + 8), C, .9, null, null]); } } };
    rail([3, 4, 5, 6, 7]);
    const LC = on ? "!" + YEL : NIGHT ? "!#eef0fb" : "!#eef6fa", zl = zf + 4, zt = zl + 19;
    ring(.86, zf, .86, zl, RED); ring(.78, zl, .78, zt, LC); for (let k = 0; k < 4; k++) { const [a, b] = V(.79)[k]; ops.push(["l", ...P(a, b, zl), ...P(a, b, zt), "#4a3a44", 1.3, null, null]); } for (let k = 0; k < 3; k++) { const A = V(.79); ops.push(["l", ...P(...A[k], (zl + zt) / 2), ...P(...A[k + 1], (zl + zt) / 2), "#4a3a44", .9, null, null]); }
    rail([0, 1, 2]);
    ring(1.12, zt, 1.12, zt + 2.4, RED); disc(1.12, zt + 2.4, "#de5140"); ring(1.02, zt + 2.4, .5, zt + 12, RED); ring(.5, zt + 12, .12, zt + 17, RED); disc(.16, zt + 17, "#de5140"); { const [x, y] = P(ci, cj, zt + 19.4); ops.push(["e", x, y, 2.6, 2.6, K.lit("#5a4a54", [0, 0, 1]), null, 0, null], ["l", x, y, x, y - 10, "#4a3a44", 1.2, null, null]); }
    W.raw(ops, ci - 1.9, cj - 1.9, z, ci + 1.9, cj + 1.9, zt + 28); W.shadow(ci - 1.6, cj - 1.6, ci + 1.6, cj + 1.6, 46, z, 1.6);
    const zm = (zl + zt) / 2;
    if (on) { W.halo(ci, cj, zm, 58, YEL, NIGHT ? .85 : .5); W.halo(ci, cj, zm, 130, YEL, NIGHT ? .35 : .15); } else if (NIGHT) W.halo(ci, cj, zm, 26, "#dfe6ff", .5);
    return {top: zt + 28, lamp: P(ci, cj, zm)};
  }
  // the keeper's house: one room, white, a red roof in steps, its door towards the steps in the rock
  function keepersHouse(W, i0, j0, i1, j1, z, NIGHT) {
    const H = 24, WL = "#f7f1e4", RED = "#d8483a", gl = NIGHT ? "!#ffd9a8" : "#9ac8e0", cj = (j0 + j1) / 2;
    W.box(i0 - .12, j0 - .12, z, i1 + .12, j1 + .12, z + 3, "#a59a8c", {shadow: 1.2});
    W.box(i0, j0, z + 3, i1, j1, z + H, WL, {deco: {front: [[i0 + 1.5, z + 3, i0 + 2.3, z + 19, "#7a3a30"], [i0 + 1.58, z + 3, i0 + 2.22, z + 18, "#a5483a"], [i0 + .3, z + 10, i0 + 1.1, z + 19, "#7a3a30"], [i0 + .38, z + 11, i0 + 1.02, z + 18, gl]], right: [[cj - .5, z + 10, cj + .5, z + 19, "#7a3a30"], [cj - .42, z + 11, cj + .42, z + 18, gl]]}});
    for (let k = 0; k < 4; k++) { const e = .22 - k * .36; W.box(i0 - .22, j0 - e, z + H + k * 4, i1 + .22, j1 + e, z + H + (k + 1) * 4, k % 2 ? "#c94034" : RED); }
    W.box(i0 + .5, cj - .5, z + H + 8, i0 + .95, cj - .05, z + H + 23, "#a59a8c"); if (NIGHT) W.halo(i1 + .1, cj, z + 15, 18, "#ffc88a", .5);
  }
  // the board on the cliff: how many wait, large; beside it the first of them
  function questBoard(W, a0, a1, j, z0, n, quests, NIGHT) {
    const on = n > 0, YEL = "!#FFD83D", z1 = z0 + 31, INK = "#2a1a2e", PL = "#3a2a50", CR = "!#fff8ec", big = String(n), am = a0 + 1.35, bx = a0 + 2.75, fit = (t, s, w) => Math.min(s, s * w * 16 / Math.max(1, K.measure(t, s, GAME, 900)));
    const rows = n === 0 ? [["ALL QUIET", CR], ["NOTHING WAITS", "!#b9b2cc"]] : !quests.length ? [["SEE THE", "!#b9b2cc"], ["QUEST LOG", CR]] : [...quests.map((q, k) => [String(q).toUpperCase(), k ? CR : YEL]), ...(n > quests.length ? [[`+${n - quests.length} MORE`, "!#b9b2cc"]] : [])];
    const rh = Math.min(10, 27 / rows.length), left = (t, s, a) => a + K.measure(t, s, GAME, 900) / 32;
    for (const a of [a0 + .5, a1 - .74]) W.box(a, j, z0 - 3.4, a + .24, j + .1, z0, "#7a5638");
    W.box(a0, j, z0, a1, j + .16, z1, INK, {deco: {front: [[a0 + .08, z0 + 1, a1 - .08, z1 - 1, "!" + (NIGHT ? "#33244a" : PL)], [bx - .2, z0 + 3, bx - .14, z1 - 3, "!#5a4a78"]]},
      text: [{f: "front", a: am, z: z0 + 9.6, t: big, s: big.length > 1 ? 17 : 22, c: on ? YEL : CR, wt: 900, font: GAME}, {f: "front", a: am, z: z0 + 3.4, t: n === 1 ? "QUEST" : "QUESTS", s: 5, c: CR, wt: 900, font: GAME},
        ...rows.map(([t, c], k) => { const s = fit(t, 7.4, a1 - bx - .25); return {f: "front", a: left(t, s, bx), z: z0 + (z1 - z0) / 2 + (rows.length / 2 - k - 1) * rh + rh * .28, t, s, c, wt: 900, font: GAME}; })]});
    if (NIGHT) W.pool((a0 + a1) / 2, j + 1.4, z0 - 3.4, 74, on ? "#ffd070" : "#cfc6ff", .32);
  }
  /* the lighthouse's beam: two wedges of light that thin out, the long one over the lagoon */
  function beam([x, y], NIGHT) {
    const ops = [], n = 40, wedge = (dx, dy, w, al) => { for (let k = 0; k < n; k++) { const t0 = k / n, t1 = (k + 1) / n, e = t => 4 + w * t, X = t => x + dx * t, Y = t => y + dy * t; ops.push(["p", [X(t0), Y(t0) - e(t0), X(t1), Y(t1) - e(t1), X(t1), Y(t1) + e(t1), X(t0), Y(t0) + e(t0)], "#FFD83D", al * Math.pow(1 - t0, 1.3), 0]); ops.push(["p", [X(t0), Y(t0) - e(t0) * .45, X(t1), Y(t1) - e(t1) * .45, X(t1), Y(t1) + e(t1) * .45, X(t0), Y(t0) + e(t0) * .45], "#FFE88A", al * .6 * Math.pow(1 - t0, 1.5), 0]); } };
    if (!NIGHT) ops.push(["g", x, y, 60, 60, "#FFD83D", .55], ["g", x, y, 26, 26, "#FFF0A0", .8]);
    if (NIGHT) { wedge(-760, 96, 74, .36); wedge(430, 44, 40, .26); } else { wedge(-460, 58, 40, .4); wedge(230, 24, 22, .3); };
    return ops;
  }

  /* ---------- the beach's kit ---------- */
  // a palm in two parts, so what stands under its crown sorts well: the trunk leans, the crown hangs over
  function palmTrunk(w, a, b, z, H, dx, dy) { const n = 9; for (let k = 0; k < n; k++) { const t = (k + .5) / n, x = a + dx * t * t, y = b + dy * t * t, q = .19 - .08 * t; w.box(x - q, y - q, z + (H - .1) * k / n, x + q, y + q, z + (H - .1) * (k + 1) / n, k % 2 ? "#a88058" : "#94704a"); } w.shadow(a - .15, b - .15, a + .15, b + .15, 30, z, 1); w.shadowEllipse(a + dx, b + dy, .95, z); }
  function palmCrown(w, x, y, z, r) {
    const g = ["#4fae4a", "#3f9d47", "#5db84c"][Math.floor(r() * 3)], off = r() * .7, ops = [], fr = []; for (let k = 0; k < 9; k++) { const q = off + k / 9 * Math.PI * 2; fr.push([Math.cos(q), Math.sin(q), k]); }
    fr.sort((p, q) => (p[0] + p[1]) - (q[0] + q[1]));
    for (const [u, v, k] of fr) { const back = u + v < 0, S = [[.3, 2.4, .2], [.66, 3.6, .25], [1.02, 2, .25], [1.36, -2.2, .21], [1.62, -7.6, .15]]; for (const [d, zz, q] of back ? S.slice().reverse() : S) BX(ops, x + u * d - q, y + v * d - q, z + zz, x + u * d + q, y + v * d + q, z + zz + 2.8, k % 2 ? g : K.shade(g, .87)); }
    BX(ops, x - .2, y - .2, z, x + .2, y + .2, z + 5.6, K.tint(g, .12)); for (const [p, q] of [[.2, .05], [.02, .22]]) BX(ops, x + p - .1, y + q - .1, z - 2, x + p + .1, y + q + .1, z + 1.2, "#7a4f30");
    w.raw(ops, x - 1.7, y - 1.7, z + .1, x + 1.7, y + 1.7, z + 6);
  }
  function parasolTop(w, a, b, z, col) { for (const [r, h0, h1, c] of [[1.15, 0, 2.2, col], [.85, 2.2, 4.2, "#fff8ec"], [.5, 4.2, 6, col]]) { w.box(a - r, b - r * .6, z + h0, a + r, b + r * .6, z + h1, c); w.box(a - r * .6, b + r * .6, z + h0, a + r * .6, b + r, z + h1, c); w.box(a - r * .6, b - r, z + h0, a + r * .6, b - r * .6, z + h1, c); } w.box(a - .07, b - .07, z + 6, a + .07, b + .07, z + 8, "#efe6d0"); w.shadowEllipse(a, b, 1, z - 22); }
  function towel(w, a, b, z, c, s) { w.box(a - .38, b - .02, z + .05, a + .38, b + 1.5, z + .6, c, {deco: {top: [.2, .6, 1, 1.32].map(q => [a - .38, b + q, a + .38, b + q + .1, s])}}); }
  // the ore barge: a flat hull with heaps from the mine, gems in them
  function barge(w, a, b) {
    const z = -2.6, r = Pr.rnd("barge"); w.box(a - 1.1, b - 2.4, z, a + 1.1, b + 2.4, z + 7, "#7a4a34", {deco: {front: [[a - 1.1, z + 5, a + 1.1, z + 7, "#e0573f"]], right: [[b - 2.4, z + 5, b + 2.4, z + 7, "#e0573f"]], top: [[a - .92, b - 2.2, a + .92, b + 2.2, "#5a3a2a"]]}});
    for (let k = 0; k < 34; k++) { const t = k / 34 * 6.28 * 3, d = 1 - k / 34, x = a + Math.cos(t) * d * .62, y = b - .5 + Math.sin(t) * d * 1.2, q = .16 + r() * .1, zz = z + 7 + (1 - d) * 7; w.box(x - q, y - q, zz, x + q, y + q, zz + 2.6, k % 6 === 0 ? "!" + [GEMS[0], GEMS[1], GEMS[3], GEMS[4]][k / 6 % 4 | 0] : ["#7a6a60", "#6a5a52", "#8a7a6e"][k % 3]); }
    w.box(a - .5, b + 1.4, z + 7, a + .5, b + 2.1, z + 15, "#efe6d0", {deco: {front: [[a - .3, z + 10, a + .3, z + 13.4, "#5a7a90"]]}}); w.box(a - .62, b + 1.28, z + 15, a + .62, b + 2.22, z + 16.6, "#3f9ab0");
  }
  // a hut with a thatched roof that hangs over; dark door, a shutter
  function hut(w, i0, j0, i1, j1, z, col, NIGHT, bare) {
    const H = 21, d = K.shade(col, .8), slats = (p, q) => { const o = []; for (let a = p + .3; a < q; a += .3) o.push([a, z + 2, a + .04, z + H, d]); return o; }, m = (i0 + i1) / 2;
    w.box(i0 - .1, j0 - .1, z, i1 + .1, j1 + .1, z + 2, "#8a6a48", {shadow: 1}); w.box(i0, j0, z + 2, i1, j1, z + H, col, {deco: {front: [...slats(i0, i1), [m - .42, z + 2, m + .42, z + 17.6, "#4a3024"], [m - .34, z + 2, m + .34, z + 16.8, NIGHT ? "!#d88a52" : "#5e4030"]], right: bare ? slats(j0, j1) : [...slats(j0, j1), [(j0 + j1) / 2 - .4, z + 8, (j0 + j1) / 2 + .4, z + 15, "#4a3024"], [(j0 + j1) / 2 - .32, z + 8.8, (j0 + j1) / 2 + .32, z + 14.2, NIGHT ? "!#e8a068" : "#3a2a24"]]}});
    const n = 5, X = (i1 - i0) / 2 + .45, Y = (j1 - j0) / 2 + .45, cj = (j0 + j1) / 2; for (let k = 0; k < n; k++) { const f = 1 - k / (n + .4), c = k % 2 ? "#d9b878" : "#cda968", x = X * (k < 1 ? 1 : f + .12), y = Y * f, zz = z + H + k * 4; const fr = []; for (let a = m - x + .1; a < m + x; a += .34) fr.push([a, zz, a + .1, zz + 4, K.shade(c, .88)]); const ri = []; for (let b = cj - y + .1; b < cj + y; b += .34) ri.push([b, zz, b + .1, zz + 4, K.shade(c, .88)]); w.box(m - x, cj - y, zz, m + x, cj + y, zz + 4, c, {deco: {front: fr, right: ri}}); }
    if (NIGHT) w.halo(m, j1 + .1, z + 9, 24, "#ff9a60", .5);
  }
  function surfboard(w, a, b, z, col) { for (const [q, h0, h1] of [[.1, 0, 2], [.2, 2, 6], [.25, 6, 20], [.19, 20, 25], [.09, 25, 28]]) w.box(a - .06, b - q, z + h0, a + .06, b + q, z + h1, col, {deco: {right: [[b - .03, z + h0, b + .03, z + h1, col === "#fff1dc" ? "#e0573f" : "#fff8ec"]]}}); }
  function driftwood(w, a, b, z, ax, l) { const B = (u0, v0, h0, u1, v1, h1, c) => ax === "i" ? w.box(a + u0, b + v0, z + h0, a + u1, b + v1, z + h1, c) : w.box(a + v0, b + u0, z + h0, a + v1, b + u1, z + h1, c); B(-l / 2, -.15, 0, l * .16, .15, 4, "#cbb79a"); B(l * .16, -.11, .6, l / 2, .11, 3.6, "#bda788"); B(-l * .12, -.08, 4.02, l * .02, .06, 8, "#d6c4a8"); }
  function crab(w, a, b, z) { const c = "#e0573f"; w.box(a - .16, b - .12, z + .8, a + .16, b + .12, z + 3, c); for (const s of [-1, 1]) { w.box(a + s * .25 - .06, b + .06, z + 1.4, a + s * .25 + .06, b + .2, z + 3.8, "#ee6f52"); w.box(a + s * .07 - .02, b + .04, z + 3, a + s * .07 + .02, b + .08, z + 4.2, "#2a2433"); for (const q of [-.1, .02]) w.box(a + s * .22 - .05, b + q - .02, z, a + s * .22 + .05, b + q + .02, z + 1.2, "#b8402e"); } }
  function tuft(ops, a, b, z, r) { const n = 3 + Math.floor(r() * 3); for (let k = 0; k < n; k++) { const x = a + (r() - .5) * .5, y = b + (r() - .5) * .5, q = .05 + r() * .04; BX(ops, x - q, y - q, z, x + q, y + q, z + 3 + r() * 4, ["#6f9a48", "#83ad52", "#5f8c44"][k % 3]); } if (r() < .4) { const x = a + .1, y = b + .1; BX(ops, x - .08, y - .08, z + 3, x + .08, y + .08, z + 5.6, ["#ff8f7a", "#fff8ec", "#ff9ab0"][Math.floor(r() * 3)]); } }

  function fern(ops, a, b, z, q, r) { const L = .5 + q.r * .6, n = 7, off = r() * 6, c = ["#4f9f48", "#5fae4e", "#438f46"][Math.floor(r() * 3)], fr = []; for (let k = 0; k < n; k++) { const t = off + k / n * Math.PI * 2; fr.push([Math.cos(t), Math.sin(t), k]); } fr.sort((p, s) => p[0] + p[1] - s[0] - s[1]);
    for (const [u, v, k] of fr) { const S = [[.12, 3.6, .1], [.38, 6.4, .12], [.68, 5.6, .11], [.95, 2.4, .08]]; for (const [d, zz, w] of u + v < 0 ? S.slice().reverse() : S) BX(ops, a + u * d * L - w, b + v * d * L - w, z + zz - 1.6, a + u * d * L + w, b + v * d * L + w, z + zz + .8, k % 2 ? c : K.shade(c, .86)); } }
  // the ore's track: sleepers across, two rails, bending with the line
  function cartTrack(ops, L, zf, b0, b1) {
    const G = K.lit("#7d7888", [0, 0, 1]), S = K.lit("#6a4630", [0, 0, 1]), pts = []; for (let k = 1; k < L.length; k++) { const p = L[k - 1], q = L[k], l = Math.hypot(q[0] - p[0], q[1] - p[1]); for (let t = 0; t < l; t += .25) pts.push([p[0] + (q[0] - p[0]) * t / l, p[1] + (q[1] - p[1]) * t / l]); } pts.push(L[L.length - 1]);
    const N = pts.map((p, k) => { const a = pts[Math.max(0, k - 1)], b = pts[Math.min(pts.length - 1, k + 1)], l = Math.hypot(b[0] - a[0], b[1] - a[1]) || 1; return [(b[0] - a[0]) / l, (b[1] - a[1]) / l]; });
    const pt = (k, s, f = 0) => { const [a, b] = pts[k], [u, v] = N[k]; return P(a - v * s + u * f, b + u * s + v * f, zf(a, b) + (f ? 0 : .5)); };
    const on = k => pts[k][1] >= b0 && pts[k][1] < b1;
    for (let k = 1; k < pts.length - 1; k += 2) if (on(k)) ops.push(["p", [...pt(k, -.6, -.08), ...pt(k, .6, -.08), ...pt(k, .6, .08), ...pt(k, -.6, .08)], S, null, 0]);
    for (const s of [-.4, .4]) for (let k = 1; k < pts.length; k++) if (on(k) && on(k - 1)) ops.push(["p", [...pt(k - 1, s - .05), ...pt(k, s - .05), ...pt(k, s + .05), ...pt(k - 1, s + .05)], G, null, .3]);
  }
  function hammock(w, a, b, z, L) {
    const ops = [], n = 16, sag = u => z + 7.5 + 11 * u * u, y = u => .34 * (1 - Math.pow(Math.abs(u), 3) * .75), E = 1.28, X = u => a + u * E, col = k => k % 4 < 2 ? "#e0573f" : "#fff1dc";
    for (const s of [-1, 1]) for (const v of [-.8, .8]) ops.push(["l", ...P(a + s * E, b + y(1) * v, sag(1)), ...P(a + s * L, b, z + 23), "#8a6a48", .8, null, null]);
    for (let k = 0; k < n; k++) { const u = k / n * 2 - 1, v = (k + 1) / n * 2 - 1; ops.push(["p", [...P(X(u), b - y(u), sag(u) + 2), ...P(X(v), b - y(v), sag(v) + 2), ...P(X(v), b + y(v), sag(v)), ...P(X(u), b + y(u), sag(u))], K.lit(col(k), [0, 0, 1]), null, .5]); }
    for (let k = 0; k < n; k++) { const u = k / n * 2 - 1, v = (k + 1) / n * 2 - 1; ops.push(["p", [...P(X(u), b + y(u), sag(u) - 2.6), ...P(X(v), b + y(v), sag(v) - 2.6), ...P(X(v), b + y(v), sag(v)), ...P(X(u), b + y(u), sag(u))], K.lit(col(k), [0, 1, 0]), null, .4]); }
    w.raw(ops, a - 1.4, b - .34, z + 4, a + 1.4, b + .34, z + 20); w.shadowEllipse(a, b, .8, z);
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
    W.box(mid - tw / 2, j1, z + 43.6, mid + tw / 2, j1 + .18, z + 51, "#2f5a44", {deco: {front: [[mid - tw / 2, z + 43.6, mid + tw / 2, z + 44.4, "#d9a43a"], [mid - tw / 2, z + 50.2, mid + tw / 2, z + 51, "#d9a43a"]]},
      text: [{f: "front", a: mid, z: z + 45.6, t: "ASSAY OFFICE", s: 4.6, c: "!#f4e8c8", wt: 900, font: GAME}]});
    // on the counter: the ledger open, the scales (brass) with a gem in one pan, a desk lamp with a green shade
    const zc = CT + 1.4;
    W.box(i0 + .5, j1 - .44, zc, i0 + 1.5, j1 - .04, zc + .6, "#fff8ec", {deco: {top: [[i0 + .98, j1 - .44, i0 + 1.02, j1 - .04, "#c9bfae"], [i0 + .6, j1 - .3, i0 + .9, j1 - .27, "#8a8496"], [i0 + 1.1, j1 - .3, i0 + 1.4, j1 - .27, "#8a8496"]]}});
    const sx = i0 + 2.2, B0 = "#d9a43a";
    W.box(sx - .25, j1 - .36, zc, sx + .25, j1 - .1, zc + 1, B0); W.box(sx - .04, j1 - .26, zc + 1, sx + .04, j1 - .2, zc + 9, B0);
    W.box(sx - .62, j1 - .26, zc + 8.4, sx + .62, j1 - .2, zc + 9.2, B0);
    for (const a of [sx - .55, sx + .55]) { W.box(a - .01, j1 - .24, zc + 4.6, a + .01, j1 - .22, zc + 8.4, "#8a6a2a"); W.box(a - .22, j1 - .34, zc + 3.8, a + .22, j1 - .12, zc + 4.6, B0); }
    W.box(sx + .42, j1 - .3, zc + 4.6, sx + .62, j1 - .14, zc + 6, "!" + GEMS[0]);
    const lx = i1 - 1.1;
    W.box(lx - .15, j1 - .4, zc, lx + .15, j1 - .1, zc + .6, "#3a3550"); W.box(lx - .03, j1 - .28, zc + .6, lx + .03, j1 - .22, zc + 5.4, "#3a3550");
    W.box(lx - .25, j1 - .44, zc + 5, lx + .25, j1 - .06, zc + 7, "#2f7a4a");
    if (NIGHT) { W.box(lx - .19, j1 - .4, zc + 4.8, lx + .19, j1 - .1, zc + 5, "!#fff0b0"); W.halo(lx, j1 - .25, zc + 3.6, 12, "#ffe0a0", .7); }
  }

  /* where a fall lands in a lake: foam heaped round it, rings running out, a glow of spray */
  function splash(W, a, b, z, NIGHT, wet) {
    const r = Pr.rnd("splash"), c = NIGHT ? ["!#9fb8dc", "!#c4d8f0"] : ["!#e4f5ff", "!#ffffff"];
    for (let k = 0; k < 34; k++) { const t = r() * Math.PI * 2, d = .3 + r() * 1.25, u = a + Math.cos(t) * d * 1.15, v = b + Math.sin(t) * d * .8, q = .1 + r() * .16; if (v - q < b - .78 || !wet(u - q, v) || !wet(u + q, v + q)) continue; const hh = (1.5 - d) * 5 * r() + .8; W.box(u - q, v - q, z, u + q, v + q, z + Math.max(.6, hh), c[k % 2]); }
    for (const R of [1.9, 2.5]) for (let k = 0; k < 26; k++) { if (r() < .4) continue; const t = k / 26 * Math.PI * 2; if (b + Math.sin(t) * R * .8 - .05 < b - .78) continue; if (![-.2, .2].every(q => wet(a + Math.cos(t) * R + q, b + Math.sin(t) * R * .8))) continue; W.box(a + Math.cos(t) * R - .16, b + Math.sin(t) * R * .8 - .05, z, a + Math.cos(t) * R + .16, b + Math.sin(t) * R * .8 + .05, z + .2, NIGHT ? "!#6a94c8" : "!#bfe6ff"); }
    W.halo(a, b, z + 10, NIGHT ? 58 : 40, "#cfeaff", NIGHT ? .55 : .4);
  }
  /* a hot-air balloon drifting beside the island, a passenger waving; its burner glows at night */
  function balloon(bi, bj, bz, NIGHT, W) {
    const bal = new K.World(), cols = ["#e0473a", "#fff1dc", "#e0473a", "#fff1dc"];
    [[.5, 6], [.9, 7], [1.4, 8], [1.8, 9], [2.1, 10], [2.2, 12], [2.1, 10], [1.8, 8], [1.3, 6], [.6, 4]].reduce((z, [r, hh], k) => { bal.box(bi - r, bj - r, z, bi + r, bj + r, z + hh, cols[k % 4], {deco: {front: [[bi - .15, z, bi + .15, z + hh, "#f0a85a"]], right: [[bj - .15, z, bj + .15, z + hh, "#f0a85a"]]}}); return z + hh; }, bz);
    for (const [a, b] of [[-.75, -.75], [.75, -.75], [-.75, .75], [.75, .75]]) bal.box(bi + a - .03, bj + b - .03, bz - 44, bi + a + .03, bj + b + .03, bz + 3, "#3a3550");
    bal.box(bi - .25, bj - .25, bz - 44, bi + .25, bj + .25, bz - 38, NIGHT ? "!#ff9a3a" : "#ff9a3a");   // (its glow by night: the app's, so it drifts along with it; 6 Dec)
    bal.box(bi - .8, bj - .8, bz - 56, bi + .8, bj + .8, bz - 44, "#a8743a", {deco: {front: [[bi - .8, bz - 46, bi + .8, bz - 44.6, "#7a5428"], [bi - .8, bz - 52, bi + .8, bz - 51, "#7a5428"]], right: [[bj - .8, bz - 46, bj + .8, bz - 44.6, "#7a5428"]]}});
    bal.fig(B.person("marketing", 2), {pose: "wave", view: "SW", mood: "happy", zb: bz - 44}, bi, bj, bz - 55);
    const ops = []; for (const it of K.sortItems(bal.items)) for (const q of it.ops) ops.push(q);
    return ops;
  }

  const BW = window.BlockyWorld = window.BlockyWorld || {};
  BW.islands = Object.assign(BW.islands || {}, {harbour: {campus, NI, NJ, LANES}});
})();
