// Loads the seed/*.json game data into Firestore; the app itself cannot write there.
// Goes to the local emulator unless GOOGLE_APPLICATION_CREDENTIALS names a
// service account key, so a stray run never touches a real project.
import { readFileSync } from "node:fs";
import { initializeApp } from "firebase-admin/app";
import { getFirestore } from "firebase-admin/firestore";

if (!process.env.GOOGLE_APPLICATION_CREDENTIALS) {
  process.env.FIRESTORE_EMULATOR_HOST ??= "127.0.0.1:8080";
  process.env.GCLOUD_PROJECT = "demo-studyquest";
}
initializeApp();

const db = getFirestore();
for (const name of ["questions", "monsters", "stages"]) {
  const url = new URL(`../../seed/${name}.json`, import.meta.url);
  const docs = JSON.parse(readFileSync(url, "utf8"));
  const batch = db.batch();
  for (const { id, ...doc } of docs) batch.set(db.doc(`${name}/${id}`), doc);
  await batch.commit();
  console.log(`seeded ${docs.length} ${name}`);
}
