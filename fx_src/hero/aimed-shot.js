// The archer's aimed shot: bow-shot with a cold glint at the arrow head while aiming and a pale trail.
import { chain, READY, PAL } from "../../core/index.js";
import * as arrow from "../projectiles/arrow.js";
import * as charge from "../arcane/spell-charge.js";
import { BOW_REST } from "./_gear.js";

const LOOSE = 0.5, FLY = 0.08, HIT = LOOSE + FLY, TX = 60, START = 26, SPEED = (TX - START) / FLY;

export const meta = {
  name: "Aimed shot",
  desc: "The archer draws and holds while a cold glint gathers at the arrow head, then looses a fast shot on a pale trail.",
  tags: ["hero", "archer", "bow", "arrow", "one-shot"],
  size: [140, 90],
  origin: [44, 78],
  duration: 1.4,
  loop: false,
  fps: 30,
  bg: "ground",
  actor: 2,
  options: { seed: 1 },
};

const REST = { ...READY, ...BOW_REST };
const AIM = { ...REST, crouch: 3, lean: 1, fx: 18, fy: -28, sa: 0, bx: 10, by: -27, nocked: true, ffx: 11, fbx: -9 };
const DRAWN = { ...AIM, crouch: 4, lean: -2, fx: 18, bx: -3, by: -29, pull: true };
const LOOSED = { ...AIM, crouch: 3, lean: 2, fx: 19, fy: -28, bx: -9, by: -32, nocked: false, pull: false };
export const act = {
  target: false,
  poses: [
    [-0.3, REST],
    [-0.08, AIM],
    [0.16, DRAWN],
    [LOOSE, { ...DRAWN, crouch: 4 }],
    [LOOSE + 0.002, LOOSED, "snap"],
    [0.9, { ...LOOSED, bx: -6, by: -25 }],
    [1.2, REST],
    [1.4, REST],
  ],
  hits: [{ t: HIT, stop: 0.08, shake: 0.14, amp: 2, push: 2.4, straw: 16 }],
};

export const create = chain([
  { fx: charge, t: 0.15, until: LOOSE, x: 20, y: 0, palette: PAL.ice },
  { fx: arrow, t: LOOSE, until: HIT, x: (t) => START + (t - LOOSE) * SPEED, y: -28, wind: "#d8f4ff", palette: ["#1f4f94", "#58b4ec", "#d8f4ff", "#ffffff"] },
]);
