"use strict";
const { onCall, HttpsError } = require("firebase-functions/v2/https");
const {
  db,
  options,
  uid,
  text,
  groupFor,
  FieldValue,
  randomBytes,
  getAuth,
} = require("./shared");
exports.getGroupMembers = onCall(options, async (r) => {
  const user = await uid(r);
  const group = await db.runTransaction((tx) => groupFor(tx, r.data.id, user));
  const result = await getAuth().getUsers(
    group.members.map((id) => ({ uid: id })),
  );
  return {
    members: result.users.map((member) => ({
      uid: member.uid,
      name: member.displayName || "ユーザー",
    })),
  };
});
exports.createGroup = onCall(options, async (r) => {
  const user = await uid(r),
    name = text(r.data.name, 60);
  const ref = db.collection("groups").doc();
  const code = randomBytes(16).toString("hex");
  const batch = db.batch();
  batch.set(ref, { name, ownerId: user, members: [user], inviteCode: code });
  batch.set(db.doc("invites/" + code), { groupId: ref.id });
  await batch.commit();
  return { id: ref.id };
});
exports.joinGroup = onCall(options, async (r) => {
  const user = await uid(r),
    code = text(r.data.code, 64);
  await db.runTransaction(async (tx) => {
    const invite = await tx.get(db.doc("invites/" + code));
    if (!invite.exists)
      throw new HttpsError("not-found", "招待コードが無効です");
    const ref = db.doc("groups/" + invite.data().groupId);
    const group = (await tx.get(ref)).data();
    if (!group || group.members.length >= 100)
      throw new HttpsError("resource-exhausted", "グループに参加できません");
    tx.update(ref, { members: FieldValue.arrayUnion(user) });
  });
});
exports.leaveGroup = onCall(options, async (r) => {
  const user = await uid(r);
  await db.runTransaction(async (tx) => {
    const group = await groupFor(tx, r.data.id, user);
    if (group.ownerId === user)
      throw new HttpsError("failed-precondition", "主催者は退会できません");
    tx.update(group.ref, { members: FieldValue.arrayRemove(user) });
  });
});
exports.manageGroup = onCall(options, async (r) => {
  const user = await uid(r);
  await db.runTransaction(async (tx) => {
    const group = await groupFor(tx, r.data.id, user);
    if (group.ownerId !== user)
      throw new HttpsError("permission-denied", "主催者専用の操作です");
    switch (r.data.action) {
      case "rename":
        tx.update(group.ref, { name: text(r.data.name, 60) });
        break;
      case "transfer":
        if (!group.members.includes(r.data.userId))
          throw new HttpsError("invalid-argument", "メンバーを選んでください");
        tx.update(group.ref, { ownerId: r.data.userId });
        break;
      case "remove":
        if (r.data.userId === user)
          throw new HttpsError("failed-precondition", "自分は削除できません");
        tx.update(group.ref, {
          members: FieldValue.arrayRemove(text(r.data.userId)),
        });
        break;
      case "rotateInvite": {
        const code = randomBytes(16).toString("hex");
        tx.delete(db.doc("invites/" + group.inviteCode));
        tx.create(db.doc("invites/" + code), { groupId: group.ref.id });
        tx.update(group.ref, { inviteCode: code });
        break;
      }
      default:
        throw new HttpsError("invalid-argument", "操作が不正です");
    }
  });
});
