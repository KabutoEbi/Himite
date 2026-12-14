"use strict";
const { onCall, HttpsError } = require("firebase-functions/v2/https");
const {
  db,
  options,
  uid,
  text,
  identifier,
  groupFor,
  getAuth,
} = require("./shared");
exports.savePost = onCall(options, async (r) => {
  const user = await uid(r),
    p = r.data;
  const id = identifier(p.id),
    groupId = identifier(p.groupId);
  await db.runTransaction(async (tx) => {
    const group = await groupFor(tx, groupId, user);
    const ref = db.doc("posts/" + id),
      old = await tx.get(ref);
    if (
      old.exists &&
      (old.data().authorId !== user || old.data().groupId !== groupId)
    )
      throw new HttpsError("permission-denied", "主催者だけが編集できます");
    const participants = old.exists ? old.data().participantIds : [];
    const number = p.number;
    if (
      !Number.isInteger(number) ||
      number < 0 ||
      (number > 0 && number < participants.length)
    )
      throw new HttpsError("invalid-argument", "定員が不正です");
    const time = new Date(p.time),
      deadline = new Date(p.deadline);
    if (
      !Number.isFinite(+time) ||
      !Number.isFinite(+deadline) ||
      +deadline > +time ||
      (!p.isManuallyClosed && +deadline <= Date.now())
    )
      throw new HttpsError("invalid-argument", "日時が不正です");
    tx.set(ref, {
      id,
      authorId: user,
      title: text(p.title),
      place: text(p.place),
      time: time.toISOString(),
      deadline: deadline.toISOString(),
      number,
      groupId,
      group: group.name,
      createdAt: old.exists ? old.data().createdAt : new Date().toISOString(),
      isManuallyClosed:
        old.exists &&
        (old.data().isManuallyClosed || p.isManuallyClosed === true),
      participantIds: participants,
      participantNames: old.exists ? old.data().participantNames : {},
    });
  });
});
exports.participate = onCall(options, async (r) => {
  const user = await uid(r);
  const profile = await getAuth().getUser(user);
  await db.runTransaction(async (tx) => {
    const ref = db.doc("posts/" + identifier(r.data.id));
    const snap = await tx.get(ref);
    if (!snap.exists) throw new HttpsError("not-found", "募集がありません");
    const p = snap.data();
    await groupFor(tx, p.groupId, user);
    if (r.data.joining === true) {
      const blocked = await tx.get(
        db.doc("users/" + user + "/blocks/" + p.authorId),
      );
      const blockedByAuthor = await tx.get(
        db.doc("users/" + p.authorId + "/blocks/" + user),
      );
      if (blocked.exists || blockedByAuthor.exists)
        throw new HttpsError("permission-denied", "この募集には参加できません");
    }
    const ids = new Set(p.participantIds),
      names = { ...p.participantNames };
    if (r.data.joining === true && !ids.has(user)) {
      if (
        p.isManuallyClosed ||
        Date.parse(p.deadline) <= Date.now() ||
        (p.number > 0 && ids.size >= p.number)
      )
        throw new HttpsError(
          "failed-precondition",
          "締切または定員に達しました",
        );
      ids.add(user);
      names[user] = profile.displayName || "ユーザー";
    } else if (r.data.joining === false) {
      ids.delete(user);
      delete names[user];
    }
    tx.update(ref, { participantIds: [...ids], participantNames: names });
  });
});
exports.deletePost = onCall(options, async (r) => {
  const user = await uid(r),
    ref = db.doc("posts/" + identifier(r.data.id));
  await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (snap.exists && snap.data().authorId !== user)
      throw new HttpsError("permission-denied", "主催者だけが削除できます");
    tx.delete(ref);
  });
});
