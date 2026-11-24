// Draws every hero animation frame by frame from the sprites in assets/heroes.
// Each sprite is cut into parts: cape (what trails behind), two legs, the body, the weapon arm and the
// weapon. A pose turns the body round the hips, the arm round the shoulder and the weapon round the
// hand, strides the legs and lifts or tilts the whole hero. Turned parts are drawn through an 8x
// Scale2x copy of the sprite (RotSprite) so their lines stay clean. Frames go to
// assets/fx/hero_<sprite>_<anim>.{png,json}.
// No dependencies. Run from the repo root: node scripts/animate_heroes.cjs
const fs = require('fs'), zlib = require('zlib');

const FW = 130, FH = 110, PX = 60, PY = 100, FPS = 15;

function readPng(file) {
  const b = fs.readFileSync(file), idat = [];
  let o = 8, w = 0, h = 0;
  while (o < b.length) {
    const l = b.readUInt32BE(o), t = b.toString('ascii', o + 4, o + 8);
    if (t === 'IHDR') { w = b.readUInt32BE(o + 8); h = b.readUInt32BE(o + 12); }
    if (t === 'IDAT') idat.push(b.subarray(o + 8, o + 8 + l));
    o += 12 + l;
  }
  const raw = zlib.inflateSync(Buffer.concat(idat)), rgba = Buffer.alloc(w * h * 4);
  for (let y = 0; y < h; y++) raw.copy(rgba, y * w * 4, y * (w * 4 + 1) + 1, (y + 1) * (w * 4 + 1));
  return { w, h, rgba };
}

const table = Array.from({ length: 256 }, (_, n) => {
  let c = n;
  for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
  return c >>> 0;
});
const crc = (b) => { let c = 0xffffffff; for (const v of b) c = table[(c ^ v) & 255] ^ (c >>> 8); return (c ^ 0xffffffff) >>> 0; };
const chunk = (type, data) => {
  const t = Buffer.concat([Buffer.from(type), data]), len = Buffer.alloc(4), sum = Buffer.alloc(4);
  len.writeUInt32BE(data.length); sum.writeUInt32BE(crc(t));
  return Buffer.concat([len, t, sum]);
};
function writePng(file, rgba, w, h) {
  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(w, 0); ihdr.writeUInt32BE(h, 4); ihdr[8] = 8; ihdr[9] = 6;
  const rows = Buffer.alloc((w * 4 + 1) * h);
  for (let y = 0; y < h; y++) rgba.copy(rows, y * (w * 4 + 1) + 1, y * w * 4, (y + 1) * w * 4);
  fs.writeFileSync(file, Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', ihdr), chunk('IDAT', zlib.deflateSync(rows, { level: 9 })), chunk('IEND', Buffer.alloc(0))]));
}

const nearLine = (x, y, ax, ay, bx, by, r) => {
  const dx = bx - ax, dy = by - ay, u = Math.max(0, Math.min(1, ((x - ax) * dx + (y - ay) * dy) / (dx * dx + dy * dy)));
  return Math.hypot(x - ax - u * dx, y - ay - u * dy) <= r;
};

// foot: x the hero stands on; hand: the weapon grip; shoulder: the weapon arm's pivot;
// hip: the row where the legs start; legX: the column that splits back leg from front leg;
// tip: the far end of the weapon (for the swing trail).
const heroes = {
  knight_m: { job: 'knight', foot: 34, hand: [46, 36], shoulder: [40, 18], hip: 37, legX: 31, tip: [73, 51],
    weapon: (x, y) => x >= 45 && y >= 31 && !(x <= 48 && y >= 49),
    trail: (x, y) => x < 21 && y >= 20 },
  knight_f: { job: 'knight', foot: 28, hand: [38, 35], shoulder: [34, 18], hip: 34, legX: 30, tip: [61, 47],
    weapon: (x, y) => x >= 37 && y >= 31 && !(x <= 39 && y >= 45),
    trail: (x, y) => (x < 19 && y >= 24) || (x < 19 && y < 20) },
  mage_m: { job: 'mage', foot: 22, hand: [41, 34], shoulder: [32, 27], hip: 42, legX: 26, tip: [46, 14],
    weapon: (x, y) => nearLine(x, y, 45, 17, 35, 53, 2.2) || Math.hypot(x - 46, y - 14) < 8 || (x > 44 && y < 24),
    trail: (x, y) => x < 14 && y >= 24 },
  mage_f: { job: 'mage', foot: 24, hand: [37, 30], shoulder: [31, 24], hip: 40, legX: 26, tip: [43, 10],
    weapon: (x, y) => nearLine(x, y, 42, 15, 33, 40, 2.2) || Math.hypot(x - 43, y - 10) < 8 || (x > 42 && y < 26),
    trail: (x, y) => x < 11 && y >= 26 },
  archer_m: { job: 'archer', foot: 25, hand: [43, 33], shoulder: [33, 21], hip: 38, legX: 27, tip: [45, 13],
    weapon: (x, y) => x > 43 - (y - 12) * 0.22 && !(y >= 29 && y <= 36 && x <= 45),
    trail: (x, y) => x < 20 && y >= 24,
    bowTop: [45, 13], bowBottom: [36, 46] },
  archer_f: { job: 'archer', foot: 24, hand: [40, 32], shoulder: [31, 22], hip: 37, legX: 27, tip: [42, 11],
    weapon: (x, y) => x > 41 - (y - 10) * 0.22 && !(y >= 28 && y <= 35 && x <= 43),
    trail: (x, y) => x < 18 && y >= 28,
    bowTop: [42, 11], bowBottom: [34, 44] },
};

// ---- affine maps [a, b, c, d, e, f]: (x, y) -> (a x + c y + e, b x + d y + f)
const mul = (A, B) => [A[0] * B[0] + A[2] * B[1], A[1] * B[0] + A[3] * B[1], A[0] * B[2] + A[2] * B[3], A[1] * B[2] + A[3] * B[3], A[0] * B[4] + A[2] * B[5] + A[4], A[1] * B[4] + A[3] * B[5] + A[5]];
const T = (x, y) => [1, 0, 0, 1, x, y];
/** Turns clockwise on screen by deg round (px, py). */
const R = (deg, px, py) => {
  const r = (deg * Math.PI) / 180, c = Math.cos(r), s = Math.sin(r);
  return mul(T(px, py), mul([c, s, -s, c, 0, 0], T(-px, -py)));
};
const inv = (A) => {
  const det = A[0] * A[3] - A[1] * A[2], a = A[3] / det, b = -A[1] / det, c = -A[2] / det, d = A[0] / det;
  return [a, b, c, d, -(a * A[4] + c * A[5]), -(b * A[4] + d * A[5])];
};
const apply = (A, x, y) => [A[0] * x + A[2] * y + A[4], A[1] * x + A[3] * y + A[5]];
const turned = (A) => Math.abs(A[1]) > 0.004 || Math.abs(A[2]) > 0.004;

function scale2x(src, w, h) {
  const out = new Uint32Array(w * h * 4), W = w * 2;
  const at = (x, y) => (x < 0 || y < 0 || x >= w || y >= h ? 0 : src[y * w + x]);
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
    const E = src[y * w + x], B = at(x, y - 1), D = at(x - 1, y), F = at(x + 1, y), H = at(x, y + 1);
    let e0 = E, e1 = E, e2 = E, e3 = E;
    if (B !== H && D !== F) { e0 = D === B ? D : E; e1 = B === F ? F : E; e2 = D === H ? D : E; e3 = H === F ? F : E; }
    out[2 * y * W + 2 * x] = e0; out[2 * y * W + 2 * x + 1] = e1;
    out[(2 * y + 1) * W + 2 * x] = e2; out[(2 * y + 1) * W + 2 * x + 1] = e3;
  }
  return out;
}

