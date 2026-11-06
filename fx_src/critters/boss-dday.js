import { fit, cycle, lerp, hex, TAU } from "../../core/index.js";
import { Grid, shift, shadow } from "./_lib.js";

export const meta = {
  name: "Exam tome",
  desc: "A towering spellbook in crimson leather and gold: a slit-pupilled eye glares from its cover ring, its page edge bares teeth, answer sheets whirl round it.",
  tags: ["critter", "boss", "book", "tome", "mimic", "monster", "float", "loop"],
  size: [136, 136],
  origin: [68, 124],
  duration: 3,
  loop: true,
  fps: 30,
  bg: "ground",
  options: { palette: ["#1a060e", "#3a0d1c", "#621428", "#8e1e34", "#ba3044", "#e05a58", "#ffa58a"], gold: ["#5a3210", "#a8641a", "#e8a82e", "#ffd25a", "#fff3b0"], seed: 1 },
};

const D = meta.duration, GRID = new Grid(-50, -112, 100, 116), W = 32, TOP = -96, BOT = -14;
const PAGE = ["#8a7f6c", "#c8bda6", "#f2ead8", "#ffffff"].map(hex), INK = hex("#2a2436");

export function draw(p, time, o) {
  const t = shift(time, D, o.seed), C = fit(o.palette, 7), G = fit(o.gold, 5).map((c) => (typeof c === "number" ? c : hex(c))), g = GRID, a = (t / D) * TAU;
  const bob = Math.round(3 * Math.sin(a)), lean = (y) => Math.round((y + 55) * 0.05 * Math.sin(a + 0.8));
  const left = (y) => -W + lean(y), right = (y) => W + lean(y);
  g.clear();
  // the page block, showing past the cover on the right and below
  g.shade(-44, TOP + bob - 2, 44, BOT + 12 + bob, (x, y) => {
    const Y = y - bob, l = left(Y) + 3, r = right(Y) + 5;
    if (Y < TOP + 4 || Y > BOT + 6 || x < l || x > r) return 0;
    return PAGE[Math.floor(Y * 1.0) % 3 === 0 ? 0 : Math.floor(Y) % 3 === 1 ? 1 : 2];
  });
  // the cover: leather lit from the upper left, a thick spine, a stitched inner border
  g.shade(-44, TOP + bob - 2, 44, BOT + bob + 2, (x, y) => {
    const Y = y - bob, l = left(Y), r = right(Y);
    if (Y < TOP || Y > BOT || x < l || x > r) return 0;
    const dl = x - l, dr = r - x, dt = Y - TOP, db = BOT - Y;
    if (dl < 8) return C[dl < 2 ? 5 : dl < 5 ? 4 : dl < 7 ? 3 : 1];
    if (Math.min(dt, db, dr) < 1.5) return C[dt < 1.5 ? 5 : 2];
    const inner = Math.min(dl - 8, dr, dt, db);
    if (inner > 3 && inner < 4.1) return (Math.floor(x + Y) % 4 < 2) ? G[1] : C[2];
    const grain = Math.sin(x * 0.7 + Y * 0.3) + Math.sin(Y * 0.9 - x * 0.2);
    return C[(dl + dt < 34 ? 4 : dr + db < 30 ? 2 : 3) - (grain > 1.5 ? 1 : 0)];
  });
  // gold corners and spine bands
  for (const sy of [TOP, BOT - 9])
    for (let k = 0; k < 10; k++)
      for (let j = 0; j < 10 - k; j++) {
        const yy = sy === TOP ? TOP + j : BOT - j, xr = right(yy) - k;
        g.set(xr, yy + bob, G[j + k < 3 ? 4 : k < 2 ? 3 : 2]);
      }
  for (const sy of [TOP + 14, TOP + 28, BOT - 28, BOT - 14])
    for (let x = 0; x < 8; x++) {
      const l = left(sy) + x;
      g.set(l, sy + bob, G[x < 3 ? 4 : 3]); g.set(l, sy + 1 + bob, G[x < 3 ? 3 : 2]); g.set(l, sy + 2 + bob, G[1]);
    }
  // the ring and the eye
  const cx = 4 + lean(-55), cy = -58 + bob, R = 19, blink = t > 2.3 && t < 2.42;
  const lookX = Math.round(3 * Math.sin(a * 2 + 1)) - 2, lookY = Math.round(1.5 * Math.sin(a * 3));
  for (let y = -R - 2; y <= R + 2; y++)
    for (let x = -R - 2; x <= R + 2; x++) {
      const d = Math.hypot(x, y), ang = Math.atan2(y, x);
      if (d > R + 2) continue;
      if (d > R - 2) {
        const tick = Math.floor((ang / TAU + 0.5) * 12) % 2 === 0;
        g.set(cx + x, cy + y, G[x + y < -6 ? 4 : tick ? 3 : 2]);
      } else g.set(cx + x, cy + y, C[0]);
    }
  const open = blink ? 0.08 : 0.72 + 0.1 * Math.sin(a * 2);
  for (let y = -R; y <= R; y++)
    for (let x = -R; x <= R; x++) {
      const hw = 15, u = x / hw, lid = (1 - u * u) * 15 * open;
      if (Math.abs(u) >= 1 || Math.abs(y) > lid) continue;
      const dx = x - lookX, dy = y - lookY, iris = Math.hypot(dx, dy);
      let c = PAGE[y > lid * 0.4 ? 1 : 2];
      if (iris < 8) c = iris > 6.8 ? C[1] : dy < -2 ? hex("#ffd25a") : hex("#ff7a3a");
      if (iris < 8 && Math.abs(dx) < 1.6 - Math.abs(dy) * 0.12) c = C[0];
      if (Math.abs(y) > lid - 1) c = C[1];
      g.set(cx + x, cy + y, c);
    }
  // the page edge opens into a jagged maw
  const gape = 3 + Math.round(1.5 * (1 + Math.sin(a * 2)));
  for (let x = -W + 10; x <= W + 3; x++) {
    const X = x + lean(BOT), tooth = Math.abs(((x + 60) % 8) - 4);
    for (let k = 0; k <= gape; k++) g.set(X, BOT + 1 + k + bob, C[0]);
    for (let k = 0; k < 4 - tooth * 0.9; k++) g.set(X, BOT + 1 + k + bob, PAGE[3 - Math.min(k, 2)]);
    for (let k = 0; k < tooth * 0.9; k++) g.set(X, BOT + gape + 1 - k + bob, PAGE[2 - Math.min(k, 1)]);
    g.set(X, BOT + gape + 2 + bob, PAGE[0]);
  }
  g.outline((x, y, nx, ny) => (ny > 0 ? C[0] : C[1]), 1);
  g.draw(p, 1);
  // answer sheets whirling round it: behind on the far side, shrinking there
  for (let i = 0; i < 6; i++) {
    const u = i / 6, ang = a + u * TAU, fx = Math.cos(ang), near = Math.sin(ang);
    if (Math.abs(fx) < 0.8) continue;
    const x = 46 * fx, y = -58 + bob + 15 * Math.sin(ang * 2 + i);
    sheet(p, x, y, ang * 2 + i, near);
  }
  // sparks shed from the ring
  cycle(t, D, 12, 5, (r) => r.range(0.8, 1.5), (age, L, r) => {
    const k = age / L, ang = r.range(0, TAU), x = cx + Math.cos(ang) * (R + 2 + 14 * k), y = cy + Math.sin(ang) * (R + 2 + 14 * k);
    p.dot(x, y, k < 0.5 ? G[4] : G[2], 1 - k);
  });
  p.glow(cx, cy, 34, C[5], 0.3);
  p.glow(cx + lookX, cy + lookY, 12, G[3], 0.32);
}

