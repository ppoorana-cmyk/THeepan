// Server-side account deletion (SRS 3.1, 3.8).
//
// Called by the signed-in user from the app after they re-enter their
// password. Deletes users/{uid} and everything under it (including the
// append-only audit log, which clients can't delete), the user's uploaded
// files, and the sign-in account.
const { onCall, HttpsError } = require("firebase-functions/v2/https");
const { initializeApp } = require("firebase-admin/app");
const { getAuth } = require("firebase-admin/auth");
const { getFirestore } = require("firebase-admin/firestore");
const { getStorage } = require("firebase-admin/storage");

initializeApp();

exports.deleteAccount = onCall(
  { region: "northamerica-northeast1", enforceAppCheck: false },
  async (request) => {
    const auth = request.auth;
    if (!auth) throw new HttpsError("unauthenticated", "Sign in first.");
    // Require a sign-in within the last 5 minutes (the app re-authenticates).
    const authTime = auth.token.auth_time * 1000;
    if (Date.now() - authTime > 5 * 60 * 1000) {
      throw new HttpsError(
        "failed-precondition",
        "Please enter your password again to delete your account.",
      );
    }
    const uid = auth.uid;
    const db = getFirestore();
    await db.recursiveDelete(db.collection("users").doc(uid));
    await getStorage().bucket().deleteFiles({ prefix: `users/${uid}/` });
    await getAuth().deleteUser(uid);
    return { deleted: true };
  },
);
