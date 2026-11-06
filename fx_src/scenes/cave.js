import { fit, fract, TAU } from "../../core/index.js";

export const meta = {
  name: "Crystal cave",
  desc: "A dark battle backdrop: a cavern with hanging stalactites, rock pillars receding into the dark, teal crystal clusters pulsing softly and water dripping.",
  tags: ["scene", "background", "cave", "crystal", "dark", "loop"],
  size: [180, 150],
  origin: [0, 0],
  duration: 4,
  loop: true,
  fps: 12,
  bg: "ground",
  options: { palette: ["#0a0a14", "#12121f", "#1b1b2c", "#29283c", "#3c3a50", "#57536a"], crystal: ["#0d3a4a", "#1f7a8a", "#4fd0d8", "#c8fff4"], seed: 1 },
};

const FLOOR = 124, D = meta.duration;
const hash = (x, y) => fract(Math.sin(x * 127.1 + y * 311.7) * 43758.5453);

export function draw(p, t, o) {
  const C = fit(o.palette, 6), K = fit(o.crystal, 4), ph = (t / D) * TAU;
  const ceil = (x) => 14 + 8 * Math.sin(x * 0.05 + 1) + 5 * Math.sin(x * 0.13);
  const spike = (x, spots, base) => {
    let d = base;
    for (const [cx, w, l] of spots) d = Math.max(d, base + l * (1 - Math.abs(x - cx) / w));
    return d;
  };
  const far = [[20, 8, 34], [52, 6, 22], [84, 9, 40], [122, 7, 26], [158, 10, 38]];
  const near = [[8, 7, 26], [40, 5, 18], [72, 6, 14], [104, 6, 20], [140, 6, 16], [172, 8, 30]];
  p.shade(0, 0, 180, 150, (x, y) => {
    if (y >= FLOOR) {
      const row = y - FLOOR, n = hash(Math.floor(x / 4), Math.floor(y / 3));
      const band = row < 2 ? 5 : row < 8 ? 4 : row < 16 ? 3 : 2;
      return C[n > 0.84 ? Math.min(band + 1, 5) : n < 0.16 ? band - 1 : band];
    }
    const base = ceil(x);
    if (y < spike(x, near, base)) return C[hash(Math.floor(x / 3), Math.floor(y / 4)) > 0.7 ? 3 : 2];
    if (y < spike(x, far, base + 8)) return C[2];
    // the back wall with rough, darker pillars standing in the gloom
    const pillar = Math.sin(x * 0.09 + 0.5) > 0.55;
    if (y > FLOOR - 10 + 3 * Math.sin(x * 0.2)) return C[3];
    return C[pillar ? 2 : 1];
  });
  const crystal = (bx, h, w, lean, pulse) => {
    for (let k = 0; k < h; k++) {
      const hw = w * (1 - k / h), cx = bx + lean * k;
      for (let x = -hw; x <= hw; x++) p.dot(cx + x, FLOOR - k, K[x < -hw * 0.3 ? 3 : x < hw * 0.3 ? 2 : 1]);
    }
    p.glow(bx, FLOOR - h / 2, 16, K[2], 0.2 + 0.2 * pulse);
  };
  const cluster = [[12, 16, 3.5, 0.15], [18, 9, 2.5, 0.35], [7, 8, 2.5, -0.3], [163, 20, 4, -0.12], [170, 11, 3, 0.25], [156, 9, 2.5, -0.35]];
  for (const [i, c] of cluster.entries()) crystal(c[0], c[1], c[2], c[3], 0.5 + 0.5 * Math.sin(ph + i));
  // specks of light caught in the rock
  for (let i = 0; i < 14; i++) {
    const x = hash(i, 3) * 180, y = 40 + hash(i, 4) * 70, tw = 0.5 + 0.5 * Math.sin(ph * 2 + i * 2.1);
    if (tw > 0.5) p.dot(x, y, K[1], tw);
  }
  // drips falling from the stalactites and splashing on the floor
  for (let i = 0; i < 3; i++) {
    const u = (t / D + i / 3) % 1, x = [40, 104, 140][i], y0 = 40;
    if (u < 0.5) p.dot(x, y0 + (FLOOR - y0) * (u / 0.5) ** 2, K[2]);
    else if (u < 0.62) { const k = (u - 0.5) / 0.12; p.dot(x - 3 * k, FLOOR - 2 + 2 * k, K[1]); p.dot(x + 3 * k, FLOOR - 2 + 2 * k, K[1]); }
  }
}