function sheet(p, x, y, spin, near) {
  const w = lerp(2.5, 6, Math.abs(Math.cos(spin))), h = 8;
  for (let yy = -h; yy <= h; yy++)
    for (let xx = -w; xx <= w; xx++) {
      const skew = yy * 0.25 * Math.sin(spin);
      const line = yy % 3 === 0 && Math.abs(xx) < w - 1 && Math.abs(yy) < h - 1;
      p.dot(x + xx + skew, y + yy, line ? INK : PAGE[xx < 0 ? 2 : 1], near < 0.1 ? 0.7 : 1);
    }
}

export function drawBack(p, time, o) {
  const t = shift(time, D, o.seed), C = fit(o.palette, 7), a = (t / D) * TAU, bob = Math.round(3 * Math.sin(a));
  shadow(p, 0, 1, 36, 3.5, C[0], 0.6);
  p.glow(0, -2, 44, C[4], 0.16);
  for (let i = 0; i < 6; i++) {
    const u = i / 6, ang = a + u * TAU, near = Math.sin(ang);
    if (Math.abs(Math.cos(ang)) >= 0.8) continue;
    sheet(p, 46 * Math.cos(ang), -58 + bob + 15 * Math.sin(ang * 2 + i), ang * 2 + i, near);
  }
}
