const { test, before } = require("node:test");
const assert = require("node:assert/strict");
const api = require("./index");
const { getFirestore } = require("firebase-admin/firestore");
const { getAuth } = require("firebase-admin/auth");
const db = getFirestore();
const request = (uid, data = {}, moderator = false) => ({
  auth: { uid, token: { auth_time: Date.now() / 1000, moderator } },
  data,
});
before(async () => {
  for (const uid of ["policy-owner", "policy-member", "policy-outsider"]) {
    await getAuth().createUser({ uid, displayName: uid });
  }
  await db.doc("groups/policy-group").set({
    name: "Friends",
    ownerId: "policy-owner",
    members: ["policy-owner", "policy-member"],
    inviteCode: "policy-invite",
  });
  await db.doc("posts/policy-post").set({
    id: "policy-post",
    authorId: "policy-owner",
    groupId: "policy-group",
    title: "Lunch",
    place: "Cafe",
    number: 2,
    participantIds: [],
    participantNames: {},
    deadline: new Date(Date.now() + 3600000).toISOString(),
  });
});
test("reports require membership and only moderators can review them", async () => {
  await assert.rejects(
    api.reportPost.run(
      request("policy-outsider", { id: "policy-post", reason: "spam" }),
    ),
  );
  await api.reportPost.run(
    request("policy-member", { id: "policy-post", reason: "spam" }),
  );
  await api.reportPost.run(
    request("policy-member", { id: "policy-post", reason: "duplicate" }),
  );
  const reports = await db
    .collection("reports")
    .where("postId", "==", "policy-post")
    .get();
  assert.equal(reports.size, 1);
  await assert.rejects(api.listReports.run(request("policy-member")));
  const listed = await api.listReports.run(request("policy-owner", {}, true));
  assert.ok(listed.reports.some((report) => report.postId === "policy-post"));
  await assert.rejects(
    api.resolveReport.run(request("policy-member", { id: reports.docs[0].id })),
  );
  await api.resolveReport.run(
    request("policy-owner", { id: reports.docs[0].id }, true),
  );
  assert.equal((await reports.docs[0].ref.get()).data().status, "resolved");
});
test("blocking prevents new participation but allows cancellation and unblocking", async () => {
  await api.blockUser.run(
    request("policy-member", { userId: "policy-owner", blocked: true }),
  );
  await assert.rejects(
    api.participate.run(
      request("policy-member", { id: "policy-post", joining: true }),
    ),
  );
  await api.participate.run(
    request("policy-member", { id: "policy-post", joining: false }),
  );
  await api.blockUser.run(
    request("policy-member", { userId: "policy-owner", blocked: false }),
  );
  await api.participate.run(
    request("policy-member", { id: "policy-post", joining: true }),
  );
  assert.deepEqual(
    (await db.doc("posts/policy-post").get()).data().participantIds,
    ["policy-member"],
  );
  await assert.rejects(
    api.blockUser.run(
      request("policy-outsider", { userId: "policy-owner", blocked: true }),
    ),
  );
});
test("account deletion transfers ownership, removes solo groups and all personal records", async () => {
  await db.doc("groups/policy-solo").set({
    name: "Solo",
    ownerId: "policy-owner",
    members: ["policy-owner"],
    inviteCode: "solo-code",
  });
  await db.doc("invites/solo-code").set({ groupId: "policy-solo" });
  await db.doc("users/policy-owner/devices/test").set({ token: "test" });
  await db
    .doc("users/policy-member/feed/policy-post")
    .set({ id: "policy-post", authorId: "policy-owner" });
  await db
    .doc("users/policy-member/notifications/post-copy")
    .set({ postId: "policy-post", body: "Lunch" });
  await api.blockUser.run(
    request("policy-member", { userId: "policy-owner", blocked: true }),
  );
  await assert.rejects(
    api.deleteAccount.run({
      ...request("policy-owner"),
      auth: { uid: "policy-owner", token: { auth_time: 1 } },
    }),
  );
  await api.deleteAccount.run(request("policy-owner"));
  const group = (await db.doc("groups/policy-group").get()).data();
  assert.equal(group.ownerId, "policy-member");
  assert.deepEqual(group.members, ["policy-member"]);
  for (const path of [
    "groups/policy-solo",
    "invites/solo-code",
    "posts/policy-post",
    "users/policy-owner",
    "users/policy-member/feed/policy-post",
    "users/policy-member/notifications/post-copy",
    "users/policy-member/blocks/policy-owner",
  ]) {
    assert.equal((await db.doc(path).get()).exists, false, path);
  }
  assert.equal(
    (
      await db
        .collection("reports")
        .where("targetUserId", "==", "policy-owner")
        .get()
    ).empty,
    true,
  );
  await assert.rejects(getAuth().getUser("policy-owner"));
  await assert.rejects(
    api.createGroup.run(request("policy-owner", { name: "cannot return" })),
  );
});