const NONE = 0, BODY = 1, CAPE = 2, LEG_B = 3, LEG_F = 4, ARM = 5, WEAPON = 6;

/** The sprite with its part map, its 8x copy and what shows on the body where the arm was. */
function rig(hero, sprite) {
  const { w, h, rgba } = sprite, part = new Uint8Array(w * h), fill = new Uint32Array(w * h);
  const px = new Uint32Array(w * h);
  for (let i = 0; i < w * h; i++) px[i] = rgba.readUInt32LE(i * 4);
  const [sx, sy] = hero.shoulder, [hx, hy] = hero.hand;
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
    const i = y * w + x;
    if (!rgba[i * 4 + 3]) continue;
    part[i] = hero.weapon(x, y) ? WEAPON : hero.trail(x, y) ? CAPE
      : nearLine(x, y, sx, sy, hx, hy, hero.armR ?? 3.5) && x >= sx - 3 ? ARM
      : y >= hero.hip ? (x >= hero.legX ? LEG_F : LEG_B) : BODY;
  }
  // under the arm: the darkest body pixel just inside it, so the far side reads as shadow
  const lum = (c) => (c & 255) + ((c >>> 8) & 255) + ((c >>> 16) & 255);
  for (let i = 0; i < w * h; i++) {
    if (part[i] !== ARM) continue;
    const x = i % w;
    for (let k = 1; k <= 4 && x - k >= 0; k++)
      if (part[i - k] === BODY && (!fill[i] || lum(px[i - k]) < lum(fill[i]))) fill[i] = px[i - k];
  }
  let big = px, bw = w, bh = h;
  for (let k = 0; k < 3; k++) { big = scale2x(big, bw, bh); bw *= 2; bh *= 2; }
  return { w, h, px, part, fill, big };
}

