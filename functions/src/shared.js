"use strict";
const { initializeApp } = require("firebase-admin/app");
const { getFirestore, FieldValue } = require("firebase-admin/firestore");
const { getAuth } = require("firebase-admin/auth");
const { getMessaging } = require("firebase-admin/messaging");
const { HttpsError } = require("firebase-functions/v2/https");
const { randomBytes } = require("node:crypto");
initializeApp();
const db = getFirestore();
const options = {
  region: "asia-northeast1",
  maxInstances: 10,
  enforceAppCheck: process.env.FUNCTIONS_EMULATOR !== "true",
};
async function uid(r, allowDeleting = false) {
  if (!r.auth) throw new HttpsError("unauthenticated", "ログインしてください");
  if (!allowDeleting) {
    try {
      const profile = await getAuth().getUser(r.auth.uid);
      if (profile.disabled) throw new Error("disabled");
    } catch (_) {
      throw new HttpsError("unauthenticated", "ログインし直してください");
    }
  }
  const account = await db.doc("users/" + r.auth.uid).get();
  if (!allowDeleting && account.data()?.deleting)
    throw new HttpsError("failed-precondition", "アカウントを削除中です");
  return r.auth.uid;
}
function text(value, max = 200) {
  if (typeof value !== "string" || !value.trim() || value.length > max)
    throw new HttpsError("invalid-argument", "入力内容を確認してください");
  return value.trim();
}
function identifier(value) {
  const id = text(value, 100);
  if (!/^[a-zA-Z0-9_-]+$/.test(id))
    throw new HttpsError("invalid-argument", "IDが不正です");
  return id;
}
async function groupFor(tx, id, user) {
  const ref = db.doc("groups/" + identifier(id));
  const snap = await tx.get(ref);
  if (!snap.exists || !snap.data().members.includes(user))
    throw new HttpsError("permission-denied", "グループへの参加が必要です");
  return { ref, ...snap.data() };
}

module.exports = {
  db,
  options,
  uid,
  text,
  identifier,
  groupFor,
  FieldValue,
  getAuth,
  getMessaging,
  randomBytes,
};
