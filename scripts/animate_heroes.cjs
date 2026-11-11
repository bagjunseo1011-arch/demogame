// Draws every hero animation frame by frame from the sprites in assets/heroes.
// Each sprite is split into a body, a weapon and what trails behind (cape, hair); a pose moves those
// parts on the pixel grid, and the frames go to assets/fx/hero_<sprite>_<anim>.{png,json}.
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

// foot: where the feet stand; hand: the weapon's pivot; waist: above it the torso leans.
const heroes = {
  knight_m: { job: 'knight', foot: 34, hand: [46, 36], waist: 30,
    weapon: (x, y) => x >= 45 && y >= 31,
    trail: (x, y) => x < 21 && y >= 20 },
  knight_f: { job: 'knight', foot: 28, hand: [38, 35], waist: 28,
    weapon: (x, y) => x >= 37 && y >= 31,
    trail: (x, y) => (x < 19 && y >= 24) || (x < 19 && y < 20) },
  mage_m: { job: 'mage', foot: 22, hand: [41, 34], waist: 32,
    weapon: (x, y) => nearLine(x, y, 45, 17, 35, 53, 2.2) || Math.hypot(x - 46, y - 14) < 8 || (x > 44 && y < 24),
    trail: (x, y) => x < 14 && y >= 24 },
  mage_f: { job: 'mage', foot: 24, hand: [37, 30], waist: 30,
    weapon: (x, y) => nearLine(x, y, 42, 15, 33, 40, 2.2) || Math.hypot(x - 43, y - 10) < 8 || (x > 42 && y < 26),
    trail: (x, y) => x < 11 && y >= 26 },
  archer_m: { job: 'archer', foot: 25, hand: [43, 33], waist: 30,
    weapon: (x, y) => x > 43 - (y - 12) * 0.22 && !(y >= 29 && y <= 36 && x <= 45),
    trail: (x, y) => x < 20 && y >= 24,
    bowTop: [45, 13], bowBottom: [36, 46] },
  archer_f: { job: 'archer', foot: 24, hand: [40, 32], waist: 30,
    weapon: (x, y) => x > 41 - (y - 10) * 0.22 && !(y >= 28 && y <= 35 && x <= 43),
    trail: (x, y) => x < 18 && y >= 28,
    bowTop: [42, 11], bowBottom: [34, 44] },
};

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
    pose.phase = f * phaseStep;
    out.push(pose);
  }
  return out;
}

const REST = { lean: 0, crouch: 0, angle: 0, flap: 1 };
const anims = {
  knight: {
    attack: track([[0, REST], [4, { lean: -3, crouch: 1, angle: -98, flap: 1 }], [5, { lean: -3, crouch: 1, angle: -104, flap: 1 }], [7, { lean: 4, crouch: 2, angle: 10, flap: 3 }], [9, { lean: 4, crouch: 2, angle: 18, flap: 3 }], [13, REST]]),
    heavy: track([[0, REST], [6, { lean: -5, crouch: 2, angle: -112, lift: 4, flap: 1 }], [7, { lean: -5, crouch: 2, angle: -118, lift: 4, flap: 1 }], [9, { lean: 6, crouch: 4, angle: 28, flap: 4 }], [13, { lean: 6, crouch: 4, angle: 30, flap: 3 }], [18, REST]]),
    guard: track([[0, REST], [2, { lean: -3, crouch: 2, angle: -75, flap: 1 }], [8, { lean: -3, crouch: 2, angle: -80, flap: 1 }], [12, REST]]),
  },
  mage: {
    attack: track([[0, REST], [7, { lean: -2, crouch: 1, angle: -18, lift: 2, flap: 1 }], [9, { lean: 4, crouch: 1, angle: 38, flap: 2.5 }], [12, { lean: 3, crouch: 1, angle: 34, flap: 2 }], [16, REST]]),
    heavy: track([[0, REST], [10, { lean: -3, crouch: 0, angle: -14, lift: 7, flap: 1.5 }], [11, { lean: -3, crouch: 0, angle: -14, lift: 7, flap: 1.5 }], [13, { lean: 5, crouch: 3, angle: 34, flap: 3 }], [18, { lean: 4, crouch: 2, angle: 30, flap: 2 }], [23, REST]]),
    guard: track([[0, REST], [2, { lean: -3, crouch: 2, angle: 12, flap: 1 }], [8, { lean: -3, crouch: 2, angle: 14, flap: 1 }], [12, REST]]),
  },
  archer: {
    attack: track([[0, REST], [4, { lean: 1, crouch: 1, angle: 6, draw: 0.4 }], [7, { lean: -1, crouch: 1, angle: 8, draw: 1 }], [8, { lean: -1, crouch: 1, angle: 8, draw: 1 }], [9, { lean: 2, crouch: 1, angle: 4, flap: 2 }], [12, { lean: 1, crouch: 0, angle: 2 }], [15, REST]]),
    heavy: track([[0, REST], [6, { lean: -1, crouch: 2, angle: 8, draw: 0.7 }], [15, { lean: -3, crouch: 3, angle: 10, draw: 1 }], [16, { lean: -3, crouch: 3, angle: 10, draw: 1 }], [17, { lean: 4, crouch: 2, angle: 2, flap: 3 }], [21, { lean: 2, crouch: 1, angle: 0, flap: 2 }], [25, REST]]),
    guard: track([[0, REST], [2, { lean: -3, crouch: 2, angle: -8, flap: 1 }], [8, { lean: -3, crouch: 2, angle: -10, flap: 1 }], [12, REST]]),
  },
};