const ease = (a, b, u) => a + (b - a) * (u * u * (3 - 2 * u));
/** Pose frames between keys: [[frame, {pose}], ...]; each value eases to the next key. */
function track(keys, phaseStep = 0.5) {
  const end = keys[keys.length - 1][0], out = [];
  for (let f = 0; f <= end; f++) {
    let i = 0;
    while (i < keys.length - 2 && keys[i + 1][0] <= f) i++;
    const [fa, a] = keys[i], [fb, b] = keys[i + 1], u = fb === fa ? 1 : Math.min(1, (f - fa) / (fb - fa));
    const pose = {};
    for (const k of new Set([...Object.keys(a), ...Object.keys(b)])) pose[k] = ease(a[k] ?? 0, b[k] ?? 0, u);
    // a trail belongs to its key frame only
    pose.smear = f === fa ? a.smear ?? 0 : f === fb ? b.smear ?? 0 : 0;
    pose.phase = f * phaseStep;
    out.push(pose);
  }
  return out;
}

const bayer = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5];
// swing trails, dark to bright: steel for the blade, violet for the staff
const SMEAR = { knight: [[150, 140, 196], [204, 198, 236], [246, 244, 255]], mage: [[84, 44, 160], [154, 72, 236], [230, 200, 255]], archer: [[150, 140, 196], [204, 198, 236], [246, 244, 255]] };

/** The world maps of one pose. */
function maps(hero, h, p) {
  const left = PX - hero.foot, top = PY - h + 1;
  let root = T(left, top);
  if (p.flip >= 0.5) root = mul([-1, 0, 0, 1, 2 * PX + 1, 0], root);
  root = mul(R(p.tilt ?? 0, PX + 0.5, PY + 1), root);
  root = mul(T(p.slide ?? 0, -(p.lift ?? 0)), root);
  const shift = p.shift ?? ((p.front ?? 0) + (p.back ?? 0)) / 2;
  const body = mul(root, mul(T(shift, p.crouch ?? 0), R(p.body ?? 0, hero.foot + 0.5, hero.hip)));
  const arm = mul(body, R(p.arm ?? 0, hero.shoulder[0] + 0.5, hero.shoulder[1] + 0.5));
  const weapon = mul(arm, R(p.wrist ?? 0, hero.hand[0] + 0.5, hero.hand[1] + 0.5));
  return { root, body, arm, weapon, shift };
}

function render(hero, r, pose, prev) {
  const { w, h, px, part, fill, big } = r, out = Buffer.alloc(FW * FH * 4), BW = w * 8;
  const p = { flap: 1, ...pose }, m = maps(hero, h, p);
  const { flash = 0, fade = 0, draw = 0 } = p;
  const put = (dx, dy, c) => {
    if (fade > 0 && bayer[(dy % 4) * 4 + (dx % 4)] / 15 < fade) return;
    const o = (dy * FW + dx) * 4;
    out[o] = Math.round((c & 255) + (255 - (c & 255)) * flash * 0.75);
    out[o + 1] = Math.round(((c >>> 8) & 255) + (255 - ((c >>> 8) & 255)) * flash * 0.75);
    out[o + 2] = Math.round(((c >>> 16) & 255) + (255 - ((c >>> 16) & 255)) * flash * 0.75);
    out[o + 3] = 255;
  };
  // colour of a part at sprite point (sx, sy), or 0
  const sample = (sx, sy, want, smooth) => {
    if (smooth) {
      const X = Math.floor(sx * 8), Y = Math.floor(sy * 8);
      if (X < 0 || Y < 0 || X >= BW || Y >= h * 8) return 0;
      const i = (Y >> 3) * w + (X >> 3), got = part[i];
      if (got === want) return big[Y * BW + X];
      return want === BODY && got === ARM ? fill[i] : 0;
    }
    const x = Math.floor(sx), y = Math.floor(sy);
    if (x < 0 || y < 0 || x >= w || y >= h) return 0;
    const i = y * w + x, got = part[i];
    if (got === want) return px[i];
    return want === BODY && got === ARM ? fill[i] : 0;
  };
  const layer = (M, want, warp) => {
    const I = inv(M), smooth = turned(M);
    for (let dy = 0; dy < FH; dy++) for (let dx = 0; dx < FW; dx++) {
      let [sx, sy] = apply(I, dx + 0.5, dy + 0.5);
      if (warp) [sx, sy] = warp(sx, sy);
      const c = sample(sx, sy, want, smooth);
      if (!(c >>> 24)) continue;
      // a drawn bow loses its resting string; the pulled one goes in below
      if (want === WEAPON && draw > 0.05 && Math.min(c & 255, (c >>> 8) & 255, (c >>> 16) & 255) > 150) continue;
      put(dx, dy, c);
    }
  };
  // legs stride: hips follow the body, feet go to their own offset, the hips drop by crouch
  const legs = (want, foot) => {
    const I = inv(m.root), smooth = turned(m.root), span = h - hero.hip, crouch = p.crouch ?? 0;
    for (let dy = 0; dy < FH; dy++) for (let dx = 0; dx < FW; dx++) {
      const [u, v] = apply(I, dx + 0.5, dy + 0.5);
      const y = hero.hip + ((v - hero.hip - crouch) * span) / (span - crouch);
      if (y < hero.hip || y >= h) continue;
      const t = (y - hero.hip) / span, c = sample(u - (m.shift * (1 - t) + foot * t), y, want, smooth);
      if (c >>> 24) put(dx, dy, c);
    }
  };

  const far = (sx) => Math.max(0, hero.foot - sx) / hero.foot;
  layer(m.body, CAPE, (sx, sy) => [sx, sy + p.flap * far(sx) * 1.6 * Math.sin(p.phase + sx * 0.35)]);
  legs(LEG_B, p.back ?? 0);
  legs(LEG_F, p.front ?? 0);
  layer(m.body, BODY);
  layer(m.arm, ARM);
  if (p.smear > 0 && prev) smear(hero, h, m, maps(hero, h, { flap: 1, ...prev }), out);
  layer(m.weapon, WEAPON);
  if (draw > 0.05 && hero.bowTop) bowString(hero, m.weapon, draw, out);
  return out;
}

