// The mage's fireball skill: like fire-bolt, but a longer charge and a fireball twice the size.
import { chain, READY, PAL } from "../../core/index.js";
import * as charge from "../arcane/spell-charge.js";
import * as fireball from "../fire/fireball.js";
import { STAFF_REST } from "./_gear.js";

const THROW = 0.5, FLY = 0.2, HIT = THROW + FLY, TX = 60, SPEED = (TX - 26) / FLY;

export const meta = {
  name: "Fire blast",
  desc: "Fire gathers hot and bright on the staff, then a fireball twice the usual size rolls out at the target.",
  tags: ["hero", "mage", "fire", "spell", "projectile", "one-shot"],
  size: [160, 112],
  origin: [62, 96],
  duration: 1.5,
  loop: false,
  fps: 30,
  bg: "ground",
  actor: 2,
  options: { seed: 1 },
};

const REST = { ...READY, ...STAFF_REST };
const RAISED = { ...REST, crouch: 4, lean: -3, fx: 6, fy: -32, sa: -2, bx: 4, by: -24 };
const CAST = { ...REST, crouch: 4, lean: 5, fx: 20, fy: -24, sa: -0.2, bx: -3, by: -22, ffx: 12, fbx: -9 };
export const act = {
  target: false,
  poses: [
    [-0.3, REST],
    [0.1, RAISED],
    [THROW - 0.03, { ...RAISED, crouch: 5 }],
    [THROW, CAST, "snap"],
    [HIT + 0.2, CAST],
    [1.2, REST],
    [1.5, REST],
  ],
  hits: [{ t: HIT, stop: 0.1, shake: 0.2, amp: 3, push: 2.6, straw: 18 }],
  dust: [{ t: THROW, x: 13, n: 6, dir: 1 }],
};

export const create = chain([
  { fx: charge, t: 0.05, until: THROW, palette: PAL.fire },
  { fx: fireball, t: THROW, until: HIT, x: (t) => 26 + (t - THROW) * SPEED, y: -26, radius: 9 },
]);
