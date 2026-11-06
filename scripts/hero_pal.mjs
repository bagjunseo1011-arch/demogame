// Preload for tools/act.mjs: recolors the stock 24x38 body. Load with node --import; HERO_PAL is a JSON palette.
import { pathToFileURL } from "node:url";
const { DUMMY_PAL } = await import(pathToFileURL(process.cwd() + "/src/core/actor.js").href);
Object.assign(DUMMY_PAL, JSON.parse(process.env.HERO_PAL));
