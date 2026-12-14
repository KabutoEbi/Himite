"use strict";
const { onCall, HttpsError } = require("firebase-functions/v2/https");
const { db, options, uid, FieldValue, getAuth } = require("./shared");
exports.deleteAccount = onCall(options, async (r) => {
  const user = uid(r);
  if (Date.now() / 1000 - r.auth.token.auth_time > 300)
    throw new HttpsError("unauthenticated", "再認証してください");
  const owned = await db
    .collection("groups")
    .where("ownerId", "==", user)
    .limit(1)
    .get();
  if (!owned.empty)
    throw new HttpsError(
      "failed-precondition",
      "グループ主催者のアカウントは削除できません。管理者へお問い合わせください",
    );
  const groups = await db
    .collection("groups")
    .where("members", "array-contains", user)
    .get();
  for (const group of groups.docs)
    await group.ref.update({ members: FieldValue.arrayRemove(user) });
  const posts = await db
    .collection("posts")
    .where("participantIds", "array-contains", user)
    .get();
  for (const post of posts.docs) {
    await db.runTransaction(async (tx) => {
      const p = (await tx.get(post.ref)).data();
      if (!p) return;
      const names = { ...p.participantNames };
      delete names[user];
      tx.update(post.ref, {
        participantIds: p.participantIds.filter((id) => id !== user),
        participantNames: names,
      });
    });
  }
  await db.recursiveDelete(db.doc("users/" + user));
  await getAuth().deleteUser(user);
});
