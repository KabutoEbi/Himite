const { test } = require("node:test");
const assert = require("node:assert/strict");
const api = require("./index");
const { getFirestore } = require("firebase-admin/firestore");
const { getAuth } = require("firebase-admin/auth");
test("concurrent participants cannot take the same final place; cancellation is idempotent", async () => {
  const db = getFirestore(),
    auth = getAuth();
  for (const uid of ["owner", "first", "second"]) {
    try {
      await auth.createUser({ uid, displayName: uid });
    } catch (e) {
      if (e.code !== "auth/uid-already-exists") throw e;
    }
  }
  await db.doc("groups/race").set({
    members: ["owner", "first", "second"],
    ownerId: "owner",
    name: "Race",
  });
  await db.doc("posts/race").set({
    groupId: "race",
    authorId: "owner",
    number: 1,
    participantIds: [],
    participantNames: {},
    deadline: new Date(Date.now() + 60000).toISOString(),
  });
  const request = (uid) => ({
    auth: { uid, token: {} },
    data: { id: "race", joining: true },
  });
  const results = await Promise.allSettled([
    api.participate.run(request("first")),
    api.participate.run(request("second")),
  ]);
  assert.equal(results.filter((r) => r.status === "fulfilled").length, 1);
  const post = (await db.doc("posts/race").get()).data();
  assert.equal(post.participantIds.length, 1);
  const winner = post.participantIds[0];
  await api.participate.run({
    auth: { uid: winner },
    data: { id: "race", joining: false },
  });
  await api.participate.run({
    auth: { uid: winner },
    data: { id: "race", joining: false },
  });
  assert.equal(
    (await db.doc("posts/race").get()).data().participantIds.length,
    0,
  );
});
test("closed posts and outsiders cannot join", async () => {
  const db = getFirestore();
  await db.doc("posts/closed").set({
    groupId: "race",
    authorId: "owner",
    number: 0,
    isManuallyClosed: true,
    participantIds: [],
    participantNames: {},
    deadline: new Date(Date.now() + 60000).toISOString(),
  });
  await assert.rejects(
    api.participate.run({
      auth: { uid: "first" },
      data: { id: "closed", joining: true },
    }),
  );
  try {
    await getAuth().createUser({ uid: "outsider" });
  } catch (e) {
    if (e.code !== "auth/uid-already-exists") throw e;
  }
  await assert.rejects(
    api.participate.run({
      auth: { uid: "outsider" },
      data: { id: "race", joining: true },
    }),
  );
});
test("group roster exposes display names only to current members", async () => {
  const result = await api.getGroupMembers.run({
    auth: { uid: "first" },
    data: { id: "race" },
  });
  assert.equal(result.members.length, 3);
  assert.ok(result.members.every((member) => typeof member.name === "string"));
  assert.ok(result.members.every((member) => !Object.hasOwn(member, "email")));
  await assert.rejects(
    api.getGroupMembers.run({
      auth: { uid: "outsider" },
      data: { id: "race" },
    }),
  );
});
test("only owners can manage a group and invitation codes cannot be rotated", async () => {
  const db = getFirestore();
  const group = await api.createGroup.run({
    auth: { uid: "owner" },
    data: { name: "Friends" },
  });
  const ref = db.doc("groups/" + group.id);
  const old = (await ref.get()).data().inviteCode;
  await api.joinGroup.run({ auth: { uid: "first" }, data: { code: old } });
  await assert.rejects(
    api.manageGroup.run({
      auth: { uid: "first" },
      data: { id: group.id, action: "rename", name: "hijacked" },
    }),
  );
  await assert.rejects(
    api.manageGroup.run({
      auth: { uid: "owner" },
      data: { id: group.id, action: "rotateInvite" },
    }),
    (error) => error.code === "invalid-argument",
  );
  assert.equal((await ref.get()).data().inviteCode, old);
  assert.equal((await db.doc("invites/" + old).get()).data().groupId, group.id);
  await api.manageGroup.run({
    auth: { uid: "owner" },
    data: { id: group.id, action: "transfer", userId: "first" },
  });
  await api.joinGroup.run({ auth: { uid: "second" }, data: { code: old } });
  await api.leaveGroup.run({ auth: { uid: "owner" }, data: { id: group.id } });
  assert.deepEqual((await ref.get()).data().members, ["first", "second"]);
  assert.equal((await ref.get()).data().inviteCode, old);
});
