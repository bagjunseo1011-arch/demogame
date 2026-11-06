import { fit, cycle, fract, TAU } from "../../core/index.js";

export const meta = {
  name: "Dusk meadow",
  desc: "A dark battle backdrop: a dusky sky over rolling hills, stars pricking through, a meadow floor with grass tufts swaying and fireflies drifting.",
  tags: ["scene", "background", "meadow", "grass", "dusk", "loop"],
  size: [180, 150],
  origin: [0, 0],
  duration: 4,
  loop: true,
  fps: 12,
  bg: "ground",
  options: { palette: ["#0e1022", "#141a30", "#1b2740", "#20383f", "#27503f", "#357043", "#569a4f", "#a8d96a"], seed: 1 },
};

const FLOOR = 124, D = meta.duration;
const hash = (x, y) => fract(Math.sin(x * 127.1 + y * 311.7) * 43758.5453);

export function draw(p, t, o) {
  const C = fit(o.palette, 8), ph = (t / D) * TAU;
  const hill = (x, base, amp, k, off) => base + amp * Math.sin(x * k + off) + amp * 0.45 * Math.sin(x * k * 2.3 + off * 2);
  p.shade(0, 0, 180, 150, (x, y) => {
    if (y >= FLOOR) {
      const row = y - FLOOR, n = hash(Math.floor(x / 3), Math.floor(y / 2));
      const band = row < 1 ? 5 : row < 9 ? 4 : row < 18 ? 3 : 2;
      return C[n > 0.93 ? Math.min(band + 1, 6) : n < 0.08 ? band - 1 : band];
    }
    if (y > hill(x, 112, 4, 0.031, 1)) return C[3];
    if (y > hill(x, 98, 7, 0.022, 3.1)) return C[2];
    const band = y + 5 * hash(Math.floor(x / 5), 3) > 62 ? 1 : 0;
    return C[(Math.floor(x) + Math.floor(y)) % 2 === 0 && y + 6 > 58 && y < 66 ? 1 : band];
  });
  // lone trees on the far ridge
  for (const [x, r] of [[26, 9], [38, 6], [150, 11], [136, 6]]) {
    const y = hill(x, 98, 7, 0.022, 3.1);
    p.rect(x - 1, y - r, 2, r + 2, C[1]);
    p.ellipse(x, y - r - 3, r, r * 0.8, C[1]);
    p.ellipse(x - r * 0.3, y - r - 4, r * 0.55, r * 0.45, C[3]);
  }
  // stars
  for (let i = 0; i < 26; i++) {
    const x = hash(i, 1) * 180, y = hash(i, 2) * 70, tw = 0.5 + 0.5 * Math.sin(ph * (1 + (i % 3)) + i);
    p.dot(x, y, tw > 0.6 ? C[7] : C[3]);
  }
  // grass tufts on the floor line, swaying in a slow breeze
  for (let i = 0; i < 40; i++) {
    const x = Math.floor(hash(i, 5) * 180), y = FLOOR + 1 + Math.floor(hash(i, 6) * 18), h = 2 + Math.floor(hash(i, 7) * 4);
    const lean = Math.round(1.1 * Math.sin(ph + x * 0.06));
    for (let k = 0; k < h; k++) p.dot(x + Math.round((lean * k) / h), y - k, C[k === h - 1 ? 6 : 5]);
    p.dot(x + 2, y, C[5]);
    p.dot(x + 2 + (lean > 0 ? 1 : 0), y - 1, C[5]);
  }
  // fireflies wandering in loops
  for (let i = 0; i < 7; i++) {
    const a = ph + i * 2.4, x = hash(i, 8) * 170 + 5 + 7 * Math.cos(a), y = 70 + hash(i, 9) * 45 + 4 * Math.sin(a * 2);
    const on = 0.5 + 0.5 * Math.sin(ph * 2 + i * 1.7);
    if (on < 0.2) continue;
    p.dot(x, y, C[7], on);
    p.glow(x, y, 6, C[7], 0.3 * on);
  }
}
