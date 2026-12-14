"use strict";
const { onCall, HttpsError } = require("firebase-functions/v2/https");
const { onSchedule } = require("firebase-functions/v2/scheduler");
const { db, options, uid, getAuth, FieldValue } = require("./shared");
async function deleteQuery(query) {
  for (;;) {
    const page = await query.limit(300).get();
    if (page.empty) return;
    const batch = db.batch();
    for (const doc of page.docs) batch.delete(doc.ref);
    await batch.commit();
  }
}
async function removePost(post) {
  await post.ref.delete();
  await deleteQuery(db.collection("reports").where("postId", "==", post.id));
  await deleteQuery(db.collectionGroup("feed").where("id", "==", post.id));
  await deleteQuery(
    db.collectionGroup("notifications").where("postId", "==", post.id),
  );
}
async function cleanupAccount(user) {
  await db.doc("users/" + user).set({ deleting: true }, { merge: true });
  try {
    await getAuth().updateUser(user, { disabled: true });
    await getAuth().revokeRefreshTokens(user);
  } catch (error) {
    if (error.code !== "auth/user-not-found") throw error;
  }
  const groups = await db
    .collection("groups")
    .where("members", "array-contains", user)
    .get();
  for (const groupDoc of groups.docs) {
    const deleted = await db.runTransaction(async (tx) => {
      const snap = await tx.get(groupDoc.ref);
      if (!snap.exists) return false;
      const group = snap.data(),
        members = group.members.filter((id) => id !== user);
      if (members.length === 0) {
        tx.set(
          db.doc("users/" + user),
          { deleting: true, deletedGroups: FieldValue.arrayUnion(groupDoc.id) },
          { merge: true },
        );
        tx.delete(groupDoc.ref);
        tx.delete(db.doc("invites/" + group.inviteCode));
        return true;
      }
      tx.update(groupDoc.ref, {
        members,
        ownerId: group.ownerId === user ? members[0] : group.ownerId,
      });
      return false;
    });
    if (deleted) {
      const posts = await db
        .collection("posts")
        .where("groupId", "==", groupDoc.id)
        .get();
      for (const post of posts.docs) await removePost(post);
    }
  }
  const job = (await db.doc("users/" + user).get()).data();
  for (const id of job?.deletedGroups || []) {
    const posts = await db.collection("posts").where("groupId", "==", id).get();
    for (const post of posts.docs) await removePost(post);
  }
  const authored = await db
    .collection("posts")
    .where("authorId", "==", user)
    .get();
  for (const post of authored.docs) await removePost(post);
  const joining = await db
    .collection("posts")
    .where("participantIds", "array-contains", user)
    .get();
  for (const post of joining.docs) {
    await db.runTransaction(async (tx) => {
      const snap = await tx.get(post.ref);
      if (!snap.exists) return;
      const p = snap.data(),
        names = { ...p.participantNames };
      delete names[user];
      tx.update(post.ref, {
        participantIds: p.participantIds.filter((id) => id !== user),
        participantNames: names,
      });
    });
  }
  await deleteQuery(db.collectionGroup("feed").where("authorId", "==", user));
  await deleteQuery(
    db.collectionGroup("feed").where("participantIds", "array-contains", user),
  );
  await deleteQuery(
    db.collectionGroup("notifications").where("authorId", "==", user),
  );
  await deleteQuery(db.collection("reports").where("reporterId", "==", user));
  await deleteQuery(db.collection("reports").where("targetUserId", "==", user));
  await deleteQuery(db.collection("reports").where("resolvedBy", "==", user));
  await deleteQuery(db.collectionGroup("blocks").where("userId", "==", user));
  try {
    await getAuth().deleteUser(user);
  } catch (error) {
    if (error.code !== "auth/user-not-found") throw error;
  }
  await db.recursiveDelete(db.doc("users/" + user));
}
exports.deleteAccount = onCall(options, async (r) => {
  const user = await uid(r, true);
  if (
    !Number.isFinite(r.auth.token.auth_time) ||
    Date.now() / 1000 - r.auth.token.auth_time > 300
  )
    throw new HttpsError("unauthenticated", "再認証してください");
  await cleanupAccount(user);
});
exports.retryAccountDeletion = onSchedule(
  { schedule: "every 60 minutes", region: options.region, maxInstances: 1 },
  async () => {
    const users = await db
      .collection("users")
      .where("deleting", "==", true)
      .limit(20)
      .get();
    for (const user of users.docs) {
      try {
        await cleanupAccount(user.id);
      } catch (error) {
        console.error("Account deletion retry failed", error.code || "unknown");
      }
    }
  },
);
