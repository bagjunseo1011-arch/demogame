// The ground jolts and a glowing rift tears out along the floor, then fades as the dust settles.
import * as base from "../nature/quake.js";
import { trimmed } from "./_trim.js";

const fx = trimmed(base, 1.0, "The ground jolts and a glowing rift tears out along the floor, then fades as the dust settles.");
export const meta = { ...fx.meta, name: "quake-short", tags: [...fx.meta.tags, "hero", "trimmed"] };
export const create = fx.create;
