/* What the islands hand the app so it can move them (CampusMotion.swift): the sea's distance to the coast, where each
   stream runs, the telegraph's wires, and small animals drawn in a few poses. Numbers and hidden parts only: the still
   picture stays as it is. */
(function () {
  const K = window.WorldKit, P = K.P, BX = window.CampusParts.BX;
  const b64 = a => { let s = ""; for (let k = 0; k < a.length; k += 8192) s += String.fromCharCode.apply(null, a.subarray(k, k + 8192)); return btoa(s); };
  const RES = 3;   // cells a tile

  /* the sea (and the open sand of the desert, with rock and houses for land): per cell how far the coast is (a byte is 1/40 tile, land 0), row by row along i */
  function seaMap({X0, Y0, XN, YN, isLand}, z, RES = 3) {
    const w = XN * RES, h = YN * RES, d = new Float32Array(w * h).fill(1e6);
    for (let i = 0; i < XN; i++) for (let j = 0; j < YN; j++) if (isLand(i + X0, j + Y0)) for (let a = 0; a < RES; a++) for (let b = 0; b < RES; b++) d[(j * RES + b) * w + i * RES + a] = 0;
    // two sweeps: a step aside costs 1, a step across 1.4
    const pull = (k, q, c) => { if (d[q] + c < d[k]) d[k] = d[q] + c; };
    for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) { const k = y * w + x; if (x) pull(k, k - 1, 1); if (y) { pull(k, k - w, 1); if (x) pull(k, k - w - 1, 1.4); if (x < w - 1) pull(k, k - w + 1, 1.4); } }
    for (let y = h - 1; y >= 0; y--) for (let x = w - 1; x >= 0; x--) { const k = y * w + x; if (x < w - 1) pull(k, k + 1, 1); if (y < h - 1) { pull(k, k + w, 1); if (x) pull(k, k + w - 1, 1.4); if (x < w - 1) pull(k, k + w + 1, 1.4); } }
    return {i0: X0, j0: Y0, ni: XN, nj: YN, w, h, z, data: b64(Uint8Array.from(d, v => Math.min(255, Math.round(v / RES * 40))))};
  }

  /* running water: per cell how far it still has to go to where it leaves (a byte is 1/4 tile, 0 is no water) and the
     thread of current it belongs to, so strokes of light can run along the threads. tiles: [[i, j]], out(i, j): it leaves
     here, ground(a, b): how high the land is */
  function flowMap(tiles, out, z, ground) {
    if (!tiles.length) return null;
    const is = tiles.map(t => t[0]), js = tiles.map(t => t[1]), i0 = Math.min(...is), j0 = Math.min(...js), ni = Math.max(...is) - i0 + 1, nj = Math.max(...js) - j0 + 1, w = ni * RES, h = nj * RES;
    const wet = new Uint8Array(w * h), d = new Uint8Array(w * h), lane = new Uint8Array(w * h), from = new Uint8Array(w * h); let q = [];
    for (const [i, j] of tiles) for (let a = 0; a < RES; a++) for (let b = 0; b < RES; b++) wet[((j - j0) * RES + b) * w + (i - i0) * RES + a] = 1;
    for (const [i, j] of tiles) if (out(i, j)) for (let a = 0; a < RES; a++) for (let b = 0; b < RES; b++) { const k = ((j - j0) * RES + b) * w + (i - i0) * RES + a; d[k] = 1; lane[k] = 1 + (Math.imul((i - j) * RES + a - b + 900, 2654435761) >>> 25) * 2 % 254; q.push(k); }
    for (let step = 1; q.length; step++) {
      const next = []; for (const k of q) for (const [n, ok, way] of [[k - w, k >= w, 1], [k - 1, k % w, 2], [k + 1, (k + 1) % w, 3], [k + w, k + w < w * h, 4]]) if (ok && wet[n] && !d[n]) {
        // straight on it is the same thread; a turn starts one of its own, so no two side by side run in step
        d[n] = Math.min(255, 1 + Math.round(step / RES * 4)); from[n] = way; lane[n] = !from[k] || from[k] === way ? lane[k] : 1 + (Math.imul(n + 77, 2654435761) >>> 24) % 254; next.push(n);
      }
      q = next;
    }
    // what stands before the water and hides it (a bank, a rock) keeps its cells dark: look from the cell towards the viewer
    if (ground) for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) { const k = y * w + x, a = i0 + (x + .5) / RES, b = j0 + (y + .5) / RES; if (d[k]) for (let s = .15; s < 4; s += .15) if (ground(a + s, b + s) > z + s * 16 / 1.08) { d[k] = 0; break; } }
    return {i0, j0, ni, nj, w, h, z, data: b64(d), lane: b64(lane)};
  }

  /* a wire's line on screen, as `wire` hangs it */
  const hung = (a0, b0, z0, a1, b1, z1, sag, n = 12) => Array.from({length: n + 1}, (_, k) => { const t = k / n; return P(a0 + (a1 - a0) * t, b0 + (b1 - b0) * t, z0 + (z1 - z0) * t - sag * 4 * t * (1 - t)); });

  /* a dolphin or a fish on its way along i, nose up or down by `a` (radians), round (0, 0, 0): a body of short blocks */
  function swimmer(kind, a, NIGHT) {
    const ops = [], c = Math.cos(a), s = Math.sin(a), D = kind === "dolphin", back = D ? "#5f86a8" : "#ff8a5c", belly = D ? "#dfeaf0" : "#ffe0c0", k = D ? 1 : .42;
    const seg = (u0, u1, v, h0, h1, col, low) => { const um = (u0 + u1) / 2, i = um * c * k, z = um * s * 16 * k, hw = (u1 - u0) / 2 * k + .015; if (low) BX(ops, i - hw, -v * k, z + h0 * k, i + hw, v * k, z + (h0 + 2) * k, belly); BX(ops, i - hw, -v * k, z + (h0 + (low ? 2 : 0)) * k, i + hw, v * k, z + h1 * k, col); };
    seg(-1.5, -1.2, .34, 1.5, 3, K.shade(back, .8)); seg(-1.2, -.8, .08, 1, 4, back); seg(-.8, -.3, .17, 0, 6, back, 1); seg(-.3, .35, .24, -1, 8, back, 1);
    if (D) seg(-.15, .15, .05, 8, 13, K.shade(back, .85));
    seg(.35, .8, .2, 0, 7, back, 1); if (D) { seg(.8, 1.15, .1, 1, 4, back); const e = P(.62 * c, .21, (.62 * s * 16) + 4.6); ops.push(["p", [e[0] - .8, e[1] - .8, e[0] + .8, e[1] - .4, e[0] + .8, e[1] + 1, e[0] - .8, e[1] + .6], NIGHT ? "#0c1018" : "#1c2430", null, 0]); }
    return ops;
  }
  const PITCH = [.95, .5, 0, -.5, -.95];
  /* the hidden parts the app takes out when it needs them: "swim:<kind>:<pose>" */
  const swimmers = (kinds, NIGHT) => kinds.flatMap(kind => PITCH.map((a, k) => ({ops: swimmer(kind, a, NIGHT), key: 0, id: "swim:" + kind + ":" + k})));

  window.CampusMotion = {seaMap, flowMap, hung, swimmers};
})();