/** The pale crescent a weapon sweeps between the last frame and this one. */
function smear(hero, h, m, last, out) {
  const H = [hero.hand[0] + 0.5, hero.hand[1] + 0.5], tip = [hero.tip[0] + 0.5, hero.tip[1] + 0.5];
  const [hx, hy] = apply(m.weapon, ...H), [tx, ty] = apply(m.weapon, ...tip);
  const [lhx, lhy] = apply(last.weapon, ...H), [ltx, lty] = apply(last.weapon, ...tip);
  const norm = (a) => Math.atan2(Math.sin(a), Math.cos(a));
  const a1 = Math.atan2(ty - hy, tx - hx), a0 = Math.atan2(lty - lhy, ltx - lhx), sweep = norm(a1 - a0);
  const L = Math.hypot(tx - hx, ty - hy);
  if (Math.abs(sweep) < 0.35) return;
  for (let dy = 0; dy < FH; dy++) for (let dx = 0; dx < FW; dx++) {
    const rx = dx + 0.5 - hx, ry = dy + 0.5 - hy, d = Math.hypot(rx, ry);
    if (d < 0.3 * L || d > L + 1) continue;
    const u = norm(Math.atan2(ry, rx) - a0) / sweep;
    if (u < 0 || u > 1) continue;
    // a crescent: thin near the hilt, the whole sweep at the tip
    const reach = (d - 0.3 * L) / (0.7 * L), start = 0.7 * (1 - reach);
    if (u < start) continue;
    const k = (u - start) / (1 - start), b = bayer[(dy % 4) * 4 + (dx % 4)] / 15;
    if (k < 0.35 && b > k * 2.4) continue;
    const c = SMEAR[hero.job][k > 0.75 ? 2 : k > 0.35 ? 1 : 0], o = (dy * FW + dx) * 4;
    if (out[o + 3] && k <= 0.35) continue;
    out[o] = c[0]; out[o + 1] = c[1]; out[o + 2] = c[2]; out[o + 3] = 255;
  }
}

function bowString(hero, M, draw, out) {
  const H = [hero.hand[0] + 0.5, hero.hand[1] + 0.5];
  const t = apply(M, hero.bowTop[0] + 0.5, hero.bowTop[1] + 0.5), b = apply(M, hero.bowBottom[0] + 0.5, hero.bowBottom[1] + 0.5);
  const g = apply(M, ...H), back = apply(M, H[0] - 1, H[1]), ux = back[0] - g[0], uy = back[1] - g[1];
  const pull = [g[0] + ux * (3 + 13 * draw), g[1] + uy * (3 + 13 * draw) - 1];
  const line = (a, e, col) => {
    const n = Math.ceil(Math.hypot(e[0] - a[0], e[1] - a[1]));
    for (let k = 0; k <= n; k++) {
      const x = Math.floor(a[0] + ((e[0] - a[0]) * k) / n), y = Math.floor(a[1] + ((e[1] - a[1]) * k) / n);
      if (x < 0 || y < 0 || x >= FW || y >= FH) continue;
      const o = (y * FW + x) * 4;
      out[o] = col[0]; out[o + 1] = col[1]; out[o + 2] = col[2]; out[o + 3] = 255;
    }
  };
  line(t, pull, [232, 228, 242]); line(b, pull, [232, 228, 242]);
  const at = (k) => [g[0] - ux * k, g[1] - uy * k - 1];
  line(pull, at(7), [176, 128, 72]);
  line(at(7), at(10), [232, 232, 240]);
}

