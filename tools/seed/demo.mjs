// Emulator only: makes the demo account for the presentation. Run after seed.mjs,
// every time the emulators start (their data is gone after a restart).
// Login: demo@example.test / demo-pass-1234
// A Lv.11 archer one battle short of Lv.12, all six skills, sword and armour on,
// worlds 1-2 cleared, a TOEIC exam, three unresolved misses and two past battles.
import { initializeApp } from "firebase-admin/app";
import { getAuth } from "firebase-admin/auth";
import { getFirestore, Timestamp } from "firebase-admin/firestore";

if (process.env.GOOGLE_APPLICATION_CREDENTIALS) {
  throw new Error("demo.mjs is for the local emulator only; unset GOOGLE_APPLICATION_CREDENTIALS");
}
process.env.FIRESTORE_EMULATOR_HOST ??= "127.0.0.1:8080";
process.env.FIREBASE_AUTH_EMULATOR_HOST ??= "127.0.0.1:9099";
process.env.GCLOUD_PROJECT = "demo-studyquest";
initializeApp();

const uid = "demo";
const auth = getAuth();
await auth.deleteUser(uid).catch(() => {});
await auth.createUser({ uid, email: "demo@example.test", password: "demo-pass-1234" });

// Cleared a stage yesterday, so today's clear continues the streak.
const d = new Date(Date.now() - 86400000);
const yesterday = `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}-${String(d.getDate()).padStart(2, "0")}`;

const db = getFirestore();
const u = db.collection("users").doc(uid);
await db.recursiveDelete(u);
const sword = { id: "wood-sword", name: "나무 검", slot: "weapon", atk: 2 };
const armor = { id: "leather-armor", name: "가죽 갑옷", slot: "armor", def: 2 };
await u.set({
  look: "archer_f", name: "스터디궁수", onboarded: true, level: 11, exp: 1090, gold: 120,
  stats: { hp: 160, atk: 30, def: 20, spd: 12 }, statPoints: 0,
  equipment: { owned: { [sword.id]: sword, [armor.id]: armor }, weapon: sword.id, armor: armor.id },
  skills: ["archer-1", "archer-2", "archer-3", "archer-4", "archer-5", "archer-6"], skillPoints: 0,
  streak: 3, lastClearDate: yesterday, titles: [], soundOn: false,
});
await u.collection("exams").doc("t").set({ examType: "toeic", examDate: "2026-12-20", targetLevel: 15 });
// Worlds 1 and 2 cleared, so the next stage is 3-1: a few turns long at Lv.11 (1-1 ends in one hit).
for (const w of [1, 2]) for (let i = 1; i <= 6; i++) {
  await u.collection("stageProgress").doc(`w${w}-${i}`).set({ cleared: true, bestTurns: 4 + i });
}
for (const [qid, lastPicked] of [["gram-001", 2], ["gram-015", 0], ["voc-002", 3]]) {
  await u.collection("wrongAnswers").doc(qid).set({ wrongCount: 1, lastWrongAt: Timestamp.now(), lastPicked, resolved: false });
}
const ans = (category, right, wrong) => [
  ...Array.from({ length: right }, (_, i) => ({ qid: `${category}-r${i}`, correct: true, category, difficulty: 1 })),
  ...Array.from({ length: wrong }, (_, i) => ({ qid: `${category}-w${i}`, correct: false, category, difficulty: 1 })),
];
await u.collection("battles").doc("b1").set({ stageId: "w1-1", result: "win", turns: 8, answers: [...ans("grammar", 4, 4), ...ans("vocab", 5, 1)] });
await u.collection("battles").doc("b2").set({ stageId: "w1-1", result: "win", turns: 7, answers: [...ans("grammar", 2, 0), ...ans("vocab", 3, 1)] });
console.log("demo account ready");