const shared = {
  idle: { loop: true, fps: 8, frames: Array.from({ length: 8 }, (_, f) => {
    const a = (f / 8) * Math.PI * 2;
    return { lean: 0, crouch: Math.sin(a) > 0.3 ? 1 : 0, angle: 1.5 * Math.sin(a), flap: 1, phase: a };
  }) },
  hurt: { frames: track([[0, { lean: -5, crouch: 1, flash: 1, slide: -3, angle: -6, flap: 3 }], [1, { lean: -5, crouch: 1, flash: 1, slide: -3, angle: -6, flap: 3 }], [3, { lean: -4, crouch: 1, slide: -2, angle: -4, flap: 2 }], [8, REST]]) },
  heal: { frames: track([[0, REST], [5, { lean: -1, crouch: -1, flap: 1.5 }], [14, { lean: -1, crouch: -1, flap: 1.5 }], [20, REST]]) },
  death: { frames: track([[0, { lean: -5, crouch: 1, flash: 1, flap: 3 }], [3, { lean: -6, crouch: 3, tilt: -12, angle: 20, flap: 3 }], [9, { lean: -4, crouch: 3, tilt: -84, angle: 85, flap: 1 }], [11, { lean: -4, crouch: 3, tilt: -90, angle: 95, flap: 0 }], [20, { lean: -4, crouch: 3, tilt: -90, angle: 95, flap: 0, fade: 1 }]]) },
};

const bayer = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5];