// ---- animations. Angles in degrees, clockwise on screen: arm + raises the weapon arm backwards and
// over the head, arm - lifts it forwards; wrist turns the weapon in the hand. front/back: where the
// feet step to (px); body: the torso leans forward (+) or back (-) round the hips; crouch: hips drop
// (px); lift: the whole hero rises; slide: the whole hero moves; flip: mirrored (a spin); draw: bow pull.
// hit: the frame the blow lands, or the frame a shot or spell leaves (its effect then flies on its own).
// The game starts the skill's effect so that the effect's own hit falls on this frame.
const REST = { flap: 1 };
const anims = {
  knight: {
    // over the shoulder, then a long diagonal cut with a step in
    attack: { hit: 7, keys: [[0, REST],
      [2, { back: -1, body: -3, arm: -100 }],
      [4, { back: -3, body: -8, crouch: 1, arm: -195, wrist: 30 }],
      [5, { back: -3, body: -10, crouch: 2, arm: -205, wrist: 40, flap: 1.2 }],
      [6, { front: 6, back: -2, body: 4, crouch: 1, arm: -120, wrist: 30, smear: 1, flap: 2 }],
      [7, { front: 8, back: -2, body: 12, crouch: 3, arm: -45, wrist: 30, smear: 1, flap: 3 }],
      [9, { front: 8, back: -2, body: 12, crouch: 3, arm: -45, wrist: 30, flap: 3 }],
      [11, { front: 7, back: -2, body: 10, crouch: 3, arm: -25, wrist: 40, flap: 2.5 }],
      [16, REST]] },
    // the defend action: blade held up across the body
    guard: { keys: [[0, REST],
      [2, { back: -3, body: -4, crouch: 2, arm: -70, wrist: -29 }],
      [8, { back: -3, body: -4, crouch: 2, arm: -70, wrist: -29 }],
      [12, REST]] },
    // 강타: up on the toes with the blade straight up, then a slam down to the ground
    'knight-1': { hit: 10, keys: [[0, REST],
      [3, { crouch: 1, body: -3, arm: -110, wrist: 10 }],
      [6, { crouch: -1, lift: 1, back: -2, front: 2, body: -10, arm: -170, wrist: 35, flap: 1.5 }],
      [8, { crouch: -1, lift: 1, back: -2, front: 2, body: -10, arm: -172, wrist: 35, flap: 1.5 }],
      [9, { front: 9, back: -3, crouch: 2, body: 8, arm: -90, wrist: 20, smear: 1, flap: 3 }],
      [10, { front: 11, back: -3, crouch: 6, body: 18, arm: -40, wrist: 10, smear: 1, flap: 4 }],
      [13, { front: 11, back: -3, crouch: 6, body: 18, arm: -40, wrist: 10, flap: 3 }],
      [15, { front: 10, back: -3, crouch: 5, body: 15, arm: -35, wrist: 10, flap: 2 }],
      [21, REST]] },
    // 방패 올리기: drops low and braces with the blade held level over the head
    'knight-2': { hit: 4, keys: [[0, REST],
      [3, { front: 3, back: -5, body: -4, crouch: 7, arm: -150, wrist: -59, flap: 1.5 }],
      [4, { front: 3, back: -5, body: -4, crouch: 6, arm: -150, wrist: -59, flap: 2 }],
      [12, { front: 3, back: -5, body: -3, crouch: 6, arm: -148, wrist: -60, flap: 1.2 }],
      [16, REST]] },
    // 회전 베기: winds the blade low behind, turns right round, and comes out of it blade level
    'knight-3': { hit: 7, keys: [[0, REST],
      [4, { back: -3, body: -8, crouch: 2, arm: 80, wrist: 80 }],
      [5, { flip: 1, lift: 1, crouch: 1, arm: -90, wrist: 60 }],
      [6, { flip: 1, lift: 2, arm: -100, wrist: 70, flap: 2 }],
      [7, { front: 6, back: -2, body: 8, crouch: 3, arm: -95, wrist: 65, flap: 3 }],
      [9, { front: 6, back: -2, body: 8, crouch: 3, arm: -95, wrist: 65, flap: 3 }],
      [11, { front: 5, back: -2, body: 6, crouch: 2, arm: -60, wrist: 40, flap: 2 }],
      [16, REST]] },
    // 출혈 베기: a quick cut down, then straight back up through the foe
    'knight-4': { hit: 6, keys: [[0, REST],
      [2, { back: -2, body: -6, arm: -160, wrist: 30 }],
      [3, { front: 5, body: 8, crouch: 2, arm: -60, wrist: 30, smear: 1, flap: 2 }],
      [5, { front: 5, body: 8, crouch: 3, arm: -40, wrist: 40, flap: 2 }],
      [6, { front: 8, back: -1, body: 2, crouch: 1, arm: -150, wrist: -10, smear: 1, flap: 3 }],
      [8, { front: 8, back: -1, body: 2, crouch: 1, arm: -150, wrist: -10, flap: 2.5 }],
      [10, { front: 7, back: -1, body: 2, crouch: 1, arm: -130, wrist: 0, flap: 2 }],
      [15, REST]] },
    // 대지 가르기: crouch, leap with the blade overhead, and drive it into the ground on landing
    'knight-5': { hit: 10, keys: [[0, REST],
      [3, { back: -2, body: 4, crouch: 4, arm: -60 }],
      [6, { front: 3, back: -3, body: -8, crouch: -2, lift: 10, arm: -175, wrist: 30, flap: 2 }],
      [8, { front: 3, back: -3, body: -10, crouch: -2, lift: 12, arm: -185, wrist: 40, flap: 2 }],
      [9, { front: 8, back: -3, body: 6, lift: 4, arm: -100, wrist: 25, smear: 1, flap: 3 }],
      [10, { front: 10, back: -4, body: 16, crouch: 7, arm: -45, wrist: 15, smear: 1, flap: 4 }],
      [14, { front: 10, back: -4, body: 16, crouch: 7, arm: -45, wrist: 15, flap: 3 }],
      [16, { front: 9, back: -4, body: 14, crouch: 6, arm: -40, wrist: 15, flap: 2 }],
      [22, REST]] },
    // 수호의 일격: draws the blade back to the hip, then a deep lunge straight through
    'knight-6': { hit: 7, keys: [[0, REST],
      [4, { back: -4, body: -8, crouch: 2, arm: 30, wrist: -59 }],
      [6, { back: -4, body: -10, crouch: 3, arm: 35, wrist: -62, flap: 1.2 }],
      [7, { front: 11, back: -3, body: 14, crouch: 3, arm: -75, wrist: 46, flap: 3 }],
      [10, { front: 11, back: -3, body: 14, crouch: 3, arm: -75, wrist: 46, flap: 2.5 }],
      [12, { front: 9, back: -3, body: 10, crouch: 2, arm: -60, wrist: 40, flap: 2 }],
      [18, REST]] },
  },
  mage: {
    // a short swing of the staff as the bolt leaves
    attack: { hit: 8, keys: [[0, REST],
      [5, { back: -1, body: -5, crouch: 1, arm: -20, wrist: -15 }],
      [7, { back: -1, body: -6, crouch: 1, arm: -22, wrist: -18 }],
      [8, { front: 3, body: 6, crouch: 1, arm: -10, wrist: 45, flap: 2 }],
      [10, { front: 3, body: 5, crouch: 1, arm: -10, wrist: 42, flap: 1.5 }],
      [15, REST]] },
    guard: { keys: [[0, REST],
      [2, { back: -2, body: -4, crouch: 2, arm: -35, wrist: -40 }],
      [8, { back: -2, body: -4, crouch: 2, arm: -35, wrist: -40 }],
      [12, REST]] },
    // 화염구: staff drawn back over the shoulder, then thrust at the foe as the fire leaves
    'mage-1': { hit: 8, keys: [[0, REST],
      [4, { back: -2, body: -8, crouch: 1, arm: -20, wrist: -15 }],
      [7, { back: -3, body: -10, crouch: 2, arm: -25, wrist: -20, flap: 1.2 }],
      [8, { front: 5, back: -2, body: 10, crouch: 1, arm: -15, wrist: 60, flap: 2.5 }],
      [10, { front: 5, back: -2, body: 9, crouch: 1, arm: -14, wrist: 58, flap: 2 }],
      [16, REST]] },
    // 마나 방벽: staff lifted high and planted upright
    'mage-2': { hit: 5, keys: [[0, REST],
      [3, { body: -3, crouch: -1, lift: 1, arm: -40, wrist: 40, flap: 1.5 }],
      [5, { body: -2, crouch: 2, arm: -45, wrist: 45, flap: 2 }],
      [12, { body: -2, crouch: 2, arm: -45, wrist: 45, flap: 1.2 }],
      [16, REST]] },
    // 번개: staff raised to the sky on tiptoe, then brought down at the foe as the bolt falls
    'mage-3': { hit: 11, keys: [[0, REST],
      [5, { back: -2, body: -8, crouch: -2, lift: 1, arm: -140, wrist: 140, flap: 1.5 }],
      [10, { back: -2, body: -10, crouch: -2, lift: 2, arm: -150, wrist: 150, flap: 2 }],
      [11, { front: 6, back: -2, body: 12, crouch: 4, arm: -20, wrist: 70, flap: 3 }],
      [14, { front: 6, back: -2, body: 12, crouch: 4, arm: -20, wrist: 70, flap: 2.5 }],
      [21, REST]] },
    // 화상: a wide sweep of the staff from behind; the ring of fire reaches the foe a beat later
    'mage-4': { hit: 12, keys: [[0, REST],
      [4, { back: -3, body: -8, crouch: 1, arm: -10, wrist: -70 }],
      [6, { back: -3, body: -10, crouch: 2, arm: -15, wrist: -80, flap: 1.2 }],
      [7, { front: 5, body: 6, crouch: 2, arm: -25, wrist: 40, smear: 1, flap: 2 }],
      [8, { front: 6, body: 10, crouch: 3, arm: -30, wrist: 95, smear: 1, flap: 3 }],
      [12, { front: 6, body: 10, crouch: 3, arm: -30, wrist: 95, flap: 2 }],
      [18, REST]] },
    // 치유의 빛: hugs the staff and kneels, then lifts it to the sky as the light falls on the foe
    'mage-5': { hit: 15, keys: [[0, REST],
      [5, { back: -2, body: -6, crouch: 4, arm: 20, wrist: -20 }],
      [9, { back: -2, body: -6, crouch: 4, arm: 20, wrist: -20 }],
      [11, { back: -2, body: -6, crouch: -1, lift: 1, arm: -70, wrist: 70, flap: 2 }],
      [15, { back: -2, body: -5, crouch: -1, lift: 1, arm: -70, wrist: 70, flap: 1.5 }],
      [22, REST]] },
    // 유성: a long two-handed call with the staff high, then it points down at the foe and the meteor falls
    'mage-6': { hit: 24, keys: [[0, REST],
      [5, { back: -3, body: -8, crouch: -1, lift: 1, arm: -140, wrist: 140, flap: 1.5 }],
      [8, { back: -3, body: -8, crouch: 0, lift: 1, arm: -145, wrist: 145, flap: 2 }],
      [10, { back: -3, body: -9, crouch: -1, lift: 2, arm: -145, wrist: 145, flap: 2.5 }],
      [12, { front: 6, back: -2, body: 12, crouch: 4, arm: -30, wrist: 80, flap: 3 }],
      [24, { front: 6, back: -2, body: 11, crouch: 4, arm: -30, wrist: 80, flap: 1.5 }],
      [30, REST]] },
  },
  archer: {
    // a quick standing shot
    attack: { hit: 8, keys: [[0, REST],
      [4, { arm: -25, wrist: 25, draw: 0.3 }],
      [7, { arm: -35, wrist: 35, draw: 1, body: -3, crouch: 1 }],
      [8, { arm: -37, wrist: 30, draw: 0, body: 1, crouch: 1, flap: 1.5 }],
      [10, { arm: -33, wrist: 33, crouch: 1 }],
      [14, REST]] },
    guard: { keys: [[0, REST],
      [2, { back: -2, body: -5, crouch: 2, arm: -30, wrist: 30 }],
      [8, { back: -2, body: -5, crouch: 2, arm: -30, wrist: 30 }],
      [12, REST]] },
    // 조준 사격: bow up early, full draw, a steady hold, release with a kick back
    'archer-1': { hit: 8, keys: [[0, REST],
      [3, { arm: -25, wrist: 25, draw: 0.2, body: -2 }],
      [6, { arm: -40, wrist: 40, draw: 1, body: -5, back: -2, crouch: 1 }],
      [7, { arm: -40, wrist: 40, draw: 1, body: -5, back: -2, crouch: 1 }],
      [8, { arm: -42, wrist: 34, draw: 0, body: 2, back: -2, crouch: 1, flap: 2 }],
      [10, { arm: -38, wrist: 38, body: 0, crouch: 1 }],
      [15, REST]] },
    // 회피 자세: a hop back and a low landing, bow kept ready
    'archer-2': { hit: 7, keys: [[0, REST],
      [2, { body: 4, crouch: 3 }],
      [4, { slide: -6, lift: 6, crouch: -1, body: -8, front: -2, back: -4, arm: 15, wrist: -10, flap: 2 }],
      [6, { slide: -10, lift: 2, body: -6, front: -1, back: -5, arm: 10, flap: 2.5 }],
      [7, { slide: -10, crouch: 5, body: 6, front: 2, back: -5, arm: -10, wrist: 10, flap: 3 }],
      [10, { slide: -10, crouch: 4, body: 4, back: -5, arm: -20, wrist: 20, flap: 2 }],
      [16, REST]] },
    // 관통 화살: a deep crouch and a long draw while the light gathers, then a hard shot that pushes back
    'archer-3': { hit: 16, keys: [[0, REST],
      [3, { arm: -25, wrist: 25, crouch: 2, body: -2, draw: 0.1 }],
      [8, { arm: -40, wrist: 40, crouch: 4, body: -6, back: -3, draw: 0.8 }],
      [15, { arm: -42, wrist: 42, crouch: 5, body: -8, back: -3, draw: 1 }],
      [16, { arm: -44, wrist: 30, crouch: 3, body: 4, back: -3, slide: -3, draw: 0, flap: 3 }],
      [19, { arm: -40, wrist: 38, crouch: 3, body: 0, slide: -3, flap: 2 }],
      [26, REST]] },
    // 독화살: leans in and aims low, a fast draw and shot
    'archer-4': { hit: 5, keys: [[0, REST],
      [2, { arm: -15, wrist: 30, body: 5, crouch: 2, draw: 0.4 }],
      [4, { arm: -20, wrist: 35, body: 7, crouch: 3, front: 2, draw: 1 }],
      [5, { arm: -22, wrist: 28, body: 9, crouch: 3, front: 2, draw: 0, flap: 2 }],
      [8, { arm: -20, wrist: 32, body: 6, crouch: 2 }],
      [13, REST]] },
    // 연사: three quick draws and releases
    'archer-5': { hit: 11, keys: [[0, REST],
      [3, { arm: -40, wrist: 40, draw: 0.9, body: -3, crouch: 2 }],
      [5, { arm: -42, wrist: 36, draw: 0, body: 1, crouch: 2 }],
      [7, { arm: -40, wrist: 40, draw: 1, body: -3, crouch: 2 }],
      [8, { arm: -44, wrist: 36, draw: 0, body: 1, crouch: 2 }],
      [10, { arm: -42, wrist: 42, draw: 1, body: -3, crouch: 2 }],
      [11, { arm: -46, wrist: 38, draw: 0, body: 2, crouch: 2, slide: -2, flap: 2 }],
      [14, { arm: -40, wrist: 40, body: 0, crouch: 1, slide: -2 }],
      [19, REST]] },
    // 바람의 화살: draws while the wind gathers, leaps, and looses from the top of the jump
    'archer-6': { hit: 16, keys: [[0, REST],
      [4, { arm: -30, wrist: 30, crouch: 3, body: -2, draw: 0.3 }],
      [10, { arm: -40, wrist: 40, crouch: 4, body: -4, draw: 0.9 }],
      [13, { arm: -40, wrist: 40, crouch: 5, body: -5, draw: 1 }],
      [15, { arm: -50, wrist: 45, crouch: -2, lift: 10, body: -6, front: 1, back: -3, draw: 1, flap: 2 }],
      [16, { arm: -52, wrist: 40, crouch: -2, lift: 12, body: 2, back: -3, draw: 0, flap: 3 }],
      [18, { arm: -45, wrist: 40, lift: 8, body: 0, back: -2, flap: 2.5 }],
      [20, { arm: -30, wrist: 30, crouch: 4, body: 2, flap: 2 }],
      [26, REST]] },
  },
};

