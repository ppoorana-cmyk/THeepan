// Account deletion function test (SRS 3.8). Run: npm run test:functions
// Starts the Auth, Firestore, Storage and Functions emulators.
import { test } from "node:test";
import assert from "node:assert/strict";
import { initializeApp } from "firebase/app";
import {
  connectAuthEmulator,
  createUserWithEmailAndPassword,
  getAuth,
  signInWithEmailAndPassword,
} from "firebase/auth";
import {
  addDoc,
  collection,
  connectFirestoreEmulator,
  doc,
  getDoc,
  getDocs,
  getFirestore,
  serverTimestamp,
  setDoc,
} from "firebase/firestore";
import {
  connectStorageEmulator,
  getBytes,
  getStorage,
  listAll,
  ref,
  uploadBytes,
} from "firebase/storage";
import {
  connectFunctionsEmulator,
  getFunctions,
  httpsCallable,
} from "firebase/functions";

const projectId = "demo-phr";

function client(name) {
  const app = initializeApp(
    { projectId, apiKey: "demo-key", storageBucket: `${projectId}.firebasestorage.app` },
    name,
  );
  const auth = getAuth(app);
  connectAuthEmulator(auth, "http://127.0.0.1:9099", { disableWarnings: true });
  const db = getFirestore(app);
  connectFirestoreEmulator(db, "127.0.0.1", 8080);
  const storage = getStorage(app);
  connectStorageEmulator(storage, "127.0.0.1", 9199);
  const fns = getFunctions(app, "northamerica-northeast1");
  connectFunctionsEmulator(fns, "127.0.0.1", 5001);
  return { auth, db, storage, deleteAccount: httpsCallable(fns, "deleteAccount") };
}

async function seed(c, email) {
  const cred = await createUserWithEmailAndPassword(c.auth, email, "pw123456");
  const uid = cred.user.uid;
  await setDoc(doc(c.db, "users", uid), { consentVersion: 2 });
  await setDoc(doc(c.db, "users", uid, "measurements", "m1"), { type: "weight", value: 70 });
  await setDoc(doc(c.db, "users", uid, "medications", "med1"), { name: "Sample" });
  await addDoc(collection(c.db, "users", uid, "audit"), {
    action: "document.created",
    at: serverTimestamp(),
  });
  await uploadBytes(
    ref(c.storage, `users/${uid}/documents/d1/lab.pdf`),
    new TextEncoder().encode("%PDF-1.4 sample"),
    { contentType: "application/pdf" },
  );
  return uid;
}

test("deleteAccount removes only the caller's data, files and sign-in", async () => {
  const a = client("a");
  const b = client("b");
  const stamp = Date.now();
  const aliceUid = await seed(a, `alice${stamp}@example.com`);
  const bobUid = await seed(b, `bob${stamp}@example.com`);

  const res = await a.deleteAccount();
  assert.deepEqual(res.data, { deleted: true });

  // Alice: everything gone, including the sign-in account.
  await assert.rejects(
    signInWithEmailAndPassword(a.auth, `alice${stamp}@example.com`, "pw123456"),
    /user-not-found|invalid-credential/,
  );
  // Read Alice's data as Bob would be refused by rules, so check via Bob's own
  // data staying intact and Alice's storage prefix via the emulator REST API.
  const files = await fetch(
    `http://127.0.0.1:9199/v0/b/${projectId}.firebasestorage.app/o?prefix=users/${aliceUid}/`,
    { headers: { Authorization: "Bearer owner" } },
  ).then((r) => r.json());
  assert.equal((files.items ?? []).length, 0, "Alice's files remain");
  const docs = await fetch(
    `http://127.0.0.1:8080/v1/projects/${projectId}/databases/(default)/documents/users/${aliceUid}:listCollectionIds`,
    { method: "POST", headers: { Authorization: "Bearer owner" } },
  ).then((r) => r.json());
  assert.equal((docs.collectionIds ?? []).length, 0, "Alice's records remain");

  // Bob: untouched.
  assert.ok((await getDoc(doc(b.db, "users", bobUid))).exists());
  assert.equal((await getDocs(collection(b.db, "users", bobUid, "audit"))).size, 1);
  const bobFiles = await listAll(ref(b.storage, `users/${bobUid}/documents/d1`));
  assert.equal(bobFiles.items.length, 1);
  assert.ok((await getBytes(bobFiles.items[0])).byteLength > 0);
});

test("deleteAccount refuses callers who are not signed in", async () => {
  const c = client("anon");
  await assert.rejects(c.deleteAccount(), { code: "functions/unauthenticated" });
});
