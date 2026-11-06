// The archer's heavy shot: a long draw while light gathers on the arrow head, then one hard shot.
import { chain, READY, PAL } from "../../core/index.js";
import * as arrow from "../projectiles/arrow.js";
import * as charge from "../arcane/spell-charge.js";
import { BOW_REST } from "./_gear.js";

const LOOSE = 1.05, FLY = 0.07, HIT = LOOSE + FLY, TX = 60, START = 26, SPEED = (TX - START) / FLY;

export const meta = {
  name: "Power shot",
  desc: "The archer draws slowly while golden light gathers at the arrow head, holds, and looses a single hard shot.",
  tags: ["hero", "archer", "bow", "arrow", "charge", "one-shot"],
  size: [132, 96],
  origin: [36, 80],
  duration: 2,
  loop: false,
  fps: 30,
  bg: "ground",
  actor: 2,
  options: { seed: 1 },
};

const REST = { ...READY, ...BOW_REST };
const AIM = { ...REST, crouch: 3, lean: 1, fx: 18, fy: -28, sa: 0, bx: 10, by: -27, nocked: true, ffx: 11, fbx: -9 };
const DRAWN = { ...AIM, crouch: 5, lean: -3, fx: 18, bx: -4, by: -29, pull: true };
const LOOSED = { ...AIM, crouch: 3, lean: 3, x: -3, fx: 19, fy: -28, bx: -10, by: -33, nocked: false, pull: false };
export const act = {
  target: false,
  poses: [
    [-0.3, REST],
    [-0.08, AIM],
    [0.4, DRAWN],
    [LOOSE, { ...DRAWN, crouch: 6, lean: -4 }],
    [LOOSE + 0.002, LOOSED, "snap"],
    [1.5, { ...LOOSED, bx: -6, by: -25 }],
    [1.8, REST],
    [2, REST],
  ],
  hits: [{ t: HIT, stop: 0.12, shake: 0.26, amp: 3, push: 2.8, straw: 22 }],
  dust: [{ t: LOOSE, x: -6, n: 6, dir: -1 }],
};

export const create = chain([
  { fx: charge, t: 0.3, until: LOOSE, x: 20, y: 0, palette: PAL.gold },
  { fx: arrow, t: LOOSE, until: HIT, x: (t) => START + (t - LOOSE) * SPEED, y: -28 },
]);
