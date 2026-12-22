/* What the islands share (blocky-campus.js, blocky-harbour.js, blocky-western.js): the provider towers with a storey per
   project and a blade sign per storey, the Server room's front, the assay office, the review department, the mine's
   headframe, wheel and cart, the reviewers and the clerk, falls, trees and small things. Built with the world kit. */
(function () {
  const K = window.WorldKit, Pr = window.Props, G = window.Ground, Bd = window.Build, B = window.BlockyCast, P = K.P, T = K.T;
  const FONTS = K.FONTS, GAME = FONTS.game, TEXT = FONTS.text, MONO = FONTS.mono;
  const f = v => (+v).toFixed(2);
  const esc = s => String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
  /* a provider's mark as 7×7 pixels (D55): a spark for Claude, a rosette for ChatGPT, simplified, in the blocky style */
  const MARKS = {
    claude: ["x..x..x", ".x.x.x.", "..xxx..", "xxxxxxx", "..xxx..", ".x.x.x.", "x..x..x"],
    chatgpt: ["..xxx..", ".x...x.", "x.x.x.x", "x..x..x", "x.x.x.x", ".x...x.", "..xxx.."]
  };
  /* the assay office's clerk (original): bald with a grey walrus moustache, half-moon glasses, a mustard cardigan over
     a cream shirt; never in a hurry, rarely pleased. And the two miners: overalls, yellow hard hats. */
  const CLERK = {role: "clerk", skin: "#e8b896", hair: "#cfc8bf", hairStyle: "bald", top: "#c9962e", outfit: "cardigan", under: "#efe6d0", legs: "#5a5a6a", shoes: "#4a3424",
    brows: "#9a948f", extra: "glasses", glasses: "#3a2a20", moustache: "#cfc8bf", wide: 1.12, tall: .96};
  /* the review department (original people): shirts in shades of beige, ties nobody chose, lanyards; they read every pull
     request and have never once been excited about it */
  const REVIEWERS = [
    {role: "reviewer", skin: "#f0c8a4", hair: "#6a5a48", hairStyle: "short", top: "#e6e0cc", outfit: "suit", shirt: "#e6e0cc", tie: "#8a6a3a", legs: "#6a6456", shoes: "#3a2e26", brows: "#5a4a3a", extra: "glasses", glasses: "#4a4038", tall: 1.04},
    {role: "reviewer", skin: "#c98a62", hair: "#8a8478", hairStyle: "bun", top: "#a8a08c", outfit: "cardigan", under: "#ece6d6", legs: "#5a5a66", shoes: "#3a2e26", brows: "#5a5248", extra: "lanyard"},
    {role: "reviewer", skin: "#f2cdb0", hair: "#b8a890", hairStyle: "bald", top: "#cdd4d8", outfit: "suit", shirt: "#cdd4d8", tie: "#5a6a4a", legs: "#4e5260", shoes: "#2a2433", brows: "#9a8a70", moustache: "#a89878", wide: 1.14, tall: .95},
    {role: "reviewer", skin: "#6e4630", hair: "#2b1d24", hairStyle: "buzz", top: "#d8ceb0", outfit: "suit", shirt: "#d8ceb0", tie: "#7a4a4a", legs: "#5a5448", shoes: "#2a2433", brows: "#1a1116", extra: "glasses", glasses: "#2a2433"}];
  const PASTEL = ["#9fd0ff", "#b8f0c8", "#c8d8ff", "#ffe0b0", "#d8c8ff", "#c8f0f0"];
  const hash = s => { let h = 7; for (const c of String(s)) h = (h * 31 + c.charCodeAt(0)) >>> 0; return h; };
  /* the same blade with only its floor number (1 is the lowest), a big pixel digit, for when the names would be too
     small to read: same brackets, board, colours and "!" as the name board, from the same corner, so the app can swap them */
  const DIGITS = ["111101101101111", "010110010010111", "111001111100111", "111001011001111", "101101111001001",
    "111100111001111", "111100111101111", "111001010010010", "111101111101111", "111101111001111"];
  const inside = (x, y, poly) => { let c = false; for (let k = 0, q = poly.length - 1; k < poly.length; q = k++) { const [a, b] = poly[k], [d, e] = poly[q]; if ((b > y) !== (e > y) && x < (d - a) * (y - b) / (e - b) + a) c = !c; } return c; };
  const segD = (a, b, p, q) => { const dx = q[0] - p[0], dy = q[1] - p[1], t = Math.max(0, Math.min(1, ((a - p[0]) * dx + (b - p[1]) * dy) / (dx * dx + dy * dy || 1))); return Math.hypot(p[0] + dx * t - a, p[1] + dy * t - b); };
  const lineD = (a, b, L) => { let d = 1e9; for (let k = 1; k < L.length; k++) if (L[k - 1] && L[k]) d = Math.min(d, segD(a, b, L[k - 1], L[k])); return d; };
  // a line of corners rounded off (Chaikin)
  const soft = (L, n = 2) => { for (; n--;) { const o = [L[0]]; for (let k = 1; k < L.length; k++) { const p = L[k - 1], q = L[k]; o.push([p[0] * .75 + q[0] * .25, p[1] * .75 + q[1] * .25], [p[0] * .25 + q[0] * .75, p[1] * .25 + q[1] * .75]); } o.push(L[L.length - 1]); L = o; } return L; };
  const chain = (...P) => P.slice(1).map((q, k) => [P[k], q]);
  const hsh = (i, j) => (Math.imul(i + 11, 73856093) ^ Math.imul(j + 7, 19349663)) >>> 9;   // an even scatter, without diagonals
  const GEMS = ["#ff5a7a", "#3fd0e0", "#5a8cff", "#9a7cff", "#4ae08a", "#ff9a3a"];
  /* ---------- the jungle's trees: few boxes each, painted straight in order (back to front, low to high) ---------- */
  const BX = (ops, a0, b0, z0, a1, b1, z1, c, o) => { for (const q of K.World.boxOps(a0, b0, z0, a1, b1, z1, c, o)) ops.push(q); };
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
  /* ---------- the review department: two rows of grey cubicles under strip lights, open at the front and the top so the
     people and their paper read from the campus. in: {waiting: pull requests to read, busy: how many are reading} ---------- */
  function reviewOffice(W, O, R, NIGHT) {
    const {i0, j0, i1, j1, z} = O, H = 40, WALL = "#d6d0bc", IN = "#cfc9b4", CAP = "#8f8a7a", PART = "#9c9a96", PCAP = "#7c7a78", DESK = "#c8b898";
    const zf = z + 1.6, waiting = Math.max(0, R.waiting | 0), busy = Math.max(0, Math.min(4, R.busy == null ? 4 : R.busy | 0));
    // the floor: worn carpet tiles
    const tiles = []; for (let a = 0; a < Math.floor(i1 - i0); a++) for (let b = 0; b < Math.floor(j1 - j0); b++) if ((a + b) % 2) tiles.push([i0 + .3 + a, j0 + .3 + b, i0 + 1.3 + a, j0 + 1.3 + b, "#7f8490"]);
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
  function jungleTree(ops, t, z, r) {
    const {a, b, H, r: R, c} = t, d = K.shade(c, .66), l = K.tint(c, .09), X = R * (.86 + r() * .3), Y = R * (.86 + r() * .3);
    if (t.rim && H > 14) BX(ops, a - .13, b - .13, z, a + .13, b + .13, z + H * .8, "#6b4a34");
    const k = Math.min(1, H / 30) * (.85 + r() * .5), zc = z + Math.max(2, H * .5), e = (r() - .5) * .4, f = (r() - .5) * .4;
    const sp = (x0, y0, x1, y1, n, col) => { const o = []; for (let q = 0; q < n; q++) { const u = x0 + (x1 - x0 - .3) * r(), v = y0 + (y1 - y0 - .3) * r(); o.push([u, v, u + .24, v + .24, col]); } return o; };
    const side = (p0, p1, z0, z1, n) => { const o = []; for (let q = 0; q < n; q++) { const u = p0 + (p1 - p0 - .3) * r(), v = z0 + (z1 - z0 - 4) * r(); o.push([u, v, u + .26, v + 3, q % 2 ? l : d]); } return o; };
    BX(ops, a - X * .8, b - Y * .8, zc, a + X * .8, b + Y * .8, zc + 7 * k, d);
    BX(ops, a - X, b - Y, zc + 7 * k, a + X, b + Y, zc + 20 * k, c, {deco: {top: sp(a - X, b - Y, a + X, b + Y, 2, l), front: side(a - X, a + X, zc + 7 * k, zc + 20 * k, 2), right: side(b - Y, b + Y, zc + 7 * k, zc + 20 * k, 2)}});
    if (r() < .6) { const q = R * .42, u = a + X * .75, v = b + (r() - .6) * Y; BX(ops, u - q, v - q, zc + 4 * k, u + q, v + q, zc + 15 * k, K.shade(c, .92)); }
    BX(ops, a - X * .68 + e, b - Y * .68 + f, zc + 20 * k, a + X * .68 + e, b + Y * .68 + f, zc + 30 * k, l, {deco: {top: sp(a - X * .6 + e, b - Y * .6 + f, a + X * .6 + e, b + Y * .6 + f, 2, t.bloom ? "#ff8f7a" : K.tint(c, .2))}});
    if (R > 1.45) BX(ops, a - X * .34 - e, b - Y * .34 - f, zc + 30 * k, a + X * .34 - e, b + Y * .34 - f, zc + 36 * k, K.tint(c, .16));
  }
  /* logs lying along an axis: n wide, rows high, sawn ends pale */
  function logs(w, a, b, z, ax, n, len) {
    for (let q = 0; q < n; q++) for (let k = 0; k < n - q; k++) { const o = (k - (n - q - 1) / 2) * .52, z0 = z + q * 6.6, c = (k + q) % 2 ? "#8a5f3e" : "#7b5335"; if (ax === "i") w.box(a - len / 2, b + o - .24, z0, a + len / 2, b + o + .24, z0 + 6.4, {front: c, top: K.tint(c, .1), right: "#e2bf8c"}); else w.box(a + o - .24, b - len / 2, z0, a + o + .24, b + len / 2, z0 + 6.4, {front: "#e2bf8c", top: K.tint(c, .1), right: c}); }
  }
  function stump(w, a, b, z, s) { const q = .34 * s; w.box(a - q, b - q, z, a + q, b + q, z + 6 * s, "#7b5335", {deco: {top: [[a - q * .75, b - q * .75, a + q * .75, b + q * .75, "#e2bf8c"], [a - q * .35, b - q * .35, a + q * .35, b + q * .35, "#cfa56e"]]}}); }
  function crate(w, a, b, z, q, ore) { w.box(a - q, b - q, z, a + q, b + q, z + q * 26, "#b98a5c", {deco: {front: [[a - q, z + q * 11, a + q, z + q * 13, "#7a5638"]], right: [[b - q, z + q * 11, b + q, z + q * 13, "#7a5638"]], top: [[a - q + .06, b - q + .06, a + q - .06, b + q - .06, ore ? "#5a4e48" : "#c99a6a"]]}}); if (ore) for (const [k, [x, y]] of [[-.2, -.1], [.05, .1], [-.02, -.24], [.12, -.08]].entries()) w.box(a + x - .09, b + y - .09, z + q * 26 + .02, a + x + .09, b + y + .09, z + q * 26 + 2, k % 2 ? "!" + GEMS[k] : "#8a7a6e"); }
  // a rock in the sea with foam round its foot
  function seaRock(w, a, b, z, s, NIGHT, k) {
    const r = Pr.rnd("stone" + k), C = ["#8f847a", "#9c9187", "#847a70"], f = NIGHT ? "#8fc8e0" : "#ffffff";
    w.box(a - .85 * s, b - .8 * s, z, a + .85 * s, b + .8 * s, z + .5, f, {opacity: .75, noStroke: true}); w.box(a - .62 * s, b - .6 * s, z + .5, a + .6 * s, b + .56 * s, z + 5 * s, C[k % 3]); w.box(a - .42 * s, b - .46 * s, z + 5 * s, a + .3 * s, b + .28 * s, z + (9 + r() * 6) * s, C[(k + 1) % 3]); w.box(a + .62 * s, b - .2 * s, z + .5, a + 1 * s, b + .3 * s, z + 3 * s, C[(k + 2) % 3]);
  }
  // low growth: a round bush, and a fern whose leaves bend out of one heart
  function bush(ops, a, b, z, q, r) { const R = q.r, H = q.H, c = q.c, e = (r() - .5) * .2; BX(ops, a - R * .8, b - R * .8, z, a + R * .8, b + R * .8, z + H * .3, K.shade(c, .72)); BX(ops, a - R, b - R, z + H * .3, a + R, b + R, z + H * .72, c); BX(ops, a - R * .62 + e, b - R * .62 - e, z + H * .72, a + R * .62 + e, b + R * .62 - e, z + H, K.tint(c, .1)); if (r() < .3) for (let k = 0; k < 2; k++) { const x = a + (r() - .5) * R, y = b + (r() - .5) * R; BX(ops, x - .08, y - .08, z + H, x + .08, y + .08, z + H + 1.4, ["#ff8f7a", "#fff8ec", "#ff9ab0"][k]); } }
  function oreHeap(w, a, b, z) { const r = Pr.rnd("heap"); for (let k = 0; k < 30; k++) { const t = k * 2.4, d = 1 - k / 30, q = .2 + r() * .12, x = a + Math.cos(t) * d * .8, y = b + Math.sin(t) * d * .7, zz = z + (1 - d) * 11; w.box(x - q, y - q, k < 14 ? z : zz - 3, x + q, y + q, zz + 3.4, ["#7a6a60", "#6a5a52", "#8a7a6e"][k % 3]); } for (const [k, [x, y, zz]] of [[.5, .3, 7], [-.3, .62, 5.4], [.1, .1, 14.6]].entries()) w.box(a + x - .11, b + y - .11, z + zz, a + x + .11, b + y + .11, z + zz + 3, "!" + [GEMS[0], GEMS[3], GEMS[1]][k]); w.shadowEllipse(a, b, .9, z); }
  function pitProps(w, a, b, z) { for (const [k, v] of [[0, -.45], [0, 0], [0, .45], [1, -.22], [1, .22], [2, 0]]) w.box(a - 1, b + v - .2, z + k * 6, a + 1, b + v + .2, z + k * 6 + 5.8, ["#a9774c", "#9a6a42", "#b5835a"][k], {deco: {right: [[b + v - .1, z + k * 6 + 1.6, b + v + .1, z + k * 6 + 4.2, "#d9b080"]]}}); }
  function barrel(w, a, b, z) { w.box(a - .24, b - .24, z, a + .24, b + .24, z + 11, "#8a5a3a", {deco: {front: [[a - .24, z + 2.4, a + .24, z + 3.6, "#4a4654"], [a - .24, z + 7.6, a + .24, z + 8.8, "#4a4654"]], right: [[b - .24, z + 2.4, b + .24, z + 3.6, "#4a4654"], [b - .24, z + 7.6, b + .24, z + 8.8, "#4a4654"]], top: [[a - .17, b - .17, a + .17, b + .17, "#6a4430"]]}}); }
  /* a fall off an island's edge: a sheet in strands of three blues. o: z the lip, drop how far it falls, arc how far out it
     swings (tiles along j), solid: it lands in water below, so it keeps together; else it thins out into the sky */
  function waterfall(W, F, NIGHT, o) {
    const r = Pr.rnd("fall" + F.i0), n = Math.round((F.i1 - F.i0) * 6), w = (F.i1 - F.i0) / n, cols = ["#5aa4e0", "#86c4f0", "#bfe4ff", "#6cb2e8"], out = t => F.j + .01 + o.arc * Math.sqrt(t);
    for (let k = 0; k < n; k++) {
      const a = F.i0 + k * w, L = o.solid ? o.drop : o.drop * .72 + r() * o.drop * .33 - Math.abs(k - n / 2) * 7; let z = 0;
      for (let q = 0; z < L; q++) { const l = Math.min(L - z, o.solid ? 5 + r() * 9 : 9 + r() * 14), t = z / o.drop, thin = w * (o.solid ? .52 : .5 - .32 * t * r()), ja = out(t), jb = out((z + l) / o.drop) + .06; W.box(a + w / 2 - thin, ja, o.z - z - l - 1, a + w / 2 + thin, jb, o.z - z, "!" + (NIGHT ? K.shade(cols[(k + q) % 4], .74) : cols[(k * 3 + q * 2 + (r() * 2 | 0)) % 4])); z += l + (!o.solid && t > .55 ? r() * 9 : 0); }
    }
    // a crest of foam along the whole lip: water, foam and sheet meet without a gap
    for (let k = 0; k < n; k++) { const a = F.i0 + k * w; W.box(a, F.j + .002, o.z - 1.6, a + w, F.j + .26 + r() * .1, o.z + .5 + r() * .8, NIGHT ? "!#a9bcd8" : "!#f2fbff"); }
    if (!o.solid) for (const [d, q] of [[.7, 26], [.88, 40], [1, 30]]) W.halo((F.i0 + F.i1) / 2, out(d), o.z - d * o.drop, q, "#bfe0ff", .3);
  }

  window.CampusParts = {
    FONTS, GAME, TEXT, MONO, f, esc, MARKS, CLERK, REVIEWERS, PASTEL, hash, DIGITS, inside, segD, lineD, soft, chain,
    hsh, GEMS, BX, tower, roofBoard, blade, bladeNumber, serverFront, assayOffice, reviewOffice, headframe, sheave,
    oreCart, swimRounds, jungleTree, logs, stump, crate, seaRock, bush, oreHeap, pitProps, barrel, waterfall
  };
})();