// every job: breathing, being hit, drinking or receiving a heal, falling
const shared = {
  idle: { loop: true, fps: 8, frames: Array.from({ length: 8 }, (_, f) => {
    const a = (f / 8) * Math.PI * 2;
    return { crouch: Math.sin(a) > 0.3 ? 1 : 0, arm: 1.5 * Math.sin(a + 0.6), wrist: 1.5 * Math.sin(a), flap: 1, phase: a };
  }) },
  hurt: { keys: [[0, { back: -2, body: -10, crouch: 1, slide: -3, arm: 12, wrist: -6, flash: 1, flap: 3 }],
    [1, { back: -2, body: -10, crouch: 1, slide: -3, arm: 12, wrist: -6, flash: 1, flap: 3 }],
    [3, { back: -1, body: -7, crouch: 1, slide: -2, arm: 8, wrist: -4, flap: 2 }],
    [8, REST]] },
  heal: { keys: [[0, REST], [5, { body: -4, crouch: -1, arm: -15, flap: 1.5 }], [14, { body: -4, crouch: -1, arm: -15, flap: 1.5 }], [20, REST]] },
  death: { keys: [[0, { body: -10, crouch: 1, arm: 10, flash: 1, flap: 3 }],
    [3, { body: -12, crouch: 3, tilt: -12, arm: 25, wrist: 20, flap: 3 }],
    [9, { body: -8, crouch: 3, tilt: -84, arm: 60, wrist: 30, flap: 1 }],
    [11, { body: -8, crouch: 3, tilt: -90, arm: 65, wrist: 30, flap: 0 }],
    [20, { body: -8, crouch: 3, tilt: -90, arm: 65, wrist: 30, flap: 0, fade: 1 }]] },
};
for (const job of Object.values(anims)) Object.assign(job, shared);

