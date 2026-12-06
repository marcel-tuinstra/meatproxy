/* The campus (D22, D33) in Spel+ (D80): Y's lively little town on a floating island, built with the world kit
   (world-kit.js, world-props.js, world-ground.js). Driven by the World: a tower per provider with one storey per project
   (deep facades, no lift, a blade sign per storey), the Server room as a pavilion with a light strip per rack and an
   amber lamp by its door, and the quest pillar on the plaza that counts what waits for you. The rest is the town:
   streets with kerbs, sidewalks and zebras, a pond park, the mine and its assay office, trees of several kinds, shrubs,
   flower beds, ducks, squirrels and birds. With night set, the whole scene is lit by the moon and only real light
   sources glow (A8).
     BlockyWorld.campus(svg, {claude: [storey], chatgpt: [storey], waiting, quests, engine, racks, night})
   storey: {name, wait, kind: project|factory|chats, logo}. Positions in tiles (i, j), heights in units (z).

   The walkers' lanes (CampusRoads in Walking.swift) run on the sidewalks: keep these clear of anything standing. */
(function () {
  const K = window.WorldKit, Pr = window.Props, G = window.Ground, Bd = window.Build, B = window.BlockyCast, P = K.P, T = K.T;
  const FONTS = K.FONTS, GAME = FONTS.game, TEXT = FONTS.text, MONO = FONTS.mono;
  const f = v => (+v).toFixed(2);
  const esc = s => String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");

  /* the island and its streets (tiles) */
  const NI = 62, NJ = 50;
  const ROAD_I = 21, ROAD_J = 30;                 // the road along i starts at j 21, the one along j at i 30 (4 wide)
  /* where the walkers walk (Walking.swift, CampusRoads): lanes, and the loop round the crossing over its zebras */
  const LANES = [
    [[11, 19.6], [28.2, 19.6]], [[28.2, 20.4], [11, 20.4]],          // west: the north sidewalk
    [[35.4, 11.5], [35.4, 19.2]], [[34.6, 19.2], [34.6, 11.5]],      // north: the east sidewalk
    [[51, 26.4], [35.8, 26.4]], [[35.8, 25.6], [51, 25.6]],          // east: the south sidewalk
    [[28.6, 39], [28.6, 26.8]], [[29.4, 26.8], [29.4, 39]],          // south: the west sidewalk
    [[28.2, 19.2], [28.2, 26.8]], [[28.2, 26.8], [35.8, 26.8]], [[35.8, 26.8], [35.8, 19.2]], [[35.8, 19.2], [28.2, 19.2]]];
  const PROVIDERS = {
    claude: {name: "CLAUDE", i: 10, j: 6, w: 8, d: 6, door: 14.5, board: "#e0603a", mark: "#b8603d",
      col: {wall: "#e8916b", trim: "#f6c8a8", frame: "#a0563a", lobby: "#d07c5a", lobbyGlass: "#ffe2b0", fac: "#3b2f3a", facFrame: "#251c25", sill: "#f6c8a8", roof: "#8a5a50", base: "#6a4a42"}},
    chatgpt: {name: "CHATGPT", i: 38, j: 7, w: 7, d: 5, door: 41.5, board: "#1f9a7a", mark: "#2f8f7a",
      col: {wall: "#4fc0a0", trim: "#aaf0dc", frame: "#2a8070", lobby: "#3fa088", lobbyGlass: "#e6fff4", fac: "#29363a", facFrame: "#182225", sill: "#aaf0dc", roof: "#3a6a64", base: "#2a5a50"}}
  };
  /* a provider's mark as 7×7 pixels (D55): a spark for Claude, a rosette for ChatGPT, simplified, in the blocky style */
  const MARKS = {
    claude: ["x..x..x", ".x.x.x.", "..xxx..", "xxxxxxx", "..xxx..", ".x.x.x.", "x..x..x"],
    chatgpt: ["..xxx..", ".x...x.", "x.x.x.x", "x..x..x", "x.x.x.x", ".x...x.", "..xxx.."]
  };
  /* the mine's cliff: the right edge (i) straight from wj0 to wj1, its wall wallD deep; the portal at j portal, its
     ledge `ledge` below the island's rim */
  const MINE = {edge: 60, wj0: 7, wj1: 17, wallD: 92, portal: 12.6, ledge: 46};
  /* the assay office's clerk (original): bald with a grey walrus moustache, half-moon glasses, a mustard cardigan over
     a cream shirt; never in a hurry, rarely pleased. And the two miners: overalls, yellow hard hats. */
  const CLERK = {role: "clerk", skin: "#e8b896", hair: "#cfc8bf", hairStyle: "bald", top: "#c9962e", outfit: "cardigan", under: "#efe6d0", legs: "#5a5a6a", shoes: "#4a3424",
    brows: "#9a948f", extra: "glasses", glasses: "#3a2a20", moustache: "#cfc8bf", wide: 1.12, tall: .96};
  const MINERS = [
    {role: "miner", skin: "#a86a44", hair: "#2b1d24", hairStyle: "buzz", top: "#3a6ab0", outfit: "overalls", under: "#d9d4cf", legs: "#3a6ab0", shoes: "#3a2a20", brows: "#1a1116", hat: "hardhat", hatColor: "#FFD83D", hatTop: "#fff0a0", headlamp: true, beard: "#2b1d24", wide: 1.1},
    {role: "miner", skin: "#f2c4a0", hair: "#c9702a", hairStyle: "short", top: "#d9702a", outfit: "overalls", under: "#9aa3b4", legs: "#d9702a", shoes: "#3a2a20", brows: "#9a4a1a", hat: "hardhat", hatColor: "#FFD83D", hatTop: "#fff0a0", headlamp: true}];
  // named, so the app asks the art engine for their frames as {name} (engine.js figure)
  Object.assign(B.CAST, {clerk: CLERK, minerA: MINERS[0], minerB: MINERS[1]});
  const GEMS = ["#ff5a7a", "#3fd0e0", "#ffd04a", "#9a7cff", "#4ae08a", "#ff9a3a"];
  const PASTEL = ["#9fd0ff", "#b8f0c8", "#c8d8ff", "#ffe0b0", "#d8c8ff", "#c8f0f0"];
  const hash = s => { let h = 7; for (const c of String(s)) h = (h * 31 + c.charCodeAt(0)) >>> 0; return h; };

  function campus(svg, opts = {}) {
    const NIGHT = !!opts.night;
    window.__NIGHT = NIGHT;
    try { return build(svg, opts, NIGHT); } finally { window.__NIGHT = false; }
  }

  function build(svg, opts, NIGHT) {
    const th = {grass: ["#5cb04e", "#55a648"], flowers: ["#ff6a8a", "#ffd04a", "#b07cf0", "#fff8ec"], walk: "#d4c9b6", joint: "#b8ac98", kerb: "#ece4d4", road: "#565a6e", line: "#f2e6c4",
      path: "#e0c890", plaza: ["#e8d8bc", "#dccaa8"], edge: "#8a6440", stone: "#9a8e80", yard: ["#8a8c9c", "#80828f"],
      strata: [[-24, "#8c6242"], [-44, "#80583c"], [-72, "#8e7a66"], [-106, "#7e6c5e"], [-150, "#6e6058"], [-210, "#605650"], [-9999, "#524a46"]]};
    const W = new K.World();
    /* ---------- the map ---------- */
    const m = G.map(NI, NJ);
    G.island(m, {round: 11, wobble: 2});
    G.road(m, "i", ROAD_I, 6, 57); G.road(m, "j", ROAD_J, 6, 45);
    // the road ends turn round a little island of grass: every road ends somewhere with a reason (A2)
    for (const [ci, cj] of [[5.5, 23], [57, 23], [32, 5.5], [32, 45]]) { m.disc(ci, cj, 5.4, 5.4, "walk", ["grass", "walk"]); m.disc(ci, cj, 4.2, 4.2, "road"); m.disc(ci, cj, 1.7, 1.7, "grass"); }
    m.each((i, j, t, mt) => { if (t === "road" && (!mt.axis || (i >= ROAD_J && i < ROAD_J + 4 && j >= ROAD_I && j < ROAD_I + 4))) mt.junction = true; });
    // zebras right at the mouths of the crossing, where the walkers' loop goes over
    G.crossing(m, "i", ROAD_I, 28); G.crossing(m, "i", ROAD_I, 34); G.crossing(m, "j", ROAD_J, 19); G.crossing(m, "j", ROAD_J, 25);
    // forecourts from each door to the sidewalk, the plaza, the server yard and its path, the path to the assay office
    m.rect(11, 12, 18, 19, "plaza"); m.rect(39, 12, 45, 19, "plaza");
    m.rect(36, 27, 49, 39, "plaza");
    m.rect(51, 28, 59, 38, "yard"); m.rect(49, 35, 51, 37, "path");
    m.rect(51.6, 10, 53.4, 18, "path", null, ["grass"]);
    // the cliff under the mine: the island's right edge runs straight there, so the portal has a flat wall
    for (let j = MINE.wj0; j <= MINE.wj1; j++) { m.set(MINE.edge + 1, j, "void"); if (m.get(MINE.edge, j) === "void") m.set(MINE.edge, j, "grass"); }
    // the duck pond and the path round it
    m.disc(15, 36, 6, 4.4, "water");
    m.each((i, j, t) => { const a = (i + .5 - 15) / 8.2, b = (j + .5 - 36) / 6.4, r = Math.hypot(a, b); if (t === "grass" && r > .87 && r <= 1.04) m.set(i, j, "path"); });
    m.rect(23, 27, 25, 32, "path", null, ["grass"]); m.rect(9, 27, 11, 30, "path", null, ["grass"]); m.rect(36, 39, 38, 46, "path", null, ["grass"]);
    G.terrain(W, m, th);
    G.underside(W, m, th, {lin: 24, maxD: 380, vines: "#3f9a52", spikes: [[30, 30, 9, 100], [44, 22, 7, 80], [18, 36, 7, 70]],
      walls: [[MINE.edge, MINE.wj0, MINE.edge, MINE.wj1, MINE.wallD]]});
    const h = (i, j) => W.h(i, j);
    const kind = (i, j) => m.get(Math.floor(i), Math.floor(j));

    /* ---------- objects: each its own sprite in the app, sorted with the walkers ---------- */
    const objs = [];
    // fn draws into a world of its own; o: {id, solid: false (people walk under it: nothing, they never do), alpha}
    const obj = (fn, o = {}) => {
      const sub = new K.World();
      const ret = fn(sub);
      if (!sub.items.length) { W.adopt(sub); return ret; }
      const it = K.World.merge(sub);
      it.id = o.id || null; it.alpha = o.alpha; it.layer = o.layer || 0;
      objs.push(it);
      W.adopt(sub);
      return ret;
    };
    // people who live on the campus (D84): the app gives them a loop of poses, so they wave, sip, read and doze
    const npcs = [];
    const npc = (role, seed, pose, view, i, j, z, mood) => { npcs.push({role, seed: String(seed), pose, view, i, j, z, mood: mood || "calm"}); spot(pose, i, j, z, view); };
    /* what they go and do (the app walks them there, CampusLocals): an act (sit, queue, ducks, …), where they do it (i, j at
       height z), the way they face, and where they stand before they sit down (ai, aj: clear of what they sit on). A
       spot where someone already stands from the start is not added twice. */
    const spots = [], critters = [];
    const spot = (act, i, j, z, view, ai = i, aj = j) => { if (!spots.some(s => Math.hypot(s.i - i, s.j - j) < .3)) spots.push({act, i, j, z, view, ai, aj}); };
    // the two seats of a bench (Pr.bench): along i it faces +j (SW), along j it faces +i (SE); you sit down from its front
    const seats = (a, b, z, face, L) => {
      // two sitters side by side, both on the bench: not a third into each other, nor off its ends (6 Dec)
      const d = L * .28;
      for (const s of [-d, d]) face === "SW" ? spot("sit", a + s, b, z + 3.2, "SW", a + s, b + .7) : spot("sit", a - .05, b + s, z + 3.2, "SE", a + .7, b + s);
    };
    // a prop only where the ground suits it (never on a road, in the pond or off the island)
    const on = (i, j, kinds = ["grass", "walk", "plaza", "path", "yard"]) => kinds.includes(kind(i, j));

    /* ---------- the towers: deep facades, no lift (A10); a blade sign per storey ---------- */
    const storeys = [], towers = [], labels = [], topParts = [], footprints = {}, streams = {};
    const tp = (id, markup) => topParts.push({id, markup});
    for (const prov of ["claude", "chatgpt"]) {
      const S = PROVIDERS[prov], list = opts[prov] || [];
      const z = h(S.i + 3, S.j + S.d + 1);
      // many projects: lower storeys, so a tall tower stays on the campus
      const H = list.length <= 6 ? 40 : Math.max(30, 40 - (list.length - 6) * 2.5);
      const t = obj(w => tower(w, prov, S, list, z, H, NIGHT), {id: "building:" + prov});
      footprints["building:" + prov] = [S.i - .3, S.j - .3, S.i + S.w + .3, S.j + S.d + .3];
      t.storeys.forEach((s, k) => storeys.push({building: prov, index: k, kind: list[k].kind || "project", faces: s.faces, windows: s.windows, mount: s.mount}));
      towers.push({building: prov, antenna: t.antenna, chimney: t.chimney, empty: list.length === 0});
      // each blade twice: its name (readable from tower zoom on) and its floor number (what reads across the campus)
      t.blades.forEach((bl, k) => { tp(`plaque:${prov}:${k}`, bl.markup); tp(`plaquenum:${prov}:${k}`, bl.num); labels.push({building: prov, rect: bl.rect}); });
      // the way a deploy's packets go: out of the door, down the forecourt, along the sidewalks to the Server room
      streams[prov] = prov === "claude" ? [[S.door, S.j + S.d + .6], [S.door, 25.6], [47.6, 25.6], [47.6, 36], [52.3, 36], [52.3, 34.8]]
        : [[S.door, S.j + S.d + .6], [S.door, 20.4], [47.6, 20.4], [47.6, 36], [52.3, 36], [52.3, 34.8]];
      // a lamp each side of the forecourt
      for (const a of [S.i + 1.2, S.i + S.w - .8]) if (on(a, S.j + S.d + 4.6)) obj(w => Pr.lamp(w, a, S.j + S.d + 4.6, h(a, S.j + S.d + 4.6), {post: "#3a3550", glass: "#fff0c0"}));
    }

    /* ---------- the Server room: a pavilion, racks behind a glass front, a lamp by the door (A5) ---------- */
    const racksIn = (opts.racks || []).slice(0, 6), nR = 6;
    const zs = h(55, 32), si0 = 51.6, sj0 = 28.5, si1 = 58.6, sj1 = 34.5;
    const rackGeo = [];
    for (let k = 0; k < nR; k++) { const a = si0 + .85 + k * .9; rackGeo.push({i0: a, i1: a + .7, j0: sj1 - 1.6, j1: sj1 - .55, z0: zs + 1.2, z1: zs + 32}); }
    obj(w => serverRoom(w, {zs, si0, sj0, si1, sj1, racks: racksIn, rackGeo, NIGHT}), {id: "building:engine"});
    obj(w => serverFront(w, {zs, si0, sj0, si1, sj1}), {id: "engine:front"});
    footprints["building:engine"] = [si0 - .1, sj0 - .1, si1 + .6, sj1 + .2];
    // each rack's light strip (r 1, the state) and its row of activity lights (r 0), on its front face, for the app to light
    const racks = [], rackPanels = [];
    // where someone squats to work on a rack (D87): inside, right in front of it, on the floor
    const rackSpots = rackGeo.map(g => ({i: (g.i0 + g.i1) / 2, j: sj1 - .24, z: zs + 1.2, i0: g.i0, i1: g.i1, front: g.j1, z0: g.z0}));
    rackGeo.forEach((g, c) => {
      const q = (a0, a1, z0, z1) => [P(a0, g.j1, z0), P(a1, g.j1, z0), P(a1, g.j1, z1), P(a0, g.j1, z1)];
      racks.push({c, r: 1, pts: q(g.i0 + .06, g.i1 - .06, g.z0 + 25.2, g.z0 + 26.4)});
      racks.push({c, r: 0, pts: q(g.i1 - .16, g.i1 - .08, g.z0 + 4, g.z0 + 20)});
      rackPanels.push({pts: q(g.i0, g.i1, g.z0, g.z1), box: [g.i0, g.i1, g.j1, g.z0, g.z1]});
    });
    // the lamp on its bracket by the door: lit by the app, amber when a server needs a look
    const lamp = {i0: si0 + .51, j0: sj1 + .29, z0: zs + 36.2, i1: si0 + .79, j1: sj1 + .57, z1: zs + 39.2};
    const beacon = {pts: [P(lamp.i0, lamp.j0, lamp.z1), P(lamp.i1, lamp.j0, lamp.z1), P(lamp.i1, lamp.j0, lamp.z0), P(lamp.i1, lamp.j1, lamp.z0), P(lamp.i0, lamp.j1, lamp.z0), P(lamp.i0, lamp.j1, lamp.z1)], at: P((lamp.i0 + lamp.i1) / 2, lamp.j1, (lamp.z0 + lamp.z1) / 2)};
    // the yard: a fence along the front and the right, the gate on the path, a bench, a bike, a bin
    obj(w => Pr.fence(w, 51, 38.4, 53.6, 38.4, zs, "#9aa3b4", 9)); obj(w => Pr.fence(w, 55.4, 38.4, 59.4, 38.4, zs, "#9aa3b4", 9));
    for (let b = 27.6; b < 38.4; b += 3.6) obj(w => Pr.fence(w, 59.4, b, 59.4, Math.min(38.4, b + 3.6), zs, "#9aa3b4", 9));
    obj(w => Pr.bench(w, 57.2, 36.8, zs, {face: "SW", len: 1.8})); obj(w => Pr.bike(w, 55.2, 37.4, zs, {col: "#3f6fd8", face: "SE"})); obj(w => Pr.bin(w, 58.8, 35.4, zs, "#3a6a4a"));

    /* ---------- the plaza: the quest pillar in its fountain (A3), café tables, string lights ---------- */
    const zp = h(42, 33), ci = 42, cj = 32.5, waiting = opts.waiting || 0, quests = (opts.quests || []).slice(0, 2);
    obj(w => pillar(w, ci, cj, zp, waiting, quests, NIGHT), {id: "fountain"});
    // where each jet leaves the column and where it lands in the basin (art units): the app sends droplets along them
    const jets = [[0, 1], [1, 0], [0, -1], [-1, 0]].map(([di, dj]) => [P(ci + di * 1.2, cj + dj * 1.2, zp + 8), P(ci + di * 2.5, cj + dj * 2.5, zp + 4)]);
    const hits = {fountain: [[ci - 3, cj - 1.4, ci + 3, cj + 1.4, zp + 4], [ci - .9, cj - .9, ci + .9, cj + .9, zp + 42], [ci - .3, cj - .3, ci + .3, cj + .3, zp + 80]]};
    footprints.fountain = [ci - 3, cj - 3, ci + 3, cj + 3];
    for (const [a, b] of [[37.4, 28.2], [46.6, 28.2], [37.4, 37.6], [46.6, 37.6]]) obj(w => Pr.bed(w, a - .8, b - .8, a + .8, b + .8, zp, ["#ff6a8a", "#ffd04a", "#b07cf0"], "#b9a88e", a + b));
    for (const [a, b] of [[37, 33.4], [47, 31.6]]) { obj(w => Pr.bench(w, a, b, zp, {face: "SE", len: 2})); seats(a, b, zp, "SE", 2); }
    for (const [a, b, u] of [[38.2, 30.2, "#e0473a"], [44.4, 37.8, null], [46, 29.6, "#3fae6a"]]) { obj(w => Pr.cafeTable(w, a, b, zp, {umbrella: u, stools: [[a - .75, b], [a, b + .75]]})); if (a === 46) spot("mug", a + 1.35, b, zp, "NW"); }   // (the red one has the fountain there, the blue one a bed; 6 Dec: the blue one stands in the plaza's busiest walk, and its parasol swallowed everyone passing behind it, a pigeon on the rim too, so it has none)
    stringLights(W, obj, [[36.4, 27.4], [47.6, 27.4], [47.6, 38.4], [36.4, 38.4]], zp, NIGHT);
    // bikes at a rack on the plaza's edge
    for (const [k, c] of [[0, "#e0473a"], [1, "#3f6fd8"], [2, "#3fae6a"]]) obj(w => { Pr.bike(w, 36.6, 29.4 + k * 1.4, zp, {col: c, face: "SE"}); w.box(36.4, 29.4 + k * 1.4 - .03, zp, 36.48, 29.4 + k * 1.4 + .03, zp + 9, "#9aa3b4"); w.box(36.4, 29.4 + k * 1.4 - .03, zp + 8.2, 37.1, 29.4 + k * 1.4 + .03, zp + 9, "#9aa3b4"); });
    // the food truck by the plaza, parked against the kerb with its hatch to the sidewalk: the vans drive past it in the
    // other lane (its awning and its menu board stay out of their way)
    obj(w => Pr.foodTruck(w, 40.2, 23.5, -1.4, {name: "TACO BYTE", font: GAME}), {id: "foodtruck"});
    // its roof vent steams (the app): where (art units), and what it sits on
    const vents = [{at: P(40.25, 23.45, -1.4 + 38.5), on: "foodtruck"}];
    for (const [a, b, o] of [[41.0, 28.6, {pose: "idle", view: "NE"}], [39.9, 28.8, {pose: "mug", view: "NE"}], [45.6, 34.2, {pose: "wave", view: "SW", mood: "happy"}], [40.2, 36.6, {pose: "read", view: "SE"}], [38.4, 36.4, {pose: "mug", view: "SW"}]])
      npc(["pm", "tester", "devops", "dev", "designer"][Math.floor(a + b) % 5], Math.floor(a * 3 + b), o.pose, o.view, a, b, zp, o.mood);
    npc("sales", 7, "sit", "SE", 36.95, 33.92, zp + 3.2);
    // round the fountain, looking at the quest pillar
    for (const [a, b, v] of [[43.2, 29, "SW"], [38.4, 33.4, "SE"], [45.6, 32.5, "NW"], [42, 36, "NE"]]) spot("look", a, b, zp, v);

    /* ---------- streets: lamps, trees of several kinds, a bus shelter, signs, vans ---------- */
    const kinds = ["maple", "cherry", "oak", "poplar"];
    let kk = 0;
    const streetTree = (a, b, pit) => { if (!on(a, b)) return; obj(w => { if (pit) Pr.treePit(w, a, b, h(a, b)); Pr.tree(w, kinds[kk++ % 4], a, b, h(a, b), .62, a * 3 + b); }); };
    for (let a = 8; a <= 55; a += 3.5) {
      if (a > 25 && a < 38) continue;
      // north side: on the sidewalk east of the crossing; west of it the walkers use the sidewalk, so the trees stand on the verge
      if (!((a >= 10 && a <= 19) || (a >= 37 && a <= 46))) a < 30 ? streetTree(a, 17.4, false) : streetTree(a, 19.5, true);
      // south side: on the sidewalk west of the crossing; east of it the plaza and the walkers' sidewalk
      if (a < 30 && Math.abs(a - 22) >= 2) streetTree(a, 26.5, true);
      if (a > 50) streetTree(a, 28.4, false);
    }
    for (let b = 8; b <= 43; b += 3.5) {
      if (b > 16 && b < 29) continue;
      if (b < 20) { streetTree(28.5, b, true); streetTree(37.6, b, false); }
      else { streetTree(26.6, b, false); if (b > 40) streetTree(35.5, b, true); }
    }
    const lampTops = [];
    const streetLamp = (a, b) => { if (on(a, b)) lampTops.push(obj(w => Pr.lamp(w, a, b, h(a, b), {post: "#3a3550", glass: "#fff0c0"}))); };
    for (let a = 9.7; a <= 55; a += 7) { if (a > 26 && a < 37) continue; streetLamp(a, a < 30 ? 18.7 : 20.6); streetLamp(a + 3.5, a > 30 ? 25.15 : 25.4); }
    for (let b = 9.7; b <= 43; b += 7) { if (b > 17 && b < 29) continue; streetLamp(b < 20 ? 29.6 : 27.8, b); streetLamp(b < 20 ? 34.15 : 34.4, b + 3.5); }
    const perch = (k, o) => { const t = lampTops[k % lampTops.length]; if (t) obj(w => Pr.bird(w, ...t.top, o), {id: "bird:perch:" + k + (o.dir === "SE" ? ":SE" : "")}); };
    perch(2, {kind: "pigeon"}); perch(5, {kind: "robin", dir: "SE"}); perch(9, {kind: "sparrow"});
    obj(w => { Pr.shelter(w, 22, 26.2, 1.6, {band: "#FFD83D"}); }); for (const a of [21.6, 22.5]) spot("sit", a, 26, 1.6 + 3.6, "SW", a, 27.05); npc("marketing", 7, "sit", "SW", 21.6, 26, 1.6 + 3.6);
    obj(w => Pr.streetSign(w, 27.4, 18.8, 1, "Quest St", {font: GAME, bg: "#2f5a8a"})); obj(w => Pr.streetSign(w, 35.4, 27.6, zp, "Pixel Ave", {font: GAME, bg: "#2f5a8a", face: "SE"}));   // (a tile off the string lights' corner post: both reach as high)
    for (const [a, b] of [[26.6, 20.86], [37.4, 25.14], [29.4, 16.6], [34.6, 27.4]]) obj(w => Pr.bollard(w, a, b, 1.6, "#3a3550"));
    obj(w => Pr.hydrant(w, 23.4, 20.88, 1.6)); obj(w => Pr.postBox(w, 46.4, 20.4, 1.6)); obj(w => Pr.bin(w, 20, 19.12, 1.6, "#3a6a4a")); obj(w => Pr.bin(w, 34.4, 38, 1.6, "#3a6a4a"));
    // the vans drive (the app): each along its road, the way it faces, from one turning circle to the other. Along i in
    // the lane clear of the food truck (j 22), along j in the lane at i 31. Where each is drawn (at), its lane, the
    // stretch it drives (from, to, in tiles along its axis: it fades in and out short of the turning circles' grass), its
    // length
    const cars = [];
    const car = (k, axis, at, lane, len, o) => {
      const [a, b] = axis === "i" ? [at, lane] : [lane, at];
      obj(w => Pr.van(w, a, b, -1.4, {...o, len, face: axis === "i" ? "SE" : "SW", drives: true}), {id: "car:" + k});
      // where it may park at the kerb (its middle): clear of the zebras (i 28–30 and 34–36, j 19–21 and 25–27), the
      // junction, the hydrant (i 23.4) and the turning circles; the POST van's by the post box
      cars.push({id: "car:" + k, axis, at, lane, len, from: 8, to: axis === "i" ? 53.2 : 41.2, bays: axis === "i" ? [14, 45.5] : [13.5, 34]});
    };
    car(0, "i", 16, 22, 3.2, {logo: "POST", col: "#f2efe6", stripe: "#e0473a", font: GAME});
    car(1, "j", 36, 31, 2.6, {col: "#ffd04a", stripe: "#2a2433", h: 22});
    car(2, "i", 48, 22, 2.6, {col: "#5ab0e0", stripe: "#fff8ec", h: 22});

    /* ---------- the mine and the assay office (the self-improving loop): in the small park east of the
       ChatGPT building. A headframe over a shaft at the park's edge, the portal in the cliff below it with a ledge, rails
       and an ore cart, and a small office where a clerk weighs what the dig brings up: one gem on the shelf per lesson you
       kept. The mine is dark and still between digs; while one runs the portal lamp is lit (the app adds the miners). */
    const mineIn = opts.mine || {}, digging = !!mineIn.digging, lessons = Math.max(0, Math.min(12, mineIn.lessons | 0));
    const mine = {};
    { const z = h(52, 8);
      const O = {i0: 49.6, j0: 7.4, i1: 54.6, j1: 10.2, z};
      obj(w => assayOffice(w, O, lessons, NIGHT), {id: "building:office"});
      obj(w => officeFront(w, O, NIGHT), {id: "office:front"});
      footprints["building:office"] = [O.i0 - .1, O.j0 - .1, O.i1 + .1, O.j1 + .4];
      // the clerk at the counter, seated, facing you (the app stands them between the office and its front)
      mine.clerk = {i: O.i0 + 2.9, j: O.j1 - .78, z: z + 6, view: "SW", pose: "typeB", cast: CLERK, name: "clerk"};
      const F = {i0: 58.2, j0: 5.8, i1: 60, j1: 7.6, z};
      const top = obj(w => headframe(w, F), {id: "building:mine"});
      // the wheel in four turns of its spokes (they repeat every eighth of a turn): the app shows one at a time while a
      // dig runs, the first when it does not
      for (let k = 0; k < 4; k++) obj(w => sheave(w, F, k / 4 * Math.PI / 4), {id: k ? "mine:wheel:" + k : "mine:wheel"});
      footprints["building:mine"] = [F.i0 - 1.8, F.j0 - .2, F.i1 + .2, F.j1 + .2];
      const zL = -12 - MINE.ledge, pj = MINE.portal;
      obj(w => minePortal(w, MINE.edge + 1, pj, zL, digging, NIGHT), {id: "mine:portal"});
      obj(w => oreCart(w, MINE.edge + 1.2, pj + 2.2, zL), {id: "mine:cart"});
      mine.wheel = P((F.i0 + F.i1) / 2, (F.j0 + F.j1) / 2 + .04, z + top.wheelZ);
      mine.portal = {i: MINE.edge + 1, j: pj, z: zL};
      // where the miners work while a dig runs: in the portal, and by the cart on the ledge
      mine.spots = [{i: MINE.edge + 1.3, j: pj - .3, z: zL, view: "SE", pose: "crouchPull", cast: MINERS[0], name: "minerA"}, {i: MINE.edge + 1.75, j: pj + 1.3, z: zL, view: "SW", pose: "crouch", cast: MINERS[1], name: "minerB"}];
      // the cart's run along the ledge, from the portal to the ledge's end
      mine.cartRun = [[MINE.edge + 1.2, pj + 2.2, zL], [MINE.edge + 1.2, pj - 2.6, zL]];
      hits["building:mine"] = [[F.i0 - 1.8, F.j0 - .2, F.i1 + .2, F.j1 + .2, z + 112], [MINE.edge + .9, pj - 3, MINE.edge + 2.4, pj + 3.4, zL + 40, zL - 6]];
      hits["building:office"] = [[O.i0, O.j0, O.i1, O.j1 + .2, z + 68]];
      // at the office's counter: asking the clerk how the dig went
      spot("ask", 52.7, O.j1 + .7, z, "NE");
      // the park round them: trees and beds in the corners, a bench, a lamp by the path; the squirrel and the robin stay
      for (const [k2, a, b, sc] of [["cherry", 48.2, 4.6, .8], ["oak", 48.2, 12.6, .8], ["apple", 58.4, 15.4, .7]]) if (on(a, b)) obj(w => Pr.tree(w, k2, a, b, h(a, b), sc));
      for (const [a, b, c] of [[50.6, 11.8, ["#ff6a8a", "#fff8ec"]], [55.4, 13.6, ["#ffd04a", "#b07cf0"]]]) obj(w => Pr.bed(w, a - .8, b - .5, a + .8, b + .5, h(a, b), c, "#b9a88e", a));
      obj(w => Pr.bench(w, 49.4, 15.6, h(49, 15), {face: "SE", len: 1.6})); seats(49.4, 15.6, h(49, 15), "SE", 1.6); obj(w => Pr.lamp(w, 54.2, 15.8, h(54, 15), {post: "#3a3550", glass: "#fff0c0"}));
      obj(w => Pr.squirrel(w, 48.2, 4.76, h(48, 4) + 8, {on: "trunkF"}), {id: "squirrel:trunk:park"}); obj(w => Pr.bird(w, 49.4, 15.6, h(49, 15) + 13.4, {kind: "robin", dir: "SE"}), {id: "bird:park:SE"}); }

    /* ---------- the pond park: ducks, an island with a bridge, groves, hedges, beds, a picnic ---------- */
    const waterT = []; m.each((i, j, t) => { if (t === "water") waterT.push([i, j]); });
    Pr.water(W, waterT, -2.4, "#3a82c8");
    obj(w => { w.box(14, 35, -5, 16.4, 37, 1, "#5cb04e", {deco: {top: [[14.2, 35.2, 16.2, 36.8, "#55a648"]]}}); Pr.tree(w, "cherry", 15.2, 36, 1, .6); });
    obj(w => Pr.duck(w, 15.2, 38.1, -2.4, {white: true, swims: true}), {id: "duck:SW:island"});
    obj(w => bridge(w, 16.2, 21.8, 35.6));
    for (const [a, b, n] of [[9.4, 34, 6], [19.6, 38.6, 5], [11, 39.4, 5]]) obj(w => Pr.reeds(w, a, b, -2.4, n));
    for (const [a, b, fl] of [[11.4, 34.4, 1], [18.6, 36.8, 0], [12.6, 38.4, 1], [17.4, 33.4, 0]]) obj(w => Pr.lily(w, a, b, -2.3, fl));
    const duckSpots = [[11.8, 35.6, {}], [13, 37.8, {white: true, dir: "SE"}], [18.4, 38, {dir: "SE"}], [17.2, 34.4, {}], [10.4, 37.4, {white: true}]];
    for (const [k, [a, b, o]] of duckSpots.entries()) obj(w => Pr.duck(w, a, b, -2.4, {...o, swims: true}), {id: "duck:" + (o.dir || "SW") + ":" + k});
    // how far each duck may paddle round its spot (tiles), so it never touches the bank, the islet, the bridge, the reeds
    // or another duck: the largest round that stays on water with room to spare, and clear of the others' rounds
    const ducks = swimRounds([[15.2, 38.1, "duck:SW:island"], ...duckSpots.map(([a, b, o], k) => [a, b, "duck:" + (o.dir || "SW") + ":" + k])],
      waterT, [[14, 35, 16.4, 37], [16.2, 34.9, 21.8, 36.6], [9, 33.6, 9.8, 34.4], [19.2, 38.2, 20, 39], [10.6, 39, 11.4, 39.8]]);
    const grove = [["cherry", 4.6, 30.4, 1], ["cherry", 6.4, 33.4, .9], ["maple", 4.2, 37.6, 1], ["maple", 7.2, 42.6, .95], ["apple", 11, 44.4, .9], ["apple", 14, 45.2, .85], ["poplar", 25.4, 46.2, 1], ["poplar", 24.2, 43.4, 1], ["cherry", 25.4, 39.2, .9], ["oak", 24.8, 35.6, 1], ["birch", 21.4, 30.4, 1], ["pine", 4, 26.6, .9],
      ["pine", 5.6, 8.4, 1], ["pine", 4.2, 12.2, .9], ["maple", 6.8, 15.6, .9], ["oak", 21.4, 8.6, 1], ["cherry", 23.6, 12.4, .85], ["apple", 21.8, 15.2, .8], ["birch", 37.2, 4.6, .8], ["maple", 47, 15.6, .8],
      ["oak", 53, 17.8, .9], ["cherry", 56.6, 16.6, .85], ["poplar", 60.4, 26, 1], ["maple", 54.6, 42.4, .9], ["cherry", 50.6, 44, .85], ["oak", 43.6, 44.4, .9], ["apple", 40, 44.2, .8], ["poplar", 46, 42.2, 1], ["pine", 26.4, 2.6, .8], ["pine", 9.2, 21, .9]];
    for (const [k2, a, b, s] of grove) if (on(a, b, ["grass"])) obj(w => Pr.tree(w, k2, a, b, h(a, b), s));
    obj(w => Pr.hedge(w, 3, 28.2, 9, 28.6, 1, 8)); obj(w => Pr.hedge(w, 12, 28.2, 22, 28.6, 1, 8)); obj(w => Pr.hedge(w, 3, 28.6, 3.4, 33, 1, 8));
    for (const [a, b, c] of [[8.2, 30.4, ["#ff6a8a", "#fff8ec"]], [21.6, 33.6, ["#ffd04a", "#ff8a2a"]], [6.6, 39.6, ["#b07cf0", "#ff6a8a"]]]) obj(w => Pr.bed(w, a - 1, b - .7, a + 1, b + .7, 1.15, c, "#b9a88e", a));
    for (const [a, b] of [[25.4, 30.2], [8.6, 44.6], [17.4, 44.6], [3.6, 35.6], [21.2, 44.2], [48.6, 41.8], [57.8, 20.6], [24.4, 16.4], [7.4, 17.8], [44.2, 40.6]]) if (on(a, b, ["grass"])) obj(w => Pr.shrub(w, a, b, h(a, b), .9, "#3f9a52", ["#ff6a8a", "#ffd04a", null][Math.floor(a) % 3]));
    for (const [a, b, face] of [[15, 30.6, "SW"], [8, 36, "SE"], [15, 41.4, "SW"]]) { obj(w => Pr.bench(w, a, b, h(a, b), {face, len: 1.9})); seats(a, b, h(a, b), face, 1.9); }
    for (const [a, b] of [[10.6, 30.4], [23.4, 38.6], [9.6, 41.6]]) obj(w => Pr.lamp(w, a, b, h(a, b)));
    obj(w => { w.box(5.2, 45.4, 1, 7.2, 46.8, 1.4, "#e0473a", {deco: {top: [[5.2, 45.9, 7.2, 46.1, "#fff8ec"], [5.7, 45.4, 5.9, 46.8, "#fff8ec"], [6.5, 45.4, 6.7, 46.8, "#fff8ec"]]}}); w.box(6.4, 46.2, 1.4, 6.9, 46.6, 4.4, "#a8743a"); });
    spot("sit", 5.6, 45.9, 1.4, "SE", 4.75, 45.9); spot("sit", 6.5, 45.5, 1.4, "SW", 6.5, 44.8);
    // on the pond's bank, watching the ducks
    for (const [a, b, v] of [[11.6, 31.4, "SW"], [12.4, 40.7, "NE"]]) spot("ducks", a, b, h(a, b), v);
    npc("designer", 5, "sit", "SE", 5.6, 45.9, 1.4); npc("pm", 9, "sit", "SW", 6.5, 45.5, 1.4);
    npc("dev", 8, "sit", "SW", 14.6, 30.6, h(14, 30) + 3.2);
    npc("lead", 2, "point", "NW", 18.6, 41.6, h(18, 41));
    npc("marketing", 5, "wave", "SW", 10.2, 28.6, h(10, 28), "happy");
    // (6 Dec: clear of the forecourt and street lamps, which stood across their middle from in front)
    npc("researcher", 2, "read", "SE", 12.4, 17.6, h(12, 17));
    npc("lead", 3, "mug", "SW", 42, 16.4, h(42, 16));
    // (6 Dec: the first climber moved from the cherry by the hedge, whose trunk its own blossom and the next cherry hide, to the birch: a white trunk, bare up to the crown)
    const squirrels = [[21.4, 30.52, 6, {on: "trunkF"}], [24.82, 35.6, 8, {on: "trunkR"}], [13.4, 43.2, 1.15, {dir: "SW"}], [21.2, 9.6, 1, {dir: "SE"}], [7.8, 46.6, 1, {dir: "SW"}]];
    // where a squirrel on the ground darts (the app: 0.7 tile the way it faces, and back): people walk round it
    for (const [a, b, , o] of squirrels) if (!o.on) critters.push(o.dir === "SE" ? [a - .2, b - .2, a + .95, b + .2] : [a - .2, b - .2, a + .2, b + .95]);
    for (const [k, [a, b, z, o]] of squirrels.entries()) obj(w => Pr.squirrel(w, a, b, z + (z > 2 ? h(a, b) - 1 : 0), o), {id: (o.on ? "squirrel:trunk:" : "squirrel:" + (o.dir || "SW") + ":") + k});
    for (const [k, [a, b, z, up]] of [[14, 33, 120, 1], [15.4, 31.8, 126, 0], [12.8, 31.6, 116, 0], [16.8, 33.2, 112, 1], [44, 22, 170, 1], [45.4, 21, 176, 0], [-4, 20, 40, 1], [-2.8, 19, 46, 0]].entries()) obj(w => Pr.flyer(w, a, b, z, {up, col: "#efeaf4", tip: "#4a4460"}), {layer: 2, id: "flyer:" + k});
    for (const [k, [a, b, z, o]] of [[40.6, 30.2, zp + 4, {kind: "pigeon"}], [43.4, 34.9, zp + 4, {kind: "pigeon", dir: "SE"}], [39.4, 35.4, zp, {kind: "pigeon"}]].entries()) obj(w => Pr.bird(w, a, b, z, o), {id: "bird:plaza:" + k});
    // the edge: a lookout deck with a railing and a coin telescope
    obj(w => { w.box(30.4, 46.2, 1, 33.6, 49.2, 2.4, "#a8743a", {deco: {top: [0, 1, 2, 3, 4].map(k => [30.4, 46.6 + k * .55, 33.6, 46.63 + k * .55, "#7a5428"])}}); });
    obj(w => { Pr.fence(w, 30.4, 49.4, 33.6, 49.4, 2.4, "#3a3550", 10); w.box(32.4, 48.2, 2.4, 32.6, 48.4, 14, "#3a3550"); w.box(32.2, 48.1, 14, 32.9, 48.5, 18, "#3f6fd8"); });

    /* ---------- around the island: islets, clouds, a balloon (A4) ---------- */
    const far = [];   // [ops, layer (-1 behind the island, 1 in front of its underside), alpha, id]
    const isl1 = G.islet(-12, 8, 50, 3.4, th, w => { Pr.tree(w, "cherry", -12, 8, 50, .8); Pr.tree(w, "pine", -13.6, 9.4, 50, .7); });
    const isl2 = G.islet(40, -16, 110, 2.8, th, w => { Pr.tree(w, "maple", 40, -16, 110, .8); Pr.squirrel(w, 40.9, -15.4, 110, {dir: "SW"}); });
    const isl3 = G.islet(74, 46, -110, 2.6, th, w => { Pr.tree(w, "apple", 74, 46, -110, .7); Pr.rock(w, 73, 47, -110, 1); });
    far.push([isl1.ops, -1, 1, "islet:0"], [isl2.ops, -1, 1, "islet:1"], [isl3.ops, 1, 1, "islet:2"]);
    const cloudCol = NIGHT ? "#3a3a66" : "#9a8fd0";
    for (const [a, b, z, s, op, sd, layer] of [[24, -18, 60, 1.8, .42, 2, -1], [-18, 30, -140, 2.2, .44, 3, -1], [12, 62, -320, 2.2, .45, 4, 1], [70, 44, -340, 2.6, .42, 5, 1], [60, 50, -210, 1.6, .5, 7, 1]]) {
      const c = Pr.cloud(W, a, b, z, s, cloudCol, op, sd); far.push([c.ops, layer, c.op]);
    }
    // the balloon floats in the open sky behind the island's NW edge (6 Dec: beside its SE edge, it drifted onto the grass
    // and the cliff, and the island's props were drawn over it): its basket stays above the edge even at the bottom of its
    // bob, so nothing on the island ever covers it, and it rises away from the island when you fire its burner
    const BAL = [-10, 25, 10];
    far.push([balloon(...BAL, NIGHT, W), -1, 1, "balloon"]);

    /* ---------- depth: each object's key, so the app sorts them with its walkers ---------- */
    // the topological order of the objects; a key is at least the sum of its front corner (i1 + j1, as the walkers'), and
    // above everything that has to be drawn behind it
    const order = K.sortItems(objs), behind = objs.__behind, keyOf = new Map();
    for (const it of order) {
      let k = (it.b[3] + it.b[4]) / T;
      for (const q of behind[objs.indexOf(it)] || []) { const kq = keyOf.get(objs[q]); if (kq != null && kq + .01 > k) k = kq + .01; }
      keyOf.set(it, k);
    }
    /* ---------- where the campus's own people walk (the app routes them: CampusLocals) ---------- */
    // per tile (i * NJ + j): 1 they walk there (sidewalk, path, plaza, grass), 2 a zebra (the only road they cross), 3 other
    // ground they keep off (road, water, the fenced yard), 0 off the island (they keep well clear of its edge); and how
    // high its ground is
    let tiles = ""; const heights = [];
    for (let i = 0; i < NI; i++) for (let j = 0; j < NJ; j++) {
      const t = m.get(i, j), mt = m.meta[i] && m.meta[i][j];
      tiles += t === "road" && mt && mt.zebra ? "2" : ["walk", "path", "plaza", "grass"].includes(t) ? "1" : !t || t === "void" ? "0" : "3";
      heights.push(+h(i + .5, j + .5).toFixed(2));
    }
    // what they walk round: whatever stands on the ground, not what moves (vans, animals, the mine's wheel and cart) nor
    // what hangs overhead (the string lights)
    const moves = /^(car|flyer|bird|squirrel|duck|cloud|islet|mine):/;
    const solids = objs.filter(it => !moves.test(it.id || "") && it.b[2] < h((it.b[0] + it.b[3]) / 2 / T, (it.b[1] + it.b[4]) / 2 / T) + 20)
      .map(it => [it.b[0] / T, it.b[1] / T, it.b[3] / T, it.b[4] / T].map(v => +v.toFixed(3))).concat(critters);
    const r3 = v => +v.toFixed(3);
    const walk = {ni: NI, nj: NJ, tiles, heights, solids, spots: spots.map(s => ({...s, i: r3(s.i), j: r3(s.j), z: r3(s.z), ai: r3(s.ai), aj: r3(s.aj)}))};
    // a car that drives is no box: it is never where it was drawn
    const boxes = objs.filter(it => !(it.id || "").startsWith("car:")).map(it => ({i0: it.b[0] / T, j0: it.b[1] / T, i1: it.b[3] / T, j1: it.b[4] / T, key: keyOf.get(it), id: it.id || null, h: it.b[5]}));
    const out = objs.map(it => ({ops: it.ops, key: keyOf.get(it) + (it.layer === 2 ? 100 : 0), id: it.id || null, alpha: it.alpha}));
    far.forEach(([ops, layer, alpha, id], k) => out.push({ops, key: layer < 0 ? -60 - k * .01 : -48.5 + k * .01, id: id || (alpha < 1 ? "cloud:" + alpha : "far"), alpha}));

    /* ---------- the view: the island and the towers, for the camera ---------- */
    const tall = objs.filter(o => (o.id || "").startsWith("building:")).flatMap(o => o.ops);
    const view = K.opsBounds([...W.under, ...W.base, ...tall], 16), island = K.opsBounds([...W.base, ...tall], 4);
    return {P, parts: {island,under: W.under, base: W.base, water: W.water, shadows: W.shadowP, light: [...W.pools, ...W.halos], objs: out, boxes, topParts, hits, racks, rackPanels, beacon, labels, storeys, towers, footprints, streams, lanes: LANES, npcs, rackSpots,
      fountain: P(ci, cj, zp + 20), burner: P(BAL[0], BAL[1], BAL[2] - 21), jets, vents, cars, ducks, walk, view: [view[0], view[1] - 20, view[2], view[3]], mine}};
  }

  /* ---------- a provider tower: lobby, a storey per project, a cornice; a blade sign per storey ---------- */
  function tower(W, prov, S, list, z, H, NIGHT) {
    const C = S.col, i = S.i, j = S.j, w = S.w, d = S.d, i1 = i + w, j1 = j + d, LH = 46, r = .16;
    // no chat with this provider lately (D84): the tower stands empty: dark glass, boarded up, lamps out, weeds
    const empty = list.length === 0;
    const warmPick = (rr, chat) => chat ? ["#ffd9a8", "#ffc48a", "#ffe6c4"][Math.floor(rr * 30) % 3] : ["#ffe6c4", "#ffc27a", "#ffd9a8", "#ffb070", "#cfe4ff"][Math.floor(rr * 50) % 5];
    const ww = .58, spans = (a0, a1) => { const out = []; for (let a = a0 + .32; a + ww <= a1 - .25; a += 1) out.push([a, a + ww]); return out; };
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
    Bd.deepWall(W, "front", i, i1, j1, z + 4, z + LH, spansF.concat([[S.door - .85, S.door + .85]]), z + 8, z + 36, {col: C.lobby, frame: C.frame, trim: C.trim, r: .22, glass: (w0, w1) => Math.abs((w0 + w1) / 2 - S.door) < .1 ? [] : lobbyGlass(w0, w1), door: [S.door - .85, S.door + .85]});
    Bd.deepWall(W, "right", j, j1, i1, z + 4, z + LH, spansR, z + 8, z + 36, {col: C.lobby, frame: C.frame, trim: C.trim, r: .22, glass: lobbyGlass});
    Bd.door(W, "front", S.door, j1 - .14, z + 4, {w: 1.5, h: 30, canopy: C.trim, col: C.frame, depth: 1.3, lamps: !empty, glass: empty ? "#1c2236" : undefined});
    if (empty) {
      // planks nailed across the door, and weeds along the plinth
      for (const [zz, col] of [[z + 12, "#8a6a44"], [z + 20, "#7a5c3a"], [z + 28, "#8a6a44"]]) W.box(S.door - 1.0, j1 + .02, zz, S.door + 1.0, j1 + .16, zz + 2.6, col);
      for (const a of [i + .6, i + 2.4, i1 - 1.4, S.door + 1.6]) Pr.reeds(W, a, j1 + .35, z + 4, 3);
    }
    W.box(i - .08, j - .08, z + LH, i1 + .08, j1 + .08, z + LH + 2.4, C.trim);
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
      Bd.deepWall(W, "front", i, i1, j1, z0, z1, fs, zw0, zw1, {col: body, frame, trim: fac ? C.wall : C.sill || C.trim, r, glass: glass("f"), lintel: K.shade(body, .78)});
      Bd.deepWall(W, "right", j, j1, i1, z0, z1, spans(j, j1), zw0, zw1, {col: body, frame, trim: fac ? C.wall : C.sill || C.trim, r, glass: glass("r"), lintel: K.shade(body, .78)});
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
    const zt = zr + 3.4;
    W.box(i, j, zr + 3, i1, j1, zt, C.roof);
    for (const [a0, b0, a1, b1] of [[i - .1, j - .1, i1 + .1, j + .2], [i - .1, j - .1, i + .2, j1 + .1], [i - .1, j1 - .2, i1 + .1, j1 + .1], [i1 - .2, j - .1, i1 + .1, j1 + .1]]) W.box(a0, b0, zr + 3, a1, b1, zr + 7, C.trim);
    // roof gear: AC units, a water tank, an antenna mast (its lamp blinks in the app), a chimney where a factory works
    Bd.ac(W, i1 - 2.4, j + 1, zt); if (w > 7) Bd.tank(W, i1 - 1.8, j + 3.4, zt);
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
    W.box(i0, j - .38, z + 6, i1, j - .24, z + 22, col, {deco: {front: [[i0, z + 6, i1, z + 7.2, K.shade(col, .7)], [i0, z + 20.8, i1, z + 22, K.shade(col, .7)], ...mk]},
      text: [{f: "front", a: tx, z: z + 9.6, t: S.name, s: Math.min(9, 66 / S.name.length), c: dark ? "#8a8498" : "!#fff8ec", wt: 900, font: GAME, stroke: "#2a1a2e", sw: 1.4}]});
    // an empty tower's board is switched off: no bulbs, no glow
    if (dark) return;
    for (let a = i0 + .3; a < i1; a += .7) W.box(a, j - .24, z + 22, a + .12, j - .1, z + 23, "!#fff3c0");
    W.halo((i0 + i1) / 2, j, z + 14, 60, "#ffd98a", window.__NIGHT ? .35 : .2);
  }

  /* a blade sign sticking out of the right face of a storey: its own image in the app (it moves, fades and is clicked
     with its storey). Yellow with a pixel "!" while it waits for you; a factory's is ink with cyan; else the project's
     pastel. Its logo (D58) in a framed square when it has one. Returns the markup and where it hangs (art units). */
  function blade(s, k, i0, j, zc, hh, NIGHT) {
    const wait = !!s.wait, fac = s.kind === "factory";
    const bg = wait ? "#FFD83D" : fac ? "#2a2433" : s.kind === "chats" ? "#ffd0e0" : PASTEL[hash(s.name) % PASTEL.length];
    const ink = wait ? "#2a1a2e" : fac ? "#9be7ff" : "#2a1a2e";
    const txt = String(s.name).toUpperCase(), sz = 5.2, tw = K.measure(txt, sz, GAME, 900) + 10;
    const icon = wait || s.logo ? 12 : 0, bw = tw + icon, H = hh * 2;
    // painted on the plane of the front face: u along i (16 a tile), v down (1.08 a unit up)
    const at = P(i0, j, zc);
    // moonlit at night, unless it waits for you: that one is lit from inside
    const L = c => wait || !NIGHT ? c : K.lit(c, [0, 1, 0]);
    const x0 = 6.4, edge = K.shade(bg, .7);
    let g = `<g transform="translate(${f(at[0])} ${f(at[1])}) matrix(1 .5 0 1.08 0 0)">`;
    // the two brackets into the wall
    for (const y of [-hh + .6, hh - .6]) g += `<rect x="0" y="${f(y - .6)}" width="8" height="1.2" fill="${L("#2a2433")}"/>`;
    g += `<rect x="${x0}" y="${f(-hh)}" width="${f(bw)}" height="${f(H)}" fill="${L(bg)}" stroke="${L("#2a1a2e")}" stroke-width=".8"/>`;
    g += `<rect x="${x0}" y="${f(hh - 1)}" width="${f(bw)}" height="1" fill="${L(edge)}"/>`;
    if (wait) { // a pixel "!" in an ink square
      g += `<rect x="${x0 + 2.6}" y="${f(-5.4)}" width="8.6" height="10.8" fill="#2a1a2e"/><rect x="${x0 + 5.8}" y="-4.2" width="2.2" height="5.6" fill="#FFD83D"/><rect x="${x0 + 5.8}" y="2.4" width="2.2" height="1.8" fill="#FFD83D"/>`;
    } else if (s.logo) {
      g += `<rect x="${x0 + 2.4}" y="-4.8" width="9.6" height="9.6" fill="#ffffff" stroke="#2a1a2e" stroke-width=".8"/><image href="${s.logo}" x="${x0 + 3}" y="-4.2" width="8.4" height="8.4" preserveAspectRatio="xMidYMid meet"/>`;
    }
    g += `<text x="${f(x0 + icon + tw / 2)}" y="${f(sz * .36)}" text-anchor="middle" font-family="${GAME}" font-weight="900" font-size="${sz}" fill="${L(ink)}">${esc(txt)}</text></g>`;
    // where it hangs, as a box round its corners (the sheared board)
    const xs = [at[0], at[0] + x0 + bw], ys = [at[1] - hh * 1.08, at[1] + (x0 + bw) * .5 + hh * 1.08];
    return {markup: g, rect: [xs[0], ys[0], xs[1] - xs[0], ys[1] - ys[0]], num: bladeNumber(k + 1, wait, bg, ink, at, hh, L)};
  }

  /* the same blade with only its floor number (1 is the lowest), a big pixel digit, for when the names would be too
     small to read: same brackets, board, colours and "!" as the name board, from the same corner, so the app can swap them */
  const DIGITS = ["111101101101111", "010110010010111", "111001111100111", "111001011001111", "101101111001001",
    "111100111001111", "111100111101111", "111001010010010", "111101111101111", "111101111001111"];
  function bladeNumber(n, wait, bg, ink, at, hh, L) {
    const ds = String(n), p = Math.min(2.9, (hh * 2 - 4.4) / 5), cy = -.5;
    const nw = ds.length * 3 * p + (ds.length - 1) * p, icon = wait ? 12 : 0;
    const x0 = 6.4, bw = icon + nw + (wait ? 7 : 8), H = hh * 2, edge = K.shade(bg, .7);
    let g = `<g transform="translate(${f(at[0])} ${f(at[1])}) matrix(1 .5 0 1.08 0 0)">`;
    for (const y of [-hh + .6, hh - .6]) g += `<rect x="0" y="${f(y - .6)}" width="8" height="1.2" fill="${L("#2a2433")}"/>`;
    g += `<rect x="${x0}" y="${f(-hh)}" width="${f(bw)}" height="${f(H)}" fill="${L(bg)}" stroke="${L("#2a1a2e")}" stroke-width=".8"/>`;
    g += `<rect x="${x0}" y="${f(hh - 1)}" width="${f(bw)}" height="1" fill="${L(edge)}"/>`;
    if (wait) g += `<rect x="${x0 + 2.6}" y="${f(-5.4)}" width="8.6" height="10.8" fill="#2a1a2e"/><rect x="${x0 + 5.8}" y="-4.2" width="2.2" height="5.6" fill="#FFD83D"/><rect x="${x0 + 5.8}" y="2.4" width="2.2" height="1.8" fill="#FFD83D"/>`;
    // one path for all the digit's pixels, so neighbouring squares meet without a hairline between them
    let d = "", u = x0 + (wait ? icon + 3 : 4);
    for (const ch of ds) {
      [...DIGITS[+ch]].forEach((b, q) => {
        if (b !== "1") return;
        const a0 = f(u + (q % 3) * p), a1 = f(u + (q % 3 + 1) * p), b0 = f(cy + (Math.floor(q / 3) - 2.5) * p), b1 = f(cy + (Math.floor(q / 3) - 1.5) * p);
        d += `M${a0} ${b0}H${a1}V${b1}H${a0}z`;
      });
      u += 4 * p;
    }
    return g + `<path d="${d}" fill="${L(ink)}"/></g>`;
  }

  /* the Server room's open front, its sill and transom: a sprite of its own over the room (D87), so someone at work
     inside, in front of the racks, sits under the transom */
  function serverFront(W, o) {
    const {zs, si0, sj0, si1, sj1} = o, SH = 42, SD = "#3a3550";
    // an open front (D87): no glass, no mullions and no door, so the racks and whoever works at them read clearly;
    // only the sill band below and the transom above
    W.box(si0 - .08, sj1 - .06, zs, si1 + .08, sj1 + .14, zs + 4, "#4a4468", {deco: {front: [[si0, zs + 3.2, si1, zs + 4, "#5a5478"]]}}); W.box(si1 - .06, sj0 - .08, zs, si1 + .14, sj1 - .06, zs + 4, "#4a4468");
    W.box(si0 + .3, sj1 - .08, zs + 36, si1 - .4, sj1, zs + SH - 2, SD);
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
    W.pool(si0 + 4, sj1 - 1, zs + 1.2, 70, "#8ab4ff", .22);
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
    { const tw = K.measure("SERVER ROOM", 3.6, GAME, 900) / 16 + .8; W.box(si1, sj0 + 4.4 - tw / 2, zs + 15, si1 + .14, sj0 + 4.4 + tw / 2, zs + 22, "#c9a0ff", {deco: {right: [[sj0 + 4.4 - tw / 2, zs + 15, sj0 + 4.4 + tw / 2, zs + 15.8, "#8a6ac0"]]}, text: [{f: "right", a: sj0 + 4.4, z: zs + 16.8, t: "SERVER ROOM", s: 3.6, c: "!#2a1a2e", wt: 900, font: GAME}]}); }
    // the lamp by the door on its bracket: its glass is dark here, the app lights it
    W.box(si0 + .45, sj1, zs + 38.2, si0 + .85, sj1 + .06, zs + 41.6, SD); W.box(si0 + .6, sj1 + .06, zs + 40, si0 + .7, sj1 + .46, zs + 40.8, SD); W.box(si0 + .48, sj1 + .26, zs + 39.2, si0 + .82, sj1 + .6, zs + 40, SD);
    W.box(si0 + .51, sj1 + .29, zs + 36.2, si0 + .79, sj1 + .57, zs + 39.2, {front: "#6a5a3a", right: "#5a4a30", top: SD}); W.box(si0 + .48, sj1 + .26, zs + 35.6, si0 + .82, sj1 + .6, zs + 36.2, SD);
    Pr.bird(W, si1 - .5, sj1 + .06, zs + SH + 1.4, {kind: "gull"});
  }

  /* ---------- the quest pillar (A3): a fountain with a stone column whose board counts what waits for you ---------- */
  function pillar(W, ci, cj, zp, n, quests, NIGHT) {
    for (const [a0, b0, a1, b1] of [[-3, -1.4, 3, 1.4], [-2.6, -2.4, 2.6, 2.4], [-1.4, -3, 1.4, 3]]) W.box(ci + a0, cj + b0, zp, ci + a1, cj + b1, zp + 4, "#c9bfae", {deco: {top: [[ci + a0 + .24, cj + b0 + .24, ci + a1 - .24, cj + b1 - .24, "#4a8ad0"], [ci + a0 + .6, cj + b0 + .5, ci + a0 + 1, cj + b0 + .56, "!#cfeeff"]]}});
    W.box(ci - 1.2, cj - 1.2, zp + 4, ci + 1.2, cj + 1.2, zp + 10, "#c9bfae");
    const yel = NIGHT || n > 0 ? "!#FFD83D" : "#FFD83D", big = String(n), lines = quests.map(q => q.toUpperCase());
    const side = [];
    if (n === 0) side.push({t: "ALL", c: "!#fff8ec", z: 30}, {t: "QUIET", c: "!#9a94b0", z: 24});
    // the first quests when their words are short enough to stand there whole; else a pointer to the quest log
    else if (!lines.length) side.push({t: "SEE THE", c: "!#9a94b0", z: 30}, {t: "QUEST LOG", c: "!#fff8ec", z: 24});
    else { lines.forEach((q, k) => side.push({t: q, c: k === 0 ? yel : "!#fff8ec", z: 32.4 - k * 5.8})); if (n > lines.length) side.push({t: `+${n - lines.length} MORE`, c: "!#9a94b0", z: 32.4 - lines.length * 5.8 - 1.2}); }
    W.box(ci - .9, cj - .9, zp + 10, ci + .9, cj + .9, zp + 40, "#d8cfc0", {deco: {front: [[ci - .74, zp + 15, ci + .74, zp + 38, "#2a1a2e"], [ci - .68, zp + 15.5, ci + .68, zp + 37.5, "#3a2a50"]], right: [[cj - .74, zp + 15, cj + .74, zp + 38, "#2a1a2e"], [cj - .68, zp + 15.5, cj + .68, zp + 37.5, "#3a2a50"]]},
      text: [{f: "front", a: ci, z: zp + 22.5, t: big, s: big.length > 1 ? 11 : 14, c: n > 0 ? yel : "!#fff8ec", wt: 900, font: GAME}, {f: "front", a: ci, z: zp + 17.6, t: n === 1 ? "QUEST" : "QUESTS", s: 2.8, c: "!#fff8ec", wt: 900, font: GAME},
        ...side.filter(q => q.t.length <= 12).map(q => ({f: "right", a: cj, z: zp + q.z, t: q.t, s: 2.5, c: q.c, wt: 900, font: GAME}))]});
    W.box(ci - 1, cj - 1, zp + 40, ci + 1, cj + 1, zp + 42, "#c9bfae");
    // the quest marker over it: a voxel "!" while something waits (the app turns its glow)
    if (n > 0) {
      const col = yel, dark = "#b08a00", z = zp + 46, i = ci, j = cj;
      W.box(i - .3, j - .3, z + 10, i + .3, j + .3, z + 34, col, {deco: {front: [[i - .3, z + 10, i + .3, z + 11.6, dark]], right: [[j - .3, z + 10, j + .3, z + 11.6, dark]], top: [[i - .3, j - .3, i + .3, j + .3, "!" + K.tint("#FFD83D", .4)]]}});
      W.box(i - .3, j - .3, z, i + .3, j + .3, z + 6.4, col, {deco: {front: [[i - .3, z, i + .3, z + 1.4, dark]], right: [[j - .3, z, j + .3, z + 1.4, dark]], top: [[i - .3, j - .3, i + .3, j + .3, "!" + K.tint("#FFD83D", .4)]]}});
      W.halo(i, j, z + 18, 46, "#FFD83D", .4);
    }
    // water jets round the column
    for (const [di, dj] of [[0, 1], [1, 0], [0, -1], [-1, 0]]) for (let k = 0; k < 16; k++) { const t = (k + 1) / 16, ri = ci + di * (1.2 + t * 1.3), rj = cj + dj * (1.2 + t * 1.3), zz = zp + 8 + Math.sin(t * Math.PI * .85) * 6 - t * t * 8; W.box(ri - .07, rj - .07, zz - .8, ri + .07, rj + .07, zz + .8, "#d6efff", {opacity: .9, noStroke: true}); }
    W.pool(ci, cj, zp, 130, "#FFD83D", n > 0 ? .22 : .08);
  }

  /* string lights over the plaza on four posts */
  function stringLights(W, obj, posts, zp, NIGHT) {
    // above head height, and each bit of wire sorted on its own (6 Dec: one wire a side, hung at 41–45, was drawn as a
    // whole in front of everyone in the plaza, across their faces, the far sides too)
    const top = zp + 60;
    for (const [a, b] of posts) obj(w => { w.box(a - .07, b - .07, zp, a + .07, b + .07, top + 1, "#2a2433"); w.box(a - .14, b - .14, top + 1, a + .14, b + .14, top + 2.4, "#2a2433"); });
    const bulbs = ["#ffd04a", "#ff6a8a", "#7cdcff", "#9cff8a", "#ffb070"];
    for (let e = 0; e < 4; e++) {
      const [a0, b0] = posts[e], [a1, b1] = posts[(e + 1) % 4], n = 18;
      for (let k = 0; k < n; k++) obj(w => {
        const t0 = k / n, t1 = (k + 1) / n, za = top - Math.sin(t0 * Math.PI) * 4, zb = top - Math.sin(t1 * Math.PI) * 4;
        const pa = P(a0 + (a1 - a0) * t0, b0 + (b1 - b0) * t0, za), pb = P(a0 + (a1 - a0) * t1, b0 + (b1 - b0) * t1, zb);
        w.raw([["l", pa[0], pa[1], pb[0], pb[1], "#2a2433", .5, null, null]], Math.min(a0 + (a1 - a0) * t0, a0 + (a1 - a0) * t1) - .02, Math.min(b0 + (b1 - b0) * t0, b0 + (b1 - b0) * t1) - .02, Math.min(za, zb) - .1, Math.max(a0 + (a1 - a0) * t0, a0 + (a1 - a0) * t1) + .02, Math.max(b0 + (b1 - b0) * t0, b0 + (b1 - b0) * t1) + .02, Math.max(za, zb));
        if (k > 0) { const t = t0, a = a0 + (a1 - a0) * t, b = b0 + (b1 - b0) * t, z = za; w.box(a - .05, b - .05, z - 1.2, a + .05, b + .05, z, "!" + bulbs[k % 5]); if (k % 3 === 0) w.halo(a, b, z - .6, NIGHT ? 9 : 6, bulbs[k % 5], NIGHT ? .8 : .5); }
      });
    }
  }

  /* ---------- the assay office: one storey, cream walls, a brown gable roof; open at the front over a counter, so the
     clerk and the shelf of gems behind them read from the campus ---------- */
  function assayOffice(W, O, lessons, NIGHT) {
    const {i0, j0, i1, j1, z} = O, H = 52, WALL = "#efe3c4", IN = "#f2dcb0", WOOD = "#8a5a3a", t = .3;
    // what shows over the counter is shallow: seen from above, a wall further back slides up behind the transom and
    // right behind the side wall. So the room you look into ends at a partition 1.6 tiles in, the shelves on its left
    const jb = j1 - 1.6;
    W.box(i0 - .12, j0 - .12, z, i1 + .12, j1 + .12, z + 2, "#b9ad98", {shadow: 1.4, deco: {top: [0, 1, 2, 3, 4, 5, 6].map(k => [i0 + .3 + k * .66, jb + .2, i0 + .32 + k * .66, j1, "#a89a80"])}});
    W.box(i0, j0, z + 2, i1, jb, z + H, {front: IN, right: WALL, top: WALL}, {deco: {front: [[i0, z + 2, i1, z + 8, "#c9a878"], [i0, z + 8, i1, z + 8.8, WOOD]]}});
    W.box(i0, jb, z + 2, i0 + t, j1, z + H, {front: WALL, right: IN, top: WALL}, {deco: {right: [[jb, z + 2, j1, z + 8, "#c9a878"], [jb, z + 8, j1, z + 8.8, WOOD]]}});
    // the right wall, outside: a window with green shutters, warm at night
    const glass = NIGHT ? "!#ffd9a0" : "#9ac8e0", wm = (j0 + j1) / 2;
    W.box(i1 - t, jb, z + 2, i1, j1, z + H, WALL);
    W.box(i1 - t, j0, z + 2, i1, jb, z + H, WALL, {deco: {right: [[wm - .7, z + 18, wm + .7, z + 34, WOOD], [wm - .58, z + 19.2, wm + .58, z + 32.8, glass], [wm - .04, z + 19.2, wm + .04, z + 32.8, WOOD], [wm - 1.08, z + 18, wm - .74, z + 34, "#3f7a5a"], [wm + .74, z + 18, wm + 1.08, z + 34, "#3f7a5a"], [wm - .9, z + 17, wm + .9, z + 18, "#c9bfae"]]}});
    if (NIGHT) W.halo(i1 + .1, wm, z + 26, 14, "#ffc880", .5);
    // the shelves on the partition, left of the clerk: three boards, a gem for every lesson kept (at most twelve).
    // Things on the wall stand a hair off it, so the depth sort keeps them in front.
    const s0 = i0 + .4, s1 = i0 + 2.2, boards = [z + 13.4, z + 18, z + 22.6];
    for (const zz of boards) { W.box(s0, jb + .02, zz - .9, s1, jb + .5, zz, WOOD); for (const a of [s0 + .06, s1 - .16]) W.box(a, jb + .02, zz - 3, a + .1, jb + .34, zz - .92, WOOD); }
    for (let k = 0; k < lessons; k++) {
      const zz = boards[Math.floor(k / 4)], a = s0 + .18 + (k % 4) * .4, c = GEMS[k % GEMS.length];
      W.box(a, jb + .14, zz + .02, a + .26, jb + .4, zz + 2, {top: "!" + K.tint(c, .3), front: c, right: c}); W.box(a + .06, jb + .2, zz + 2.02, a + .2, jb + .34, zz + 3.2, {top: "!" + K.tint(c, .55), front: K.tint(c, .2), right: K.tint(c, .2)});
      if (NIGHT) W.halo(a + .13, jb + .3, zz + 2, 5, c, .45);
    }
    // a framed notice on the right of the partition, the clerk's stool
    W.box(i1 - 1.7, jb + .02, z + 14, i1 - .9, jb + .1, z + 26, "#6e4428", {deco: {front: [[i1 - 1.62, z + 14.8, i1 - .98, z + 25.2, "#fff8ec"], [i1 - 1.52, z + 22, i1 - 1.08, z + 22.8, "#8a8496"], [i1 - 1.52, z + 19.6, i1 - 1.08, z + 20.2, "#c9bfae"], [i1 - 1.52, z + 17.6, i1 - 1.2, z + 18.2, "#c9bfae"]]}});
    W.box(i0 + 2.6, j1 - 1.2, z + 2, i0 + 3.2, j1 - .7, z + 6, "#5a3a2a");
    if (NIGHT) W.pool((i0 + i1) / 2, j1 + 1.2, z + 2, 46, "#ffc880", .4);
    // the gable roof: shingle courses stepping up to a ridge along i, the gable ends on the right; a chimney at the back
    const R0 = "#8a5236", R1 = "#74432c";
    W.box(i0 - .3, j0 - .35, z + H, i1 + .3, j1 + .45, z + H + 1.6, "#5a3424");
    for (let k = 0; k < 4; k++) { const d = .45 * k, zz = z + H + 1.6 + k * 2.8; W.box(i0 - .3, j0 - .35 + d, zz, i1 + .3, j1 + .45 - d, zz + 2.8, k % 2 ? R1 : R0, {deco: {front: [[i0 - .3, zz, i1 + .3, zz + .7, "#5a3424"]], right: [[j0 - .35 + d, zz, j1 + .45 - d, zz + .7, "#5a3424"]]}}); }
    W.box(i1 - 1.4, j0 + .1, z + H + 4, i1 - .8, j0 + .7, z + H + 18, "#a8604a", {deco: {front: [[i1 - 1.4, z + H + 16, i1 - .8, z + H + 18, "#5a3424"]]}});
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
      text: [{f: "front", a: mid, z: z + 45.6, t: "ASSAY OFFICE", s: 4.6, c: "!#f2c94c", wt: 900, font: GAME}]});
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

  /* ---------- the mine: a timber headframe over the shaft at the park's edge ---------- */
  function headframe(W, F) {
    const {i0, j0, i1, j1, z} = F, TW = "#8a5a32", TD = "#6a4224", ci = (i0 + i1) / 2, cj = (j0 + j1) / 2, HT = 84;
    // the collar round the shaft, the hole dark
    W.box(i0, j0, z, i1, j1, z + 2.4, "#9a8e80", {deco: {top: [[i0 + .35, j0 + .35, i1 - .35, j1 - .35, "#1a1420"], [i0 + .35, j0 + .35, i1 - .35, j0 + .5, "#3a2a30"]]}});
    // four legs leaning in, in steps, braced across
    const steps = 8;
    for (const [sa, sb] of [[-1, -1], [1, -1], [-1, 1], [1, 1]]) for (let k = 0; k < steps; k++) {
      const f = k / steps, f1 = (k + 1) / steps, inset = .6, a = ci + sa * ((i1 - i0) / 2 - .1 - inset * f), b = cj + sb * ((j1 - j0) / 2 - .1 - inset * f);
      W.box(a - .1, b - .1, z + 2.4 + (HT - 2.4) * f, a + .1, b + .1, z + 2.4 + (HT - 2.4) * f1, k % 2 ? TW : TD);
    }
    for (const zz of [z + 22, z + 44, z + 66]) {
      const r = (i1 - i0) / 2 - .1 - .6 * (zz - z - 2.4) / (HT - 2.4);
      W.box(ci - r, cj + r - .08, zz, ci + r, cj + r + .08, zz + 1.6, TD); W.box(ci + r - .08, cj - r, zz, ci + r + .08, cj + r, zz + 1.6, TD);
      W.box(ci - r, cj - r - .08, zz, ci + r, cj - r + .08, zz + 1.6, TD); W.box(ci - r - .08, cj - r, zz, ci - r + .08, cj + r, zz + 1.6, TD);
    }
    // the head: a platform and the wheel's bearings; the rope down the shaft
    W.box(ci - .55, cj - .55, z + HT, ci + .55, cj + .55, z + HT + 1.8, TD);
    for (const b of [cj - .45, cj + .37]) W.box(ci - .12, b, z + HT + 1.8, ci + .12, b + .08, z + HT + 12, "#5a5470");
    W.box(ci + .5, cj - .03, z + 2.4, ci + .56, cj + .03, z + HT + 12, "#3a3550");
    // the rope from the wheel down to the winch drum
    { const n = 14, a0 = ci - .7, z0 = z + HT + 12, a1 = i0 - 1.1, z1 = z + 12; for (let k = 0; k < n; k++) { const t0 = k / n, t1 = (k + 1) / n; W.box(a0 + (a1 - a0) * t1 - .03, cj - .03, z0 + (z1 - z0) * t1, a0 + (a1 - a0) * t0 + .03, cj + .03, z0 + (z1 - z0) * t0 + .6, "#3a3550"); } }
    // a ladder up the front leg and a small winch house beside it
    for (let k = 0; k < 14; k++) W.box(i0 + .3, j1 - .05, z + 4 + k * 5.6, i0 + .7, j1 + .03, z + 4.6 + k * 5.6, TD);
    W.box(i0 - 1.6, j0 + .2, z, i0 - .2, j1 - .2, z + 16, "#a8743a", {shadow: 1, deco: {front: [[i0 - 1.3, z, i0 - .7, z + 11, "#5a3a22"]], right: [[j0 + .6, z + 7, j0 + 1.2, z + 12, "#2a2433"]]}});
    W.box(i0 - 1.8, j0, z + 16, i0, j1, z + 17.4, "#6a4a3a"); W.box(i0 - 1.7, j0 + .1, z + 17.4, i0 - .1, j1 - .1, z + 18.8, "#7a5644");
    return {wheelZ: HT + 12};
  }
  /* the sheave wheel on top, in its own sprite so the app can turn it while a dig runs */
  function sheave(W, F, phase = 0) {
    const ci = (F.i0 + F.i1) / 2, cj = (F.j0 + F.j1) / 2, zc = F.z + 84 + 12, r = 12, n = 30, C = "#5a4a5a";
    for (let k = 0; k < n; k++) { const t = k / n * Math.PI * 2, a = ci + Math.cos(t) * r / 16, zz = zc + Math.sin(t) * r; W.box(a - .08, cj - .06, zz - 1.3, a + .08, cj + .06, zz + 1.3, C); }
    for (let k = 0; k < 4; k++) { const t = k / 4 * Math.PI + phase; for (let q = 1; q < 4; q++) { const a = ci + Math.cos(t) * r * q / 4 / 16, zz = zc + Math.sin(t) * r * q / 4; W.box(a - .04, cj - .03, zz - .6, a + .04, cj + .03, zz + .6, C); W.box(ci - Math.cos(t) * r * q / 4 / 16 - .04, cj - .03, zc - Math.sin(t) * r * q / 4 - .6, ci - Math.cos(t) * r * q / 4 / 16 + .04, cj + .03, zc - Math.sin(t) * r * q / 4 + .6, C); } }
    W.box(ci - .08, cj - .1, zc - 1, ci + .08, cj + .1, zc + 1, "#c9bfae");
  }
  /* ---------- the portal in the cliff: a timber frame round a dark adit, a ledge with rails, a lamp, roots ---------- */
  function minePortal(W, iw, pj, zL, digging, NIGHT) {
    const TW = "#8a5a32", TD = "#6a4224", ow = .85, oh = 30;
    // the adit: dark, the rails running in, a glow far inside while a dig runs
    W.box(iw - .02, pj - ow, zL, iw + .04, pj + ow, zL + oh, "!#140e1a", {deco: {right: [[pj - ow, zL, pj + ow, zL + 6, "#2a2030"], ...(digging ? [[pj - .3, zL + 6, pj + .3, zL + 14, "!#6a4a2a"]] : [])]}});
    // the ledge: planks on beams sticking out of the rock, struts under it
    W.box(iw, pj - 3.2, zL - 3, iw + 1.5, pj + 3.6, zL, "#a8743a", {shadow: false, deco: {top: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12].map(k => [iw, pj - 3.2 + k * .52, iw + 1.5, pj - 3.18 + k * .52, "#7a5428"])}});
    for (const b of [pj - 2.6, pj + .1, pj + 2.9]) for (let k = 0; k < 5; k++) W.box(iw, b, zL - 3 - (k + 1) * 4, iw + 1.2 - k * .24, b + .22, zL - 3 - k * 4, TD);
    // the rails: along the ledge, curving into the adit
    for (const a of [iw + .78, iw + 1.18]) W.box(a, pj - 3.1, zL, a + .06, pj + 3.5, zL + .9, "#8a8496");
    for (let k = 0; k < 13; k++) W.box(iw + .6, pj - 3 + k * .52, zL, iw + 1.36, pj - 2.88 + k * .52, zL + .4, "#5a3a22");
    for (const b of [pj - .5, pj + .44]) W.box(iw - .02, b, zL, iw + .78, b + .06, zL + .9, "#8a8496");
    // the frame: posts and a lintel, a small sign
    for (const b of [pj - ow - .3, pj + ow]) W.box(iw, b, zL, iw + .34, b + .3, zL + oh + 2, TW, {deco: {right: [[b, zL + 10, b + .3, zL + 10.8, TD], [b, zL + 22, b + .3, zL + 22.8, TD]]}});
    W.box(iw, pj - ow - .6, zL + oh + 2, iw + .4, pj + ow + .6, zL + oh + 6, TD);
    W.box(iw + .02, pj - .7, zL + oh + 6.4, iw + .2, pj + .7, zL + oh + 11, "#d9c8a0", {text: [{f: "right", a: pj, z: zL + oh + 7.4, t: "MINE", s: 3.4, c: "!#3a2a20", wt: 900, font: GAME}]});
    // the lamp on the lintel: lit only while a dig runs
    W.box(iw + .34, pj - .08, zL + oh - 1, iw + .6, pj + .08, zL + oh + 2, "#3a3550");
    W.box(iw + .4, pj - .14, zL + oh - 5, iw + .62, pj + .14, zL + oh - 1, digging ? "!#ffd27a" : "#5a5040");
    if (digging) { W.halo(iw + .5, pj, zL + oh - 3, NIGHT ? 26 : 12, "#ffc060", NIGHT ? .8 : .5); if (NIGHT) W.pool(iw + .9, pj, zL, 40, "#ffb050", .5); }
    // props by the portal: a barrel, a pick against the post, a lantern hook
    W.box(iw + .3, pj + 2.6, zL, iw + .8, pj + 3.1, zL + 6, "#7a5428", {deco: {right: [[pj + 2.6, zL + 1.4, pj + 3.1, zL + 2, "#4a4468"], [pj + 2.6, zL + 4, pj + 3.1, zL + 4.6, "#4a4468"]]}});
    W.box(iw + .36, pj - ow - .6, zL, iw + .42, pj - ow - .54, zL + 12, "#8a6a4a"); W.box(iw + .34, pj - ow - .9, zL + 11, iw + .44, pj - ow - .2, zL + 12.4, "#8a8496");
    // roots and vines hanging over the rim
    for (const [b, L, c] of [[pj - 3.6, 20, "#5e3e28"], [pj - 1.6, 12, "#4e3420"], [pj + 2.2, 16, "#5e3e28"], [pj + 3.8, 26, "#3f9a52"], [pj - 4.4, 30, "#3f9a52"]]) W.box(iw - .02, b, -12 - L, iw + .05, b + .07, -12, c);
  }
  /* the ore cart on the rails: grey steel, a heap of ore with a few gems in it */
  function oreCart(W, a, b, zL) {
    W.box(a + .62, b - .5, zL + .9, a + 1.34, b + .5, zL + 2.2, "#3a3550");
    for (const q of [b - .42, b + .3]) for (const p of [a + .6, a + 1.26]) W.box(p, q, zL + .4, p + .1, q + .14, zL + 2.6, "#2a2433");
    W.box(a + .54, b - .6, zL + 2.2, a + 1.42, b + .6, zL + 9, "#6a6a7a", {deco: {right: [[b - .6, zL + 7.6, b + .6, zL + 9, "#8a8a9a"], [b - .1, zL + 2.2, b + .1, zL + 9, "#5a5a6a"]], front: [[a + .54, zL + 7.6, a + 1.42, zL + 9, "#8a8a9a"]]}});
    const ore = [[.66, -.48, "#7a6a60"], [.98, -.4, "#6a5a52"], [.7, -.1, GEMS[1]], [1.02, .02, "#7a6a60"], [.78, .28, "#8a7a6e"], [1.06, .3, GEMS[2]], [.86, -.3, "#5a4e48"], [.9, .1, GEMS[0]]];
    for (const [x, y, c] of ore) W.box(a + x, b + y, zL + 9, a + x + .28, b + y + .28, zL + 9 + (c[0] === "#" && GEMS.includes(c) ? 2.6 : 2), GEMS.includes(c) ? "!" + c : c);
  }

  /* each swimmer's round (5 Dec): spots [i, j, id] in order, the water tiles, rectangles to keep out of (i0, j0, i1, j1).
     A duck is about .3 of a tile across: its round plus .35 stays on water and .3 clear of each rectangle, and two
     rounds keep .45 between them. Largest first, in steps of .1; 0 when there is no room (it stays where it is). */
  function swimRounds(spots, waterT, keepOut) {
    const wet = new Set(waterT.map(([i, j]) => i + "," + j)), out = [];
    const onWater = (a, b) => wet.has(Math.floor(a) + "," + Math.floor(b));
    const clearOf = (a, b, r, [i0, j0, i1, j1]) => Math.hypot(Math.max(i0 - a, 0, a - i1), Math.max(j0 - b, 0, b - j1)) > r + .3;
    for (const [a, b, id] of spots) {
      let r = .6;
      const fits = r => {
        for (let k = 0; k < 32; k++) { const t = k / 32 * 2 * Math.PI; if (!onWater(a + (r + .35) * Math.cos(t), b + (r + .35) * Math.sin(t))) return false; }
        if (!onWater(a, b)) return false;
        return keepOut.every(q => clearOf(a, b, r, q)) && out.every(d => Math.hypot(d.i - a, d.j - b) >= r + d.r + .45);
      };
      while (r > 0 && !fits(r)) r = Math.round((r - .1) * 10) / 10;
      out.push({id, i: a, j: b, r: Math.max(0, r)});
    }
    return out;
  }

  function bridge(W, a0, a1, j0) {
    const n = 14;
    for (let k = 0; k < n; k++) {
      const t = (k + .5) / n, zb = 1 + Math.sin(t * Math.PI) * 6, x0 = a0 + (a1 - a0) * k / n, x1 = a0 + (a1 - a0) * (k + 1) / n;
      W.box(x0, j0, zb - 1.4, x1, j0 + 1, zb, "#b9845a", {deco: {top: [[x0, j0, x0 + .04, j0 + 1, "#8a5a3a"]]}});
      if (k % 3 === 1 || k === n - 1) for (const b of [j0, j0 + .9]) W.box(x0, b, zb, x0 + .1, b + .1, zb + 8, "#8a5a3a");
      for (const b of [j0, j0 + .9]) W.box(x0, b, zb + 7, x1, b + .1, zb + 8.2, "#8a5a3a");
    }
    for (const a of [17.6, 20.4]) W.box(a, j0 + .1, -5, a + .2, j0 + .9, 1 + Math.sin((a - a0) / (a1 - a0) * Math.PI) * 6 - 1.4, "#7a5a3a");
  }

  /* a hot-air balloon drifting beside the island, a passenger waving; its burner glows at night */
  function balloon(bi, bj, bz, NIGHT, W) {
    const bal = new K.World(), cols = ["#e0473a", "#FFD83D", "#e0473a", "#FFD83D"];
    [[.5, 6], [.9, 7], [1.4, 8], [1.8, 9], [2.1, 10], [2.2, 12], [2.1, 10], [1.8, 8], [1.3, 6], [.6, 4]].reduce((z, [r, hh], k) => { bal.box(bi - r, bj - r, z, bi + r, bj + r, z + hh, cols[k % 4], {deco: {front: [[bi - .15, z, bi + .15, z + hh, "#fff8ec"]], right: [[bj - .15, z, bj + .15, z + hh, "#fff8ec"]]}}); return z + hh; }, bz);
    for (const [a, b] of [[-.75, -.75], [.75, -.75], [-.75, .75], [.75, .75]]) bal.box(bi + a - .03, bj + b - .03, bz - 44, bi + a + .03, bj + b + .03, bz + 3, "#3a3550");
    bal.box(bi - .25, bj - .25, bz - 44, bi + .25, bj + .25, bz - 38, NIGHT ? "!#ff9a3a" : "#ff9a3a");   // (its glow by night: the app's, so it drifts along with it; 6 Dec)
    bal.box(bi - .8, bj - .8, bz - 56, bi + .8, bj + .8, bz - 44, "#a8743a", {deco: {front: [[bi - .8, bz - 46, bi + .8, bz - 44.6, "#7a5428"], [bi - .8, bz - 52, bi + .8, bz - 51, "#7a5428"]], right: [[bj - .8, bz - 46, bj + .8, bz - 44.6, "#7a5428"]]}});
    bal.fig(B.person("marketing", 2), {pose: "wave", view: "SW", mood: "happy", zb: bz - 44}, bi, bj, bz - 55);
    const ops = []; for (const it of K.sortItems(bal.items)) for (const q of it.ops) ops.push(q);
    return ops;
  }

  window.BlockyWorld = Object.assign(window.BlockyWorld || {}, {campus, CAMPUS: {NI, NJ, LANES, ROAD_I, ROAD_J}});
})();
