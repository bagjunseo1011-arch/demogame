// The archer's wind arrow: power-shot timing, but green-white wind gathers on the head and trails the shot.
import { chain, READY, PAL } from "../../core/index.js";
import * as arrow from "../projectiles/arrow.js";
import * as charge from "../arcane/spell-charge.js";
import { BOW_REST } from "./_gear.js";

const LOOSE = 1.05, FLY = 0.07, HIT = LOOSE + FLY, TX = 60, START = 26, SPEED = (TX - START) / FLY;

export const meta = {
  name: "Wind arrow",
  desc: "The archer rises into the air while wind gathers green-white at the arrow head, and looses from the top of the jump on a howling trail.",
  tags: ["hero", "archer", "bow", "arrow", "wind", "charge", "one-shot"],
  size: [140, 100],
  origin: [44, 84],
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
};

export const create = chain([
  { fx: charge, t: 0.3, until: LOOSE, x: 20, y: -6, palette: PAL.leaf },
  { fx: arrow, t: LOOSE, until: HIT, x: (t) => START + (t - LOOSE) * SPEED, y: -34, wind: "#e4ffb0", palette: ["#225224", "#4f9a3a", "#b4e070", "#ffffff"] },
]);
