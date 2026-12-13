// Security rules tests (SRS 6: least privilege, append-only audit log).
// Run: npm test (starts the Firestore and Storage emulators).
import { readFileSync } from "node:fs";
import { after, before, beforeEach, test } from "node:test";
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from "@firebase/rules-unit-testing";
import {
  addDoc,
  collection,
  deleteDoc,
  doc,
  getDoc,
  serverTimestamp,
  setDoc,
  updateDoc,
} from "firebase/firestore";
import { ref, uploadBytes, getBytes } from "firebase/storage";

let env;
before(async () => {
  env = await initializeTestEnvironment({
    projectId: "demo-phr",
    firestore: { rules: readFileSync("firestore.rules", "utf8") },
    storage: { rules: readFileSync("storage.rules", "utf8") },
  });
});
after(() => env.cleanup());
beforeEach(async () => {
  await env.clearFirestore();
});

const alice = () => env.authenticatedContext("alice").firestore();
const bob = () => env.authenticatedContext("bob").firestore();
const anon = () => env.unauthenticatedContext().firestore();

test("owner can read and write their own records", async () => {
  const db = alice();
  await assertSucceeds(setDoc(doc(db, "users/alice"), { displayName: "A" }));
  await assertSucceeds(
    setDoc(doc(db, "users/alice/measurements/m1"), { value: 70 }),
  );
  await assertSucceeds(getDoc(doc(db, "users/alice/measurements/m1")));
  await assertSucceeds(deleteDoc(doc(db, "users/alice/measurements/m1")));
});

test("other users and signed-out visitors cannot read or write", async () => {
  await env.withSecurityRulesDisabled(async (c) => {
    await setDoc(doc(c.firestore(), "users/alice/documents/d1"), { t: "x" });
  });
  await assertFails(getDoc(doc(bob(), "users/alice/documents/d1")));
  await assertFails(setDoc(doc(bob(), "users/alice/documents/d2"), {}));
  await assertFails(getDoc(doc(anon(), "users/alice/documents/d1")));
  await assertFails(getDoc(doc(alice(), "other/x")));
});

test("the user document cannot be deleted from the app", async () => {
  await assertSucceeds(setDoc(doc(alice(), "users/alice"), { a: 1 }));
  await assertFails(deleteDoc(doc(alice(), "users/alice")));
});

test("audit log is append-only and uses server time", async () => {
  const db = alice();
  const col = collection(db, "users/alice/audit");
  await assertSucceeds(
    addDoc(col, { action: "measurement.created", measurementId: "m1", at: serverTimestamp() }),
  );
  await assertFails(addDoc(col, { action: "x", at: new Date(2000, 0, 1) }));
  await assertFails(addDoc(col, { action: "x" }));
  await env.withSecurityRulesDisabled(async (c) => {
    await setDoc(doc(c.firestore(), "users/alice/audit/e1"), { action: "a" });
  });
  await assertFails(updateDoc(doc(db, "users/alice/audit/e1"), { action: "b" }));
  await assertFails(deleteDoc(doc(db, "users/alice/audit/e1")));
  await assertFails(
    addDoc(collection(bob(), "users/alice/audit"), { action: "x", at: serverTimestamp() }),
  );
});

test("content reports are write-once and size-limited", async () => {
  const col = collection(alice(), "users/alice/contentReports");
  await assertSucceeds(addDoc(col, { articleId: "a", message: "Link broken" }));
  await assertFails(addDoc(col, { articleId: "a", message: "x".repeat(2001) }));
  await env.withSecurityRulesDisabled(async (c) => {
    await setDoc(doc(c.firestore(), "users/alice/contentReports/r1"), { message: "m" });
  });
  await assertFails(deleteDoc(doc(alice(), "users/alice/contentReports/r1")));
});

test("storage: owner only, PDF or image, under 20 MB", async () => {
  const s = env.authenticatedContext("alice").storage();
  const pdf = new Uint8Array([37, 80, 68, 70]);
  await assertSucceeds(
    uploadBytes(ref(s, "users/alice/documents/d1/f.pdf"), pdf, { contentType: "application/pdf" }),
  );
  await assertFails(
    uploadBytes(ref(s, "users/alice/documents/d1/f.exe"), pdf, { contentType: "application/octet-stream" }),
  );
  await assertFails(
    uploadBytes(ref(s, "users/alice/documents/d1/big.pdf"), new Uint8Array(20 * 1024 * 1024 + 1), { contentType: "application/pdf" }),
  );
  const other = env.authenticatedContext("bob").storage();
  await assertFails(getBytes(ref(other, "users/alice/documents/d1/f.pdf")));
  await assertFails(
    uploadBytes(ref(other, "users/alice/x.pdf"), pdf, { contentType: "application/pdf" }),
  );
});
