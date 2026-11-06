// Writes assets/sfx/*.wav: every sound in the game is synthesized here, so there is nothing to license.
// Run from the repo root: node scripts/gen_sfx.mjs
import { mkdirSync, writeFileSync } from "node:fs";

const RATE = 11025;
let seed = 12345;
const noise = () => ((seed = (seed * 1103515245 + 12345) & 0x7fffffff) / 0x3fffffff) - 1;
const hz = (midi) => 440 * 2 ** ((midi - 69) / 12);

const wave = {
  square: (ph) => (ph % 1 < 0.5 ? 1 : -1),
  pulse: (ph) => (ph % 1 < 0.25 ? 1 : -1),
  tri: (ph) => 4 * Math.abs((ph % 1) - 0.5) - 1,
  noise: () => noise(),
};

/** Mixes one note into buf at time t: pitch slides from f0 to f1, volume falls away over len seconds. */
function tone(buf, t, len, f0, f1, type, vol, attack = 0.002) {
  const start = Math.round(t * RATE), n = Math.round(len * RATE);
  let ph = 0;
  for (let i = 0; i < n && start + i < buf.length; i++) {
    const u = i / n, f = f0 + (f1 - f0) * u, env = Math.min(1, i / RATE / attack) * (1 - u) ** 1.4;
    ph += f / RATE;
    buf[start + i] += wave[type](ph) * env * vol;
  }
}

function wav(buf) {
  const peak = buf.reduce((m, v) => Math.max(m, Math.abs(v)), 0.001);
  const gain = peak > 0.9 ? 0.9 / peak : 1;
  const out = Buffer.alloc(44 + buf.length);
  out.write("RIFF", 0); out.writeUInt32LE(36 + buf.length, 4); out.write("WAVEfmt ", 8);
  out.writeUInt32LE(16, 16); out.writeUInt16LE(1, 20); out.writeUInt16LE(1, 22);
  out.writeUInt32LE(RATE, 24); out.writeUInt32LE(RATE, 28); out.writeUInt16LE(1, 32); out.writeUInt16LE(8, 34);
  out.write("data", 36); out.writeUInt32LE(buf.length, 40);
  for (let i = 0; i < buf.length; i++) out[44 + i] = Math.round(128 + buf[i] * gain * 127);
  return out;
}

const sfx = (seconds, draw) => {
  const buf = new Float64Array(Math.round(seconds * RATE));
  draw(buf);
  return wav(buf);
};
const melody = (buf, notes, step, type, vol) => notes.forEach((m, i) => tone(buf, i * step, step * 1.6, hz(m), hz(m), type, vol));

const effects = {
  slash: sfx(0.22, (b) => { tone(b, 0, 0.2, 2400, 500, "noise", 0.6); tone(b, 0, 0.14, 900, 300, "square", 0.25); }),
  magic: sfx(0.4, (b) => { tone(b, 0, 0.35, 300, 1500, "square", 0.3); tone(b, 0.05, 0.3, 500, 2000, "pulse", 0.2); }),
  arrow: sfx(0.2, (b) => { tone(b, 0, 0.05, 700, 200, "square", 0.45); tone(b, 0.02, 0.17, 3000, 1200, "noise", 0.3); }),
  hit: sfx(0.16, (b) => { tone(b, 0, 0.14, 300, 70, "square", 0.5); tone(b, 0, 0.08, 1500, 400, "noise", 0.5); }),
  heavy: sfx(0.4, (b) => { tone(b, 0, 0.38, 160, 40, "square", 0.6); tone(b, 0, 0.3, 1800, 200, "noise", 0.7); }),
  hurt: sfx(0.22, (b) => { tone(b, 0, 0.2, 500, 120, "pulse", 0.5); tone(b, 0, 0.1, 900, 300, "noise", 0.3); }),
  guard: sfx(0.24, (b) => { tone(b, 0, 0.22, 1400, 1200, "square", 0.3); tone(b, 0.01, 0.2, 2100, 1800, "tri", 0.3); }),
  dodge: sfx(0.18, (b) => tone(b, 0, 0.17, 500, 1500, "tri", 0.5)),
  potion: sfx(0.5, (b) => melody(b, [72, 76, 79, 84], 0.08, "tri", 0.5)),
  win: sfx(1.1, (b) => melody(b, [72, 72, 72, 76, 79, 84, 84], 0.13, "square", 0.32)),
  lose: sfx(1.1, (b) => melody(b, [67, 63, 60, 55, 48], 0.19, "tri", 0.55)),
  levelup: sfx(1.0, (b) => melody(b, [72, 76, 79, 84, 88, 91], 0.11, "pulse", 0.35)),
  clear: sfx(0.7, (b) => melody(b, [76, 79, 84], 0.14, "square", 0.32)),
};

