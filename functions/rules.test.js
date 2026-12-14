const { test, before, after } = require("node:test");
const {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
} = require("@firebase/rules-unit-testing");
const {
  doc,
  setDoc,
  getDoc,
  collection,
  query,
  where,
  getDocs,
  updateDoc,
} = require("firebase/firestore");
const fs = require("node:fs");
let env;
before(async () => {
  env = await initializeTestEnvironment({
    projectId: "demo-himite",
    firestore: {
      host: "127.0.0.1",
      port: 8080,
      rules: fs.readFileSync("../firestore.rules", "utf8"),
    },
  });
  await env.withSecurityRulesDisabled(async (c) => {
    await setDoc(doc(c.firestore(), "groups/g"), {
      members: ["alice"],
      ownerId: "alice",
    });
    await setDoc(doc(c.firestore(), "posts/p"), {
      groupId: "g",
      title: "private",
    });
  });
});
after(async () => {
  await env?.cleanup();
});
test("members can read their group and posts", async () => {
  const db = env.authenticatedContext("alice").firestore();
  await assertSucceeds(getDoc(doc(db, "posts/p")));
  await assertSucceeds(
    getDocs(query(collection(db, "posts"), where("groupId", "==", "g"))),
  );
});
test("outsiders and anonymous users cannot read posts", async () => {
  await assertFails(
    getDoc(doc(env.authenticatedContext("bob").firestore(), "posts/p")),
  );
  await assertFails(
    getDoc(doc(env.unauthenticatedContext().firestore(), "posts/p")),
  );
});
test("client cannot change capacity, memberships or invite codes", async () => {
  const db = env.authenticatedContext("alice").firestore();
  await assertFails(setDoc(doc(db, "posts/p"), { number: 100 }));
  await assertFails(setDoc(doc(db, "groups/g"), { members: ["bob"] }));
  await assertFails(getDoc(doc(db, "invites/secret")));
});
test("device tokens are scoped to the signed-in user", async () => {
  const db = env.authenticatedContext("alice").firestore();
  await assertSucceeds(
    setDoc(doc(db, "users/alice/devices/device"), { token: "test" }),
  );
  await assertFails(
    setDoc(doc(db, "users/bob/devices/device"), { token: "test" }),
  );
});
test("clients cannot forge reports or grant themselves moderation access", async () => {
  const alice = env.authenticatedContext("alice").firestore();
  await assertFails(
    setDoc(doc(alice, "reports/forged"), { reporterId: "bob", reason: "fake" }),
  );
  await assertFails(getDocs(collection(alice, "reports")));
  await assertFails(setDoc(doc(alice, "users/alice"), { moderator: true }));
  await assertFails(
    setDoc(doc(alice, "users/alice/blocks/bob"), { userId: "bob" }),
  );
});
test("only the recipient can read a notice and change its read flag", async () => {
  await env.withSecurityRulesDisabled(async (c) => {
    await setDoc(doc(c.firestore(), "users/alice/notifications/notice"), {
      title: "募集変更",
      body: "ランチ",
      read: false,
    });
  });
  const alice = env.authenticatedContext("alice").firestore();
  const bob = env.authenticatedContext("bob").firestore();
  const path = "users/alice/notifications/notice";
  await assertSucceeds(getDoc(doc(alice, path)));
  await assertSucceeds(updateDoc(doc(alice, path), { read: true }));
  await assertFails(updateDoc(doc(alice, path), { title: "改変" }));
  await assertFails(getDoc(doc(bob, path)));
  await assertFails(updateDoc(doc(bob, path), { read: true }));
});
