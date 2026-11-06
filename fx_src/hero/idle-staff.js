// Stands ready with a staff, breathing, the gem pulsing.
import { READY } from "../../core/index.js";
import { STAFF_REST } from "./_gear.js";

export const meta = {
  name: "Mage idle",
  desc: "The mage stands with a staff held upright, chest rising and falling, a soft light on the gem.",
  tags: ["hero", "idle", "mage", "loop"],
  size: [64, 80],
  origin: [20, 68],
  duration: 1.5,
  loop: true,
  fps: 12,
  bg: "ground",
  actor: 2,
  options: { seed: 1 },
};

const REST = { ...READY, ...STAFF_REST, x: -6 };
const IN = { ...REST, crouch: 4, fy: -19, by: -18, sa: -1.2 };
export const act = {
  target: false,
  poses: [[0, REST], [0.75, IN], [1.5, REST]],
};

export function draw(p, t) {
  const k = Math.sin((t / meta.duration) * Math.PI * 2);
  p.glow(-6, -14, 22, 0x9a7ae8, 0.05 + 0.015 * k);
  p.glow(14, -46, 9, 0x8fe8ff, 0.22 + 0.08 * k);
}
