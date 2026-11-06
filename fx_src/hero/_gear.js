// The mage's staff: the rig has no such weapon, so it is added here at load.
import { WEAPONS } from "../../core/rig.js";
import { hex } from "../../core/index.js";

const WOOD = hex("#8a5a34"), WOOD_D = hex("#5a3820"), GEM = hex("#8fe8ff"), GEM_D = hex("#2f8fd0"), GOLD = hex("#ffd25a");

WEAPONS.staff = {
  two: -8,
  draw(T) {
    for (let i = -12; i <= 24; i += 0.4) {
      T(i, -0.4, WOOD);
      T(i, 0.4, WOOD_D);
    }
    // a claw of gold holding a gem at the head
    for (let k = -2.2; k <= 2.2; k += 0.4) T(24, k, GOLD);
    for (let i = 25; i <= 29; i += 0.4)
      for (let k = -2; k <= 2; k += 0.4) {
        const d = Math.abs(i - 27) + Math.abs(k);
        if (d <= 2.4) T(i, k, k < 0 ? GEM : GEM_D);
      }
  },
};

export const STAFF_REST = { weapon: "staff", sa: -1.25, fx: 12, fy: -20, bx: 8, by: -19 };
export const BOW_REST = { weapon: "bow", sa: -0.4, fx: 12, fy: -20, bx: 6, by: -17 };
