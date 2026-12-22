/* The campus (D22, D33) in Spel+ (D80): Y's lively little town on a floating island, built with the world kit
   (world-kit.js, world-props.js, world-ground.js). Driven by the World: a tower per provider with one storey per project
   (deep facades, no lift, a blade sign per storey), the Server room as a pavilion with a light strip per rack and an
   amber lamp by its door, and the quest pillar on the plaza that counts what waits for you. The rest is the town:
   streets with kerbs, sidewalks and zebras, a pond park, the mine and its assay office, trees of several kinds, shrubs,
   flower beds, ducks, squirrels and birds. With night set, the whole scene is lit by the moon and only real light
   sources glow (A8).
     BlockyWorld.islands.town.campus(svg, {claude: [storey], chatgpt: [storey], waiting, quests, engine, racks, night})
   storey: {name, wait, kind: project|factory|chats, logo}. Positions in tiles (i, j), heights in units (z).

   The walkers' lanes (CampusRoads in Walking.swift) run on the sidewalks: keep these clear of anything standing. */
(function () {
  const K = window.WorldKit, Pr = window.Props, G = window.Ground, Bd = window.Build, B = window.BlockyCast, P = K.P, T = K.T;
  const {GEMS, GAME, MONO, f, REVIEWERS, blade, serverFront, assayOffice, headframe, sheave, oreCart, swimRounds, CLERK, tower, reviewOffice} = window.CampusParts;

  /* the island and its streets (tiles) */
  const NI = 65, NJ = 58;
  const ROAD_I = 21, ROAD_J = 30;                 // the road along i starts at j 21, the one along j at i 30 (4 wide)
  /* where the walkers walk (Walking.swift, CampusRoads): lanes, and the loop round the crossing over its zebras */
  const LANES = [
    [[11, 19.6], [28.2, 19.6]], [[28.2, 20.4], [11, 20.4]],          // west: the north sidewalk
    [[35.4, 11.5], [35.4, 19.2]], [[34.6, 19.2], [34.6, 11.5]],      // north: the east sidewalk
    [[51, 26.4], [35.8, 26.4]], [[35.8, 25.6], [51, 25.6]],          // east: the south sidewalk
    [[28.6, 47], [28.6, 26.8]], [[29.4, 26.8], [29.4, 47]],          // south: the west sidewalk
    [[28.2, 19.2], [28.2, 26.8]], [[28.2, 26.8], [35.8, 26.8]], [[35.8, 26.8], [35.8, 19.2]], [[35.8, 19.2], [28.2, 19.2]]];
  const PROVIDERS = {
    claude: {name: "CLAUDE", i: 10, j: 6, w: 8, d: 6, door: 14.5, board: "#e0603a", mark: "#b8603d",
      col: {wall: "#e8916b", trim: "#f6c8a8", frame: "#a0563a", lobby: "#d07c5a", lobbyGlass: "#ffe2b0", fac: "#3b2f3a", facFrame: "#251c25", sill: "#f6c8a8", roof: "#8a5a50", base: "#6a4a42"}},
    chatgpt: {name: "CHATGPT", i: 38, j: 7, w: 7, d: 5, door: 41.5, board: "#1f9a7a", mark: "#2f8f7a",
      col: {wall: "#4fc0a0", trim: "#aaf0dc", frame: "#2a8070", lobby: "#3fa088", lobbyGlass: "#e6fff4", fac: "#29363a", facFrame: "#182225", sill: "#aaf0dc", roof: "#3a6a64", base: "#2a5a50"}}
  };
  /* the mine's cliff: the right edge (i) straight from wj0 to wj1, its wall wallD deep; the portal at j portal, its
     ledge `ledge` below the island's rim */
  const MINE = {edge: 63, wj0: 7, wj1: 17, wallD: 92, portal: 12.6, ledge: 46};
  const MINERS = [
    {role: "miner", skin: "#a86a44", hair: "#2b1d24", hairStyle: "buzz", top: "#3a6ab0", outfit: "overalls", under: "#d9d4cf", legs: "#3a6ab0", shoes: "#3a2a20", brows: "#1a1116", hat: "hardhat", hatColor: "#FFD83D", hatTop: "#fff0a0", headlamp: true, beard: "#2b1d24", wide: 1.1},
    {role: "miner", skin: "#f2c4a0", hair: "#c9702a", hairStyle: "short", top: "#d9702a", outfit: "overalls", under: "#9aa3b4", legs: "#d9702a", shoes: "#3a2a20", brows: "#9a4a1a", hat: "hardhat", hatColor: "#FFD83D", hatTop: "#fff0a0", headlamp: true}];
  // named, so the app asks the art engine for their frames as {name} (engine.js figure)

  function campus(svg, opts = {}) {
    const NIGHT = !!opts.night;
    Object.assign(B.CAST, {clerk: CLERK, minerA: MINERS[0], minerB: MINERS[1], reviewerA: REVIEWERS[0], reviewerB: REVIEWERS[1], reviewerC: REVIEWERS[2], reviewerD: REVIEWERS[3]});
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
    // the coast: no square plate but bays and capes. How far the sea of sky bites in along each side (tiles), as bumps
    // [where, how far, how wide]; the road ends, the mine's cliff and the server yard keep their ground
    const bay = (t, ...bumps) => bumps.reduce((s, [c, d, w]) => s + d * Math.exp(-(((t - c) / w) ** 2)), 0);
    const corner = (a, b, r) => a < r && b < r && Math.hypot(r - a, r - b) > r;
    G.island(m, {round: 6, wobble: 1.7, cut: (i, j) => {
      const a = i + .5, b = j + .5, R = NI - a, F = NJ - b;
      return F < bay(a, [21.5, 6.5, 3.6], [9, 3, 3], [44, 1.8, 5]) || R < bay(b, [45.5, 3.6, 4]) ||
        b < bay(a, [42.5, 5, 3.6], [56, 4, 5], [27, 2, 2]) || a < bay(b, [31.5, 2.6, 2.6], [41.5, 3, 2.2]) ||
        corner(a, b, 9) || corner(R, b, 13) || corner(a, F, 17) || corner(R, F, 15); }});
    G.road(m, "i", ROAD_I, 6, 60); G.road(m, "j", ROAD_J, 6, 53);
    // the road ends turn round a little island of grass: every road ends somewhere with a reason (A2)
    for (const [ci, cj] of [[5.5, 23], [59.5, 23], [32, 5.5], [32, 53]]) { m.disc(ci, cj, 4.6, 4.6, "walk", ["grass", "walk"]); m.disc(ci, cj, 3.6, 3.6, "road"); m.disc(ci, cj, 1.4, 1.4, "grass"); }
    m.each((i, j, t, mt) => { if (t === "road" && (!mt.axis || (i >= ROAD_J && i < ROAD_J + 4 && j >= ROAD_I && j < ROAD_I + 4))) mt.junction = true; });
    // zebras right at the mouths of the crossing, where the walkers' loop goes over
    G.crossing(m, "i", ROAD_I, 28); G.crossing(m, "i", ROAD_I, 34); G.crossing(m, "j", ROAD_J, 19); G.crossing(m, "j", ROAD_J, 25);
    // forecourts from each door to the sidewalk, the plaza, the server yard and its path, the path to the assay office
    m.rect(11, 12, 18, 19, "plaza"); m.rect(39, 12, 45, 19, "plaza");
    m.rect(36, 27, 49, 39, "plaza");
    m.rect(51, 28, 59, 38, "yard"); m.rect(49, 35, 51, 37, "path");
    m.rect(54.6, 10, 56.4, 19, "path", null, ["grass"]); m.rect(56, 13, 63, 14, "path", null, ["grass"]); m.rect(61, 8, 63, 13, "path", null, ["grass"]);
    // the cliff under the mine: the island's right edge runs straight there, so the portal has a flat wall
    for (let j = MINE.wj0; j <= MINE.wj1; j++) { m.set(MINE.edge + 1, j, "void"); if (m.get(MINE.edge, j) === "void") m.set(MINE.edge, j, "grass"); }
    // the duck pond and the path round it
    m.disc(15, 36, 6, 4.4, "water");
    m.each((i, j, t) => { const a = (i + .5 - 15) / 8.2, b = (j + .5 - 36) / 6.4, r = Math.hypot(a, b); if (t === "grass" && r > .87 && r <= 1.04) m.set(i, j, "path"); });
    m.rect(23, 27, 25, 32, "path", null, ["grass"]); m.rect(9, 27, 11, 30, "path", null, ["grass"]); m.rect(36, 39, 38, 54, "path", null, ["grass"]);
    // to the review department: off the path to the lookout, along its front to the door, and round to the server yard's gate
    m.rect(38, 51, 56, 53, "path", null, ["grass"]); m.rect(54, 38, 56, 51, "path", null, ["grass"]);
    // the brook: out of the pond under its path, across the lawn and off the edge (the waterfall below)
    const FALL = {i0: 13, i1: 15, j: 0};
    for (let j = 39; j < NJ; j++) {
      const a = j < 45 ? 15 : j < 49 ? 14 : FALL.i0;
      for (const i of [a, a + 1]) {
        if (m.get(i, j) === "grass") { m.set(i, j, "water"); FALL.j = j + 1; }
        // the path goes over it on planks
        else if (m.get(i, j) === "path") { const mt = m.meta[i][j]; mt.c = i + j & 1 ? "#a8743a" : "#9c6a34"; mt.bare = true; }
      }
    }
    // the land's height: a mountain with snow behind the Claude building, grass hills along the coast in steps
    const rh = Pr.rnd("hills"), ROCK = ["#8a8492", "#7c7686", "#938d9a"], hill = (ci, cj, ri, rj, top, step, rock) => m.each((i, j, t, mt) => {
      const e = Math.hypot((i + .5 - ci) / ri, (j + .5 - cj) / rj), n = rh();
      if (t !== "grass" || e >= 1) return;
      const h = rock ? Math.round((top * Math.pow(1 - e, 1.25) + (n - .5) * 13 * (1 - e * .6)) / step) * step : Math.ceil(top * (1 - e * e) / step) * step;
      if (h < 5) return;
      mt.h = 1 + h; mt.side = rock ? ROCK[(i + 2 * j) % 3] : "#94704a";
      if (rock && h > 16) { mt.bare = true; mt.c = h > top * .56 - (n * 10) ? (n < .5 ? "#f4f8ff" : "#e6eef8") : ROCK[(2 * i + j) % 3]; if (h > top * .7) mt.side = "#c4cedc"; }
    });
    hill(3.7, 9.6, 5, 6.8, 165, 5, true);
    hill(22.6, 4, 5.4, 5, 36, 9); hill(6.4, 52, 5, 3.2, 18, 9); hill(48, 2.4, 5, 2.6, 18, 9);
    G.terrain(W, m, th);
    const depths = [];
    G.underside(W, m, th, {lin: 19, maxD: 400, vines: "#3f9a52", depths, spikes: [[32, 31, 13, 170], [47, 24, 9, 110], [17, 34, 10, 120], [40, 44, 7, 70]],
      walls: [[MINE.edge, MINE.wj0, MINE.edge, MINE.wj1, MINE.wallD]]});
    // a few clusters of crystal in the rock, cyan to violet, no two alike and well apart: small light by day, a glow by night
    { const rc = Pr.rnd("crystal"), put = [], mineX = P(MINE.edge, MINE.wj1, 0)[0];
      // behind the island's own edge (or in front of the mine) there is nothing to see of them
      const hidden = (i, j, z) => {
        const [x, y] = P(i + .5, j + .5, z);
        if (Math.abs(x - mineX) < 120) return true;
        for (let k = 1; k < 40; k++) for (const [a, b] of [[k, k], [k, k - 1], [k - 1, k]]) if (m.get(i + a, j + b) !== "void" && P(i + a + 1, j + b + 1, -14)[1] > y - 16) return true;
        return false;
      };
      for (const [i, j, d, dd] of depths) {
        const roll = rc();
        if (dd < 3 || dd > 12 || roll > .2 || !(m.get(i + dd + 1, j) === "void" || m.get(i, j + dd + 1) === "void") || put.some(([a, b]) => Math.hypot(a - i, b - j) < 7.5) || hidden(i, j, -12 - d)) continue;
        put.push([i, j]);
        const z = -12 - d, col = ["#6cd4ff", "#8aa8ff", "#a988ff"][put.length % 3], big = .8 + rc() * 1.1, sub = new K.World();
        for (let q = 0, n = 3 + Math.floor(rc() * 4); q < n; q++) {
          const a = .5 + (rc() - .5) * 1.5, b = .5 + (rc() - .5) * 1.5, w = (.13 + rc() * .13) * big, l = (q ? 8 + rc() * 12 : 24) * big;
          for (const [k, u, v] of [[1, 0, .62], [.6, .62, .86], [.26, .86, 1]]) sub.box(i + a - w * k, j + b - w * k, z - l * v, i + a + w * k, j + b + w * k, z - l * u + (u ? 0 : 6), {top: col, front: "!" + K.tint(col, u * .5), right: "!" + K.shade(col, .7 + u * .25)});
        }
        W.under.push(...K.World.merge(sub).ops);
        W.halo(i + .5, j + .5, z - 12 * big, 34 * big, col, .8);
      } }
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
    obj(w => Pr.fence(w, 51, 38.4, 53.8, 38.4, zs, "#9aa3b4", 9)); obj(w => Pr.fence(w, 56.2, 38.4, 59.4, 38.4, zs, "#9aa3b4", 9));
    for (let b = 27.6; b < 38.4; b += 3.6) obj(w => Pr.fence(w, 59.4, b, 59.4, Math.min(38.4, b + 3.6), zs, "#9aa3b4", 9));
    obj(w => Pr.bench(w, 57.2, 36.8, zs, {face: "SW", len: 1.8})); obj(w => Pr.bike(w, 55.2, 37.4, zs, {col: "#3f6fd8", face: "SE"})); obj(w => Pr.bin(w, 58.8, 35.4, zs, "#3a6a4a"));

    /* ---------- the plaza: the quest pillar in its fountain (A3), café tables, string lights ---------- */
    const zp = h(42, 33), ci = 42, cj = 32.5, waiting = opts.waiting || 0, quests = (opts.quests || []).slice(0, 2);
    obj(w => pillar(w, ci, cj, zp, waiting, quests, NIGHT), {id: "fountain"});
    // where each jet leaves the column and where it lands in the basin (art units): the app sends droplets along them
    const jets = [[0, 1], [1, 0], [0, -1], [-1, 0]].map(([di, dj]) => [P(ci + di * 1.2, cj + dj * 1.2, zp + 8), P(ci + di * 2.5, cj + dj * 2.5, zp + 4)]);
    const hits = {fountain: [[ci - 3, cj - 1.4, ci + 3, cj + 1.4, zp + 4], [ci - .9, cj - .9, ci + .9, cj + .9, zp + 42], [ci - .3, cj - .3, ci + .3, cj + .3, zp + 80]]};
    footprints.fountain = [ci - 3, cj - 3, ci + 3, cj + 3];
    for (const [a, b] of [[46.6, 37.6], [37.4, 37.6]]) obj(w => Pr.bed(w, a - .8, b - .8, a + .8, b + .8, zp, ["#ff6a8a", "#ffd04a", "#b07cf0"], "#b9a88e", a + b));
    for (const [a, b] of [[37, 33.4], [47, 31.6]]) { obj(w => Pr.bench(w, a, b, zp, {face: "SE", len: 2})); seats(a, b, zp, "SE", 2); }
    for (const [a, b, u] of [[46, 29.6, "#3fae6a"]]) { obj(w => Pr.cafeTable(w, a, b, zp, {umbrella: u, stools: [[a - .75, b], [a, b + .75]]})); if (a === 46) spot("mug", a + 1.35, b, zp, "NW"); }   // (the red one has the fountain there, the blue one a bed; 6 Dec: the blue one stands in the plaza's busiest walk, and its parasol swallowed everyone passing behind it, a pigeon on the rim too, so it has none)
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
    // a tree only on level ground all under its crown: not in a slope, not half over the island's edge
    const flat = (a, b, sc) => { const q = 1.75 * sc, z = h(a, b); for (let i = Math.floor(a - q); i <= a + q; i++) for (let j = Math.floor(b - q); j <= b + q; j++) if (kind(i + .5, j + .5) === "void" || h(i + .5, j + .5) > z + 3) return false; return kind(a, b) === "grass"; };
    const streetTree = (a, b, pit) => { if (!on(a, b)) return; obj(w => { if (pit) Pr.treePit(w, a, b, h(a, b)); Pr.tree(w, kinds[kk++ % 4], a, b, h(a, b), .62, a * 3 + b); }); };
    for (let a = 15; a <= 50; a += 7) {
      if (a > 25 && a < 38) continue;
      // north side: on the sidewalk east of the crossing; west of it the walkers use the sidewalk, so the trees stand on the verge
      if (!((a >= 10 && a <= 19) || (a >= 37 && a <= 46))) a < 30 ? streetTree(a, 17.4, false) : streetTree(a, 19.5, true);
      // south side: on the sidewalk west of the crossing; east of it the plaza and the walkers' sidewalk
      if (a < 30 && Math.abs(a - 22) >= 2) streetTree(a, 26.5, true);
          }
    for (let b = 8; b <= 51; b += 7) {
      if (b > 16 && b < 29) continue;
      if (b < 20) { streetTree(28.5, b, true); }
      else { if (b !== 36) streetTree(26.6, b, false); if (b > 40) streetTree(35.5, b, true); }
    }
    const lampTops = [];
    const streetLamp = (a, b) => { if (on(a, b)) lampTops.push(obj(w => Pr.lamp(w, a, b, h(a, b), {post: "#3a3550", glass: "#fff0c0"}))); };
    // one side at a time, well apart
    for (const [a, b] of [[9.7, 18.7], [17.4, 25.4], [24.6, 18.7], [38.2, 20.6], [47.6, 25.15], [52.6, 20.6], [29.6, 9.7], [34.15, 15.2], [27.8, 31.4], [34.4, 41.2], [27.8, 47.4]]) streetLamp(a, b);
    const perch = (k, o) => { const t = lampTops[k % lampTops.length]; if (t) obj(w => Pr.bird(w, ...t.top, o), {id: "bird:perch:" + k + (o.dir === "SE" ? ":SE" : "")}); };
    perch(2, {kind: "pigeon"}); perch(5, {kind: "robin", dir: "SE"}); perch(9, {kind: "sparrow"});
    obj(w => { Pr.shelter(w, 22, 26.2, 1.6, {band: "#FFD83D"}); }); for (const a of [21.6, 22.5]) spot("sit", a, 26, 1.6 + 3.6, "SW", a, 27.05); npc("marketing", 7, "sit", "SW", 21.6, 26, 1.6 + 3.6);
    obj(w => Pr.streetSign(w, 27.4, 18.8, 1, "Quest St", {font: GAME, bg: "#2f5a8a"})); obj(w => Pr.streetSign(w, 35.4, 27.6, zp, "Pixel Ave", {font: GAME, bg: "#2f5a8a", face: "SE"}));   // (a tile off the string lights' corner post: both reach as high)
    for (const [a, b] of [[26.6, 20.86], [29.4, 16.6]]) obj(w => Pr.bollard(w, a, b, 1.6, "#3a3550"));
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
      cars.push({id: "car:" + k, axis, at, lane, len, from: 8, to: axis === "i" ? 56 : 49.2, bays: axis === "i" ? [14, 45.5] : [13.5, 34]});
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
    { const z = h(55, 8);
      const O = {i0: 52.6, j0: 7.4, i1: 57.6, j1: 10.2, z};
      obj(w => assayOffice(w, O, lessons, NIGHT), {id: "building:office"});
      obj(w => officeFront(w, O, NIGHT), {id: "office:front"});
      footprints["building:office"] = [O.i0 - .1, O.j0 - .1, O.i1 + .1, O.j1 + .4];
      // the clerk at the counter, seated, facing you (the app stands them between the office and its front)
      mine.clerk = {i: O.i0 + 2.9, j: O.j1 - .78, z: z + 6, view: "SW", pose: "typeB", cast: CLERK, name: "clerk"};
      const F = {i0: 61.2, j0: 5.8, i1: 63, j1: 7.6, z};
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
      spot("ask", 55.7, O.j1 + .7, z, "NE");
      // the park round them: trees and beds in the corners, a bench, a lamp by the path; the squirrel and the robin stay
      for (const [k2, a, b, sc] of [["cherry", 49.4, 5.6, .85], ["oak", 48.6, 13, .85], ["apple", 60.4, 15.4, .7]]) if (flat(a, b, sc)) obj(w => Pr.tree(w, k2, a, b, h(a, b), sc));
      for (const [a, b, c] of [[59, 11.8, ["#ff6a8a", "#fff8ec"]]]) obj(w => Pr.bed(w, a - .8, b - .5, a + .8, b + .5, h(a, b), c, "#b9a88e", a));
      obj(w => Pr.bench(w, 52.8, 15.4, h(52, 15), {face: "SE", len: 1.6})); seats(52.8, 15.4, h(52, 15), "SE", 1.6); obj(w => Pr.lamp(w, 57.2, 15.8, h(57, 15), {post: "#3a3550", glass: "#fff0c0"}));
      obj(w => Pr.squirrel(w, 49.4, 5.76, h(49, 5) + 8, {on: "trunkF"}), {id: "squirrel:trunk:park"}); obj(w => Pr.bird(w, 52.8, 15.4, h(52, 15) + 13.4, {kind: "robin", dir: "SE"}), {id: "bird:park:SE"}); }

    /* ---------- the review department: cubicles and paper on the front lawn ---------- */
    const reviewsIn = opts.reviews || {waiting: 0}, RO = {i0: 42, j0: 45, i1: 52.6, j1: 50.6};
    const inOffice = (a, b) => a > RO.i0 - 1.2 && a < RO.i1 + 1.2 && b > RO.j0 - 1 && b < RO.j1 + 1.4;
    const zr = h(48, 47);
    obj(w => reviewOffice(w, {...RO, z: zr}, reviewsIn, NIGHT), {id: "building:reviews"});
    footprints["building:reviews"] = [RO.i0 - .1, RO.j0 - .1, RO.i1 + .1, RO.j1 + .3];
    hits["building:reviews"] = [[RO.i0, RO.j0, RO.i1, RO.j1, zr + 40]];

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
    // few trees, in groups with open grass between them
    const grove = [["cherry", 4.8, 30.6, 1], ["cherry", 7.8, 33.2, .7], ["birch", 21.4, 30.4, 1], ["oak", 24.8, 35.6, 1], ["cherry", 25.2, 39.4, .8],
      ["maple", 4.2, 38, 1], ["pine", 4.2, 43, .8], ["apple", 9.4, 44.2, .85], ["maple", 23.8, 50.4, .85], ["birch", 19.4, 49.4, .8],
      ["oak", 21.6, 12, .95], ["cherry", 25.2, 14.6, .8], ["birch", 37.2, 4.6, .8], ["pine", 11.4, 3.2, .8],
      ["oak", 40.2, 43, .9], ["cherry", 50.4, 41.8, .85], ["maple", 59.6, 43, .8]];
    for (const [k2, a, b, s] of grove) if (flat(a, b, s) && !inOffice(a, b)) obj(w => Pr.tree(w, k2, a, b, h(a, b), s));
    for (const [a, b, c] of [[7.2, 41, ["#b07cf0", "#ff6a8a"]]]) obj(w => Pr.bed(w, a - 1, b - .7, a + 1, b + .7, 1.15, c, "#b9a88e", a));
    for (const [a, b] of [[25.8, 33], [43.4, 43], [24.6, 17.4], [57.4, 45.4]]) if (on(a, b, ["grass"]) && !inOffice(a, b)) obj(w => Pr.shrub(w, a, b, h(a, b), .9, "#3f9a52", ["#ff6a8a", "#ffd04a", null][Math.floor(a) % 3]));
    for (const [a, b, face] of [[15, 30.6, "SW"], [8, 36, "SE"], [19.4, 43, "SW"]]) { obj(w => Pr.bench(w, a, b, h(a, b), {face, len: 1.9})); seats(a, b, h(a, b), face, 1.9); }
    for (const [a, b] of [[10.6, 30.4], [23.4, 38.6]]) obj(w => Pr.lamp(w, a, b, h(a, b)));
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
    const squirrels = [[21.4, 30.52, 6, {on: "trunkF"}], [24.82, 35.6, 8, {on: "trunkR"}], [13.4, 43.2, 1.15, {dir: "SW"}], [22.8, 16.2, 1, {dir: "SE"}], [7.8, 46.6, 1, {dir: "SW"}]];
    // where a squirrel on the ground darts (the app: 0.7 tile the way it faces, and back): people walk round it
    for (const [a, b, , o] of squirrels) if (!o.on) critters.push(o.dir === "SE" ? [a - .2, b - .2, a + .95, b + .2] : [a - .2, b - .2, a + .2, b + .95]);
    for (const [k, [a, b, z, o]] of squirrels.entries()) obj(w => Pr.squirrel(w, a, b, z + (z > 2 ? h(a, b) - 1 : 0), o), {id: (o.on ? "squirrel:trunk:" : "squirrel:" + (o.dir || "SW") + ":") + k});
    for (const [k, [a, b, z, up]] of [[14, 33, 120, 1], [15.4, 31.8, 126, 0], [12.8, 31.6, 116, 0], [16.8, 33.2, 112, 1], [44, 22, 170, 1], [45.4, 21, 176, 0], [-4, 20, 40, 1], [-2.8, 19, 46, 0]].entries()) obj(w => Pr.flyer(w, a, b, z, {up, col: "#efeaf4", tip: "#4a4460"}), {layer: 2, id: "flyer:" + k});
    for (const [k, [a, b, z, o]] of [[40.6, 30.2, zp + 4, {kind: "pigeon"}], [43.4, 34.9, zp + 4, {kind: "pigeon", dir: "SE"}], [39.4, 35.4, zp, {kind: "pigeon"}]].entries()) obj(w => Pr.bird(w, a, b, z, o), {id: "bird:plaza:" + k});
    // pines at the mountain's foot; the waterfall off the edge
    for (const [a, b, s] of [[8, 17, .75], [5, 18, .6]]) if (flat(a, b, s)) obj(w => Pr.tree(w, "pine", a, b, h(a, b), s));
    obj(w => waterfall(w, FALL, NIGHT), {id: "waterfall"});
    // the front lawn: a bench looking out over the edge, a lamp by the path
    obj(w => Pr.bench(w, 46.6, 54, h(46, 54), {face: "SW", len: 1.9})); seats(46.6, 54, h(46, 54), "SW", 1.9); obj(w => Pr.lamp(w, 39.6, 53.6, h(39, 53), {post: "#3a3550", glass: "#fff0c0"}));
    // the edge: a lookout deck with a railing and a coin telescope
    obj(w => { w.box(30.4, 54.2, 1, 33.6, 57.2, 2.4, "#a8743a", {deco: {top: [0, 1, 2, 3, 4].map(k => [30.4, 54.6 + k * .55, 33.6, 54.63 + k * .55, "#7a5428"])}}); });
    obj(w => { Pr.fence(w, 30.4, 57.4, 33.6, 57.4, 2.4, "#3a3550", 10); w.box(32.4, 56.2, 2.4, 32.6, 56.4, 14, "#3a3550"); w.box(32.2, 56.1, 14, 32.9, 56.5, 18, "#3f6fd8"); });

    /* ---------- around the island: islets, clouds, a balloon (A4) ---------- */
    const far = [];   // [ops, layer (-1 behind the island, 1 in front of its underside), alpha, id]
    const isl1 = G.islet(-12, 8, 50, 3.4, th, w => { Pr.tree(w, "cherry", -12, 8, 50, .8); Pr.tree(w, "pine", -13.6, 9.4, 50, .7); });
    const isl2 = G.islet(40, -16, 110, 2.8, th, w => { Pr.tree(w, "maple", 40, -16, 110, .8); Pr.squirrel(w, 40.9, -15.4, 110, {dir: "SW"}); });
    const isl3 = G.islet(77, 46, -110, 2.6, th, w => { Pr.tree(w, "apple", 77, 46, -110, .7); Pr.rock(w, 76, 47, -110, 1); });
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
      tiles += t === "road" && mt && mt.zebra ? "2" : ["walk", "path", "plaza", "grass"].includes(t) ? (mt && mt.h > 4 ? "3" : "1") : !t || t === "void" ? "0" : "3";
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
    // what the app moves (campus-motion.js): the pond runs into the brook and off the edge; blossom drifts off the cherries
    const motion = opts.motion ? {flows: [CampusMotion.flowMap(waterT.filter(([i, j]) => !(i >= 14 && i < 17 && j >= 35 && j < 37) && !(i >= 16 && i < 22 && j >= 34 && j < 37)), (i, j) => j === FALL.j - 1, -2.4)],
      petals: [[4.8, 30.6], [7.8, 33.2], [25.2, 39.4], [25.2, 14.6], [50.4, 41.8], [49.4, 5.6]].map(([a, b]) => P(a, b, h(a, b) + 34)), bulbs: [[36.4, 27.4], [47.6, 27.4], [47.6, 38.4], [36.4, 38.4]].map(([a, b], k, q) => [P(a, b, zp + 60), P(...q[(k + 1) % 4], zp + 60)])} : null;
    const view = K.opsBounds([...W.under, ...W.base, ...tall], 16), island = K.opsBounds([...W.base, ...tall], 4);
    return {P, parts: {island,under: W.under, base: W.base, water: W.water, shadows: W.shadowP, light: [...W.pools, ...W.halos], objs: out, boxes, topParts, hits, racks, rackPanels, beacon, labels, storeys, towers, footprints, streams, lanes: LANES, npcs, rackSpots,
      fountain: P(ci, cj, zp + 20), burner: P(BAL[0], BAL[1], BAL[2] - 21), jets, fall: [P(FALL.i0, FALL.j, -2), P(FALL.i1, FALL.j, -2)], vents, cars, ducks, walk, view: [view[0], view[1] - 20, view[2], view[3]], mine, motion}};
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
    const bulbs = ["#fff0e0", "#ff6a8a", "#7cdcff", "#9cff8a", "#c9a8ff"];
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

  /* the brook's fall off the island's edge: a sheet in strands of three blues that thins out as it drops, foam at the lip */
  function waterfall(W, F, NIGHT) {
    const r = Pr.rnd("fall"), n = 12, w = (F.i1 - F.i0) / n, cols = ["#5aa4e0", "#86c4f0", "#bfe4ff", "#6cb2e8"];
    for (let k = 0; k < n; k++) {
      const a = F.i0 + k * w, L = 150 + r() * 70 - Math.abs(k - n / 2) * 7; let z = -2.2;
      for (let q = 0; z > -L; q++) { const l = 14 + r() * 22, t = -z / L, thin = w * (.5 - .32 * t * r()); W.box(a + w / 2 - thin, F.j + .02, z - l, a + w / 2 + thin, F.j + .12, z, "!" + (NIGHT ? K.shade(cols[(k + q) % 4], .62) : cols[(k * 3 + q) % 4])); z -= l + (t > .55 ? r() * 9 : 0); }
    }
    for (let k = 0; k < 9; k++) { const a = F.i0 + r() * (F.i1 - F.i0 - .3); W.box(a, F.j - .1, -2.3, a + .3, F.j + .2, -1.2 + r(), NIGHT ? "!#a9bcd8" : "!#f2fbff"); }
    for (const [d, q] of [[150, 26], [185, 40], [212, 30]]) W.halo((F.i0 + F.i1) / 2, F.j + .1, -d, q, "#bfe0ff", .3);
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

  const BW = window.BlockyWorld = window.BlockyWorld || {};
  BW.islands = Object.assign(BW.islands || {}, {town: {campus, NI, NJ, LANES}});
})();