// Four-bar loops. Each chord is a root note; the arpeggio walks its triad.
function music({ bpm, chords, minor, lead, drums }) {
  const beat = 60 / bpm, step = beat / 2, steps = chords.length * 8;
  const buf = new Float64Array(Math.round(steps * step * RATE));
  chords.forEach((root, bar) => {
    const third = minor[bar] ? 3 : 4;
    for (let i = 0; i < 8; i++) {
      const t = (bar * 8 + i) * step;
      if (i % 2 === 0) tone(buf, t, step * 1.8, hz(root - 12), hz(root - 12), "tri", 0.5);
      const arp = [0, third, 7, 12, 7, third, 0, 7][i];
      tone(buf, t, step * 0.9, hz(root + 12 + arp), hz(root + 12 + arp), "pulse", 0.11);
      if (drums) {
        if (i % 4 === 2) tone(buf, t, 0.09, 2600, 1500, "noise", 0.2);
        if (i % 4 === 0) tone(buf, t, 0.1, 170, 60, "tri", 0.5);
      }
    }
  });
  lead.forEach(([at, midi, beats]) => tone(buf, at * step, beats * step, hz(midi), hz(midi), "square", 0.16, 0.01));
  return wav(buf);
}

const line = (notes) => notes.map(([midi, beats], i) => [notes.slice(0, i).reduce((a, n) => a + n[1], 0), midi, beats]).filter((n) => n[1]);

const tracks = {
  bgm1: music({ // a bright march over the meadow
    bpm: 132, chords: [60, 65, 67, 60, 60, 65, 67, 67], minor: [0, 0, 0, 0, 0, 0, 0, 0], drums: true,
    lead: line([[72, 4], [76, 2], [79, 2], [81, 4], [79, 4], [79, 3], [77, 1], [76, 2], [74, 2], [72, 8], [72, 4], [76, 2], [79, 2], [81, 4], [84, 4], [83, 4], [79, 4], [74, 8]]),
  }),
  bgm2: music({ // slow and hollow in the cave
    bpm: 104, chords: [57, 53, 55, 52, 57, 53, 50, 52], minor: [1, 0, 0, 1, 1, 0, 1, 1], drums: false,
    lead: line([[69, 6], [72, 2], [71, 8], [69, 4], [65, 4], [64, 8], [69, 6], [72, 2], [74, 8], [72, 4], [71, 4], [64, 8]]),
  }),
  bgm3: music({ // driving and minor in the ruins
    bpm: 148, chords: [50, 50, 58, 57, 50, 50, 55, 57], minor: [1, 1, 0, 0, 1, 1, 1, 0], drums: true,
    lead: line([[74, 3], [77, 1], [74, 2], [72, 2], [74, 8], [70, 4], [69, 4], [73, 8], [74, 3], [77, 1], [79, 2], [81, 2], [79, 4], [77, 4], [76, 4], [73, 4], [69, 8]]),
  }),
};

mkdirSync("assets/sfx", { recursive: true });
for (const [name, data] of Object.entries({ ...effects, ...tracks })) writeFileSync(`assets/sfx/${name}.wav`, data);