function render(hero, sprite, pose) {
  const { w, h, rgba } = sprite, out = Buffer.alloc(FW * FH * 4);
  const left = PX - hero.foot, top = PY - h + 1, feet = h - 1, H = hero.hand;
  const { lean = 0, crouch = 0, angle = 0, lift = 0, flap = 0, phase = 0, flash = 0, slide = 0, tilt = 0, fade = 0, draw = 0 } = pose;
  const part = (x, y) => (hero.weapon(x, y) ? 1 : hero.trail(x, y) ? 2 : 0);
  const at = (x, y) => (x < 0 || y < 0 || x >= w || y >= h ? -1 : (y * w + x) * 4);

  // the body's sprite-space position for a point at sprite row y
  const bendX = (y) => (lean * Math.max(0, hero.waist + 4 - y)) / (hero.waist + 4);
  const bendY = (y) => crouch * Math.min(1, Math.max(0, (feet - y) / 12));
  const put = (dx, dy, i) => {
    if (fade > 0 && bayer[(dy % 4) * 4 + (dx % 4)] / 15 < fade) return;
    if (dx < 0 || dy < 0 || dx >= FW || dy >= FH) return;
    const o = (dy * FW + dx) * 4;
    for (let c = 0; c < 3; c++) out[o + c] = Math.round(rgba[i + c] + (255 - rgba[i + c]) * flash * 0.75);
    out[o + 3] = 255;
  };
  // tilting (the fall) is a last rotation round the feet
  const tc = Math.cos((tilt * Math.PI) / 180), ts = Math.sin((tilt * Math.PI) / 180);
  const toSprite = (dx, dy) => {
    const rx = dx - PX, ry = dy - PY;
    return [PX + tc * rx + ts * ry - left - slide, PY - ts * rx + tc * ry - top];
  };

  for (let dy = 0; dy < FH; dy++) for (let dx = 0; dx < FW; dx++) {
    const [sx, sy] = toSprite(dx, dy);
    // what trails behind, waving more the farther it hangs from the body
    const far = Math.max(0, hero.foot - sx) / hero.foot;
    const tx = Math.round(sx - bendX(sy) * 0.6), ty = Math.round(sy - bendY(sy) + flap * far * 1.6 * Math.sin(phase + sx * 0.35));
    const ti = at(tx, ty);
    if (ti >= 0 && rgba[ti + 3] && part(tx, ty) === 2) put(dx, dy, ti);
  }
  for (let dy = 0; dy < FH; dy++) for (let dx = 0; dx < FW; dx++) {
    const [sx, sy] = toSprite(dx, dy);
    const y = Math.round(sy - bendY(sy)), x = Math.round(sx - bendX(y));
    const i = at(x, y);
    if (i >= 0 && rgba[i + 3] && part(x, y) === 0) put(dx, dy, i);
  }
  const hx = H[0] + bendX(H[1]), hy = H[1] + bendY(H[1]) - lift;
  const rad = (angle * Math.PI) / 180, c = Math.cos(rad), s = Math.sin(rad);
  for (let dy = 0; dy < FH; dy++) for (let dx = 0; dx < FW; dx++) {
    const [sx, sy] = toSprite(dx, dy);
    const ox = sx - hx, oy = sy - hy, x = Math.round(H[0] + c * ox + s * oy), y = Math.round(H[1] - s * ox + c * oy);
    const i = at(x, y);
    if (i < 0 || !rgba[i + 3] || part(x, y) !== 1) continue;
    // a drawn bow loses its resting string; the pulled one goes in below
    if (draw > 0.05 && Math.min(rgba[i], rgba[i + 1], rgba[i + 2]) > 150) continue;
    put(dx, dy, i);
  }
  if (draw > 0.05 && hero.bowTop) {
    const toFrame = ([x, y]) => {
      const ox = x - H[0], oy = y - H[1];
      return [left + hx + c * ox - s * oy + slide, top + hy + s * ox + c * oy];
    };
    const t = toFrame(hero.bowTop), b = toFrame(hero.bowBottom), g = toFrame(H);
    const pull = [g[0] - 3 - 13 * draw, g[1] - 1];
    const line = (a, e, col) => {
      const n = Math.ceil(Math.hypot(e[0] - a[0], e[1] - a[1]));
      for (let k = 0; k <= n; k++) {
        const x = Math.round(a[0] + ((e[0] - a[0]) * k) / n), y = Math.round(a[1] + ((e[1] - a[1]) * k) / n), o = (y * FW + x) * 4;
        out[o] = col[0]; out[o + 1] = col[1]; out[o + 2] = col[2]; out[o + 3] = 255;
      }
    };
    line(t, pull, [232, 228, 242]); line(b, pull, [232, 228, 242]);
    line(pull, [g[0] + 7, g[1] - 1], [176, 128, 72]);
    line([g[0] + 7, g[1] - 1], [g[0] + 10, g[1] - 1], [232, 232, 240]);
  }
  return out;
}

function sheet(name, frames, fps, loop, hero, sprite) {
  const cols = Math.min(8, frames.length), rows = Math.ceil(frames.length / cols);
  const W = cols * FW, buf = Buffer.alloc(W * rows * FH * 4);
  frames.forEach((pose, i) => {
    const f = render(hero, sprite, pose), ox = (i % cols) * FW, oy = Math.floor(i / cols) * FH;
    for (let y = 0; y < FH; y++) f.copy(buf, ((oy + y) * W + ox) * 4, y * FW * 4, (y + 1) * FW * 4);
  });
  writePng(`assets/fx/${name}.png`, buf, W, rows * FH);
  fs.writeFileSync(`assets/fx/${name}.json`, JSON.stringify({ meta: { pixelfx: { frames: frames.length, columns: cols, frameSize: [FW, FH], pivot: [PX, PY], fps, loop } } }));
}

for (const [name, hero] of Object.entries(heroes)) {
  const sprite = readPng(`assets/heroes/${name}.png`);
  for (const [anim, frames] of Object.entries(anims[hero.job])) sheet(`hero_${name}_${anim}`, frames, FPS, false, hero, sprite);
  for (const [anim, a] of Object.entries(shared)) sheet(`hero_${name}_${anim}`, a.frames, a.fps ?? FPS, !!a.loop, hero, sprite);
}
