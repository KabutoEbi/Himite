"use strict";
const { onCall, HttpsError } = require("firebase-functions/v2/https");
const {
  db,
  options,
  uid,
  identifier,
  text,
  groupFor,
  FieldValue,
  getAuth,
} = require("./shared");
exports.reportPost = onCall(options, async (r) => {
  const user = await uid(r),
    id = identifier(r.data.id),
    reason = text(r.data.reason, 1000);
  await db.runTransaction(async (tx) => {
    const post = await tx.get(db.doc("posts/" + id));
    if (!post.exists) throw new HttpsError("not-found", "募集がありません");
    await groupFor(tx, post.data().groupId, user);
    const ref = db.doc("reports/" + user + "_" + id);
    const old = await tx.get(ref);
    if (old.exists) return;
    tx.create(ref, {
      reporterId: user,
      targetUserId: post.data().authorId,
      postId: id,
      groupId: post.data().groupId,
      title: post.data().title,
      reason,
      status: "open",
      createdAt: FieldValue.serverTimestamp(),
    });
  });
});
exports.blockUser = onCall(options, async (r) => {
  const user = await uid(r),
    target = identifier(r.data.userId);
  if (user === target)
    throw new HttpsError("invalid-argument", "自分はブロックできません");
  const ref = db.doc("users/" + user + "/blocks/" + target);
  if (r.data.blocked === false) {
    await ref.delete();
    return;
  }
  const groups = await db
    .collection("groups")
    .where("members", "array-contains", user)
    .get();
  if (!groups.docs.some((g) => g.data().members.includes(target)))
    throw new HttpsError(
      "permission-denied",
      "同じグループのメンバーだけブロックできます",
    );
  const profile = await getAuth().getUser(target);
  await ref.set({
    userId: target,
    name: profile.displayName || "ユーザー",
    createdAt: FieldValue.serverTimestamp(),
  });
});
function moderator(r) {
  if (r.auth?.token.moderator !== true)
    throw new HttpsError("permission-denied", "管理者専用です");
}
exports.listReports = onCall(options, async (r) => {
  await uid(r);
  moderator(r);
  const reports = await db
    .collection("reports")
    .orderBy("createdAt", "desc")
    .limit(100)
    .get();
  return {
    reports: reports.docs.map((doc) => ({
      id: doc.id,
      ...doc.data(),
      createdAt: doc.data().createdAt?.toDate().toISOString() || null,
    })),
  };
});
exports.resolveReport = onCall(options, async (r) => {
  const user = await uid(r);
  moderator(r);
  const ref = db.doc("reports/" + text(r.data.id, 300));
  await db.runTransaction(async (tx) => {
    const report = await tx.get(ref);
    if (!report.exists) throw new HttpsError("not-found", "通報がありません");
    if (r.data.removePost === true)
      tx.delete(db.doc("posts/" + identifier(report.data().postId)));
    tx.update(ref, {
      status: "resolved",
      resolvedBy: user,
      resolvedAt: FieldValue.serverTimestamp(),
    });
  });
});
