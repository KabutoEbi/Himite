"use strict";
const { onDocumentWritten } = require("firebase-functions/v2/firestore");
const { onSchedule } = require("firebase-functions/v2/scheduler");
const { db, options, FieldValue, getMessaging, getAuth } = require("./shared");
async function notify(user, id, title, body, postId) {
  const post = await db.doc("posts/" + postId).get();
  if (!post.exists) return;
  const author = post.data().authorId;
  const [account, blocked, blockedBy] = await Promise.all([
    db.doc("users/" + user).get(),
    db.doc("users/" + user + "/blocks/" + author).get(),
    db.doc("users/" + author + "/blocks/" + user).get(),
  ]);
  if (account.data()?.deleting || blocked.exists || blockedBy.exists) return;
  try {
    await getAuth().getUser(user);
  } catch (error) {
    if (error.code === "auth/user-not-found") return;
    throw error;
  }
  const ref = db.doc("users/" + user + "/notifications/" + id);
  const claimed = await db.runTransaction(async (tx) => {
    if ((await tx.get(ref)).exists) return false;
    tx.create(ref, {
      title,
      body,
      postId,
      authorId: author,
      createdAt: FieldValue.serverTimestamp(),
      read: false,
    });
    return true;
  });
  if (!claimed) return;
  const devices = await db.collection("users/" + user + "/devices").get();
  for (const device of devices.docs) {
    try {
      await getMessaging().send({
        token: device.data().token,
        notification: { title, body },
        data: { postId },
      });
    } catch (e) {
      if (
        [
          "messaging/registration-token-not-registered",
          "messaging/invalid-registration-token",
        ].includes(e.code)
      )
        await device.ref.delete();
      else console.error("Push delivery failed", e.code);
    }
  }
}
exports.postChanged = onDocumentWritten(
  { document: "posts/{id}", region: options.region, maxInstances: 10 },
  async (e) => {
    const before = e.data.before.data(),
      after = (await db.doc("posts/" + e.params.id).get()).data(),
      p = after || before;
    if (!p) return;
    const group = await db.doc("groups/" + p.groupId).get();
    const members = group.exists ? group.data().members : [];
    // Clients subscribe to canonical posts; avoid recreating deleted personal data.
    if (!after) {
      const copies = await db
        .collectionGroup("feed")
        .where("id", "==", e.params.id)
        .get();
      for (let i = 0; i < copies.docs.length; i += 300) {
        const batch = db.batch();
        for (const copy of copies.docs.slice(i, i + 300))
          batch.delete(copy.ref);
        await batch.commit();
      }
    }
    if (
      before &&
      after &&
      (before.title !== after.title ||
        before.time !== after.time ||
        before.place !== after.place ||
        before.isManuallyClosed !== after.isManuallyClosed)
    ) {
      await Promise.all(
        after.participantIds
          .filter((u) => members.includes(u))
          .map((u) =>
            notify(u, e.id, "募集が変更されました", after.title, e.params.id),
          ),
      );
    }
    if (
      after &&
      after.number > 0 &&
      after.participantIds.length === after.number &&
      (!before || before.participantIds.length < after.number)
    )
      await notify(
        after.authorId,
        e.id,
        "募集が満員になりました",
        after.title,
        e.params.id,
      );
  },
);
exports.groupChanged = onDocumentWritten(
  { document: "groups/{id}", region: options.region, maxInstances: 10 },
  async (e) => {
    const before = e.data.before.data()?.members || [],
      after = e.data.after.data()?.members || [];
    const posts = await db
      .collection("posts")
      .where("groupId", "==", e.params.id)
      .get();
    for (const user of new Set([...before, ...after])) {
      const removed = before.includes(user) && !after.includes(user);
      if (!removed) continue;
      // Bounded batches support groups with more than 500 historic posts.
      for (let i = 0; i < posts.docs.length; i += 400) {
        const batch = db.batch();
        for (const post of posts.docs.slice(i, i + 400)) {
          const ref = db.doc("users/" + user + "/feed/" + post.id);
          batch.delete(ref);
        }
        await batch.commit();
      }
    }
  },
);
exports.reminders = onSchedule(
  { schedule: "every 15 minutes", region: options.region, maxInstances: 1 },
  async () => {
    const now = Date.now(),
      limit = new Date(now + 86400000).toISOString();
    const events = await db
      .collection("posts")
      .where("time", ">", new Date(now).toISOString())
      .where("time", "<=", limit)
      .get();
    const deadlines = await db
      .collection("posts")
      .where("deadline", ">", new Date(now).toISOString())
      .where("deadline", "<=", limit)
      .get();
    const posts = new Map(
      [...events.docs, ...deadlines.docs].map((d) => [d.id, d]),
    );
    for (const doc of posts.values()) {
      const p = doc.data();
      if (p.isManuallyClosed) continue;
      const group = await db.doc("groups/" + p.groupId).get();
      if (!group.exists) continue;
      for (const user of p.participantIds.filter((u) =>
        group.data().members.includes(u),
      )) {
        if (Date.parse(p.time) <= now + 86400000)
          await notify(
            user,
            doc.id + "-event-" + p.time,
            "開催が近づいています",
            p.title,
            doc.id,
          );
        if (
          Date.parse(p.deadline) > now &&
          Date.parse(p.deadline) <= now + 86400000
        )
          await notify(
            user,
            doc.id + "-deadline-" + p.deadline,
            "締切が近づいています",
            p.title,
            doc.id,
          );
      }
    }
  },
);
