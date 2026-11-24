// Flames race out along the floor in a ring from the feet and fade before they burn down.
import * as base from "../fire/fire-ring.js";
import { trimmed } from "./_trim.js";

const fx = trimmed(base, 1.0, "Flames race out along the floor in a ring from the feet and fade before they burn down.");
export const meta = { ...fx.meta, name: "fire-ring-short", tags: [...fx.meta.tags, "hero", "trimmed"] };
export const create = fx.create;