function sheet(name, a, hero, r) {
  const frames = a.frames ?? track(a.keys), fps = a.fps ?? FPS;
  const cols = Math.min(8, frames.length), rows = Math.ceil(frames.length / cols);
  const W = cols * FW, buf = Buffer.alloc(W * rows * FH * 4);
  frames.forEach((pose, i) => {
    const f = render(hero, r, pose, frames[i - 1]), ox = (i % cols) * FW, oy = Math.floor(i / cols) * FH;
    for (let y = 0; y < FH; y++) f.copy(buf, ((oy + y) * W + ox) * 4, y * FW * 4, (y + 1) * FW * 4);
  });
  const meta = { frames: frames.length, columns: cols, frameSize: [FW, FH], pivot: [PX, PY], fps, loop: !!a.loop };
  // the freeze is drawn into the frames, so the game holds nothing for it
  if (a.hit != null) meta.act = { hits: [{ t: a.hit / fps, freeze: 0, shake: 0, amp: 0 }] };
  writePng(`assets/fx/${name}.png`, buf, W, rows * FH);
  fs.writeFileSync(`assets/fx/${name}.json`, JSON.stringify({ meta: { pixelfx: meta } }));
}

module.exports = { heroes, anims, track, render, rig, readPng, FW, FH, PX, PY, FPS, NONE, BODY, CAPE, LEG_B, LEG_F, ARM, WEAPON };

if (require.main === module) {
  for (const [name, hero] of Object.entries(heroes)) {
    const r = rig(hero, readPng(`assets/heroes/${name}.png`));
    for (const [anim, a] of Object.entries(anims[hero.job])) sheet(`hero_${name}_${anim}`, a, hero, r);
  }
}
