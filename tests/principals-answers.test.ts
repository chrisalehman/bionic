// What becomes of a reply the principal typed to a question that waits: it is recorded once, for what was put to them and nothing else, and
// a reply that is refused is not used up. Each case reads the record of a run that stands on the disk.
import "./preload.ts";
import { expect, test } from "bun:test";
import { readFileSync } from "node:fs";
import { copyKept } from "../payload/ts/operations/approved-documents.ts";
import type { Called } from "../payload/ts/operations/caller.ts";
import { askEarly } from "../payload/ts/operations/early-approvals.ts";
import { noAsker } from "../payload/ts/operations/opinions.ts";
import { recordTypedAnswer } from "../payload/ts/operations/principals-answers.ts";
import { digestOfCommit, putToPrincipal, questionOfApproval } from "../payload/ts/operations/put-to-principal.ts";
import { openRunOf, runOf } from "../payload/ts/operations/runs.ts";
import { clock } from "../payload/ts/system/clock.ts";
import { idOf } from "./formats/samples.ts";
import { storeOf, type World } from "./start/planted.ts";
import { at } from "./support/rule-cases.ts";
import { committed, digestAt, keepInRun, planAt, put, runEntriesOf, RUN } from "./support/run-on-disk.ts";
import { fileAt, headOf, REQUIREMENTS, requirementsAt, runToApprove, SESSION } from "./support/run-to-approve.ts";

const LIMIT = 30_000;
const session = idOf("session", SESSION);
/** A question of this approval waits, and the principal typed this. */
async function typing(where: World, of: string, digest: Parameters<typeof putToPrincipal>[0]["digest"], call = "toolu_put") {
  const store = await storeOf(where);
  const by = { clock, store, over: new AbortController().signal, session };
  const called: Pick<Called, "call" | "caller"> = { call: idOf("tool-call", call), caller: { session, agent: null, run: idOf("run", RUN) } };
  const asked = await putToPrincipal({ question: questionOfApproval(of), about: { is: "approval", approval: of, changes: null }, words: of, digest, replies: [`approve ${of}`], sentence: "May it?", replyLine: "Reply." }, idOf("run", RUN), { ...by, ...called });
  expect(asked.ok).toBe(true);
  keepInRun(where, at(2), [{ kind: "reply-shown", reply: idOf("reply", call) }]);
  return {
    store,
    type: async (answer = `approve ${of}`, said = answer) => {
      const run = await runOf(idOf("run", RUN), store);
      if (run === null) throw new Error("no run");
      return recordTypedAnswer(run, { fits: "waiting-reply", reply: idOf("reply", call), said, answer }, by);
    },
  };
}
const addedIn = (where: World) => runEntriesOf(where).slice(4);

test("a typed yes is recorded with the document it is of and what was typed, its text is kept, and its question is closed", async () => {
  const where = runToApprove();
  const digest = digestAt(requirementsAt(where));
  const { type, store } = await typing(where, "step1", digest);
  expect(await type("approve step1", "Approve step1.")).toMatchObject({ is: "recorded", of: "step1", says: [{ message: "approval-was-given", facts: { of: "step1", commit: headOf(where), amends: false } }] });
  const direction = { how: "waiting-reply", reply: idOf("reply", "toolu_put"), said: "Approve step1." } as const;
  expect(addedIn(where)).toEqual([
    { kind: "approval-given", of: "step1", documents: [digest], commit: headOf(where), early: false, number: null, direction },
    { kind: "open-question-closed", question: questionOfApproval("step1"), how: "answered", reason: null, direction },
  ]);
  const kept = await copyKept(digest, store);
  expect(kept.ok && kept.value !== null && new TextDecoder().decode(kept.value)).toBe(REQUIREMENTS);
}, LIMIT);

test("the same reply counts once: where the approval stands it is told so, and where it was taken back since it gives it no second time", async () => {
  const where = runToApprove();
  const { type } = await typing(where, "step1", digestAt(requirementsAt(where)));
  expect((await type()).is).toBe("recorded");
  const held = addedIn(where).length;
  expect(await type()).toMatchObject({ is: "recorded", says: [{ rule: "approval-stands-already" }] });
  expect(addedIn(where)).toHaveLength(held);
  keepInRun(where, at(3), [{ kind: "approval-withdrawn", of: "step1", early: false, direction: { how: "permission-prompt", call: idOf("tool-call", "toolu_undo") } }]);
  const { type: again } = await typing(where, "step1", digestAt(requirementsAt(where)), "toolu_again");
  expect(await type()).toMatchObject({ is: "used-already", of: "step1" });
  expect((await again()).is).toBe("recorded");
}, LIMIT);

test("a yes to a page that changed since it was put is refused and not used up: once the page is as it was, the same reply counts", async () => {
  const where = runToApprove();
  const { type } = await typing(where, "step1", digestAt(requirementsAt(where)));
  put(requirementsAt(where), `${REQUIREMENTS}More.\n`);
  expect(await type()).toMatchObject({ is: "refused", of: "step1", says: [{ rule: "approval-is-of-what-was-put", facts: { of: "step1" } }] });
  expect(addedIn(where)).toEqual([]);
  put(requirementsAt(where), REQUIREMENTS);
  expect((await type()).is).toBe("recorded");
  expect(addedIn(where).map(({ kind }) => kind)).toEqual(["approval-given", "open-question-closed"]);
}, LIMIT);

test("of two that record one reply at the same moment one does", async () => {
  const where = runToApprove();
  const { type } = await typing(where, "step1", digestAt(requirementsAt(where)));
  const came = await Promise.all([type(), type(), type()]);
  expect(came.map(({ is }) => is).toSorted()).toEqual(["recorded", "used-already", "used-already"]);
  expect(addedIn(where).filter(({ kind }) => kind === "approval-given")).toHaveLength(1);
}, LIMIT);

test("a release is approved at the commit it was put for, also where the work went on since, and not without a question for it", async () => {
  const where = runToApprove();
  const head = headOf(where);
  const { type } = await typing(where, "release", digestOfCommit(head));
  const later = committed(where.project, { "guide.md": "dig\n" });
  expect(String(head)).not.toBe(later);
  expect((await type()).is).toBe("recorded");
  expect(addedIn(where)[0]).toMatchObject({ kind: "approval-given", of: "release", documents: [], commit: head });
  const other = runToApprove();
  const { type: unasked } = await typing(other, "step1", digestAt(fileAt.step1(other)));
  expect(await unasked("approve release")).toMatchObject({ is: "refused", of: "release", says: [{ rule: "approval-answers-a-request" }] });
}, LIMIT);

/** A yes in advance to these names is asked for, and the principal typed it. */
async function typingEarly(where: World, ...names: readonly string[]) {
  const store = await storeOf(where);
  const by = { clock, store, over: new AbortController().signal };
  const run = async () => {
    const open = await openRunOf({ caller: { session, agent: null, run: idOf("run", RUN) }, store });
    if (!open.ok) throw new Error("no run");
    return open.value;
  };
  const asked = await askEarly(names, await run(), { ...by, call: idOf("tool-call", "toolu_early"), caller: { session, agent: null, run: idOf("run", RUN) }, opened: [], folder: where.project, asked: null, direction: null, ask: noAsker });
  expect(asked.did).toBe(true);
  keepInRun(where, at(2), [{ kind: "reply-shown", reply: idOf("reply", "toolu_early") }]);
  const said = `approve early ${names.join(", ")}`;
  return async () => recordTypedAnswer((await run()).run, { fits: "waiting-reply", reply: idOf("reply", "toolu_early"), said, answer: said }, { ...by, session });
}
const EARLY = ["| T1 | 4 | build | Dig the pond | approval:deploy-db | 30 | REQ-1 | src/pond.ts | - |", "| T2 | 8 | doc | Write of it | approval:deploy-window | 20 | REQ-1 | guide.md | - |"];

test("a typed yes in advance gives each name once, by the reply alone: typed again, or by two at one moment, it gives nothing more", async () => {
  const where = runToApprove([], { tasks: EARLY });
  const type = await typingEarly(where, "deploy-db", "deploy-window");
  const came = await Promise.all([type(), type()]);
  expect(came.map(({ is }) => is).toSorted()).toEqual(["recorded", "used-already"]);
  expect(came.find(({ is }) => is === "recorded")).toMatchObject({
    of: "deploy-db, deploy-window",
    says: [{ message: "early-approval-was-given", facts: { number: 1, of: "deploy-db", tasks: ["T1"] } }, { message: "early-approval-was-given", facts: { number: 2, of: "deploy-window", tasks: ["T2"] } }],
  });
  expect((await type()).is).toBe("used-already");
  const direction = { how: "waiting-reply", reply: idOf("reply", "toolu_early"), said: "approve early deploy-db, deploy-window" };
  expect(addedIn(where)).toMatchObject([
    { kind: "approval-given", of: "deploy-db", early: true, number: "standing-1", direction }, { kind: "approval-given", of: "deploy-window", early: true, number: "standing-2", direction },
    { kind: "open-question-closed", how: "answered", direction },
  ]);
}, LIMIT);

test("a typed yes in advance to a task that changed since is refused and not used up", async () => {
  const where = runToApprove([], { tasks: EARLY });
  const type = await typingEarly(where, "deploy-db");
  const plan = readFileSync(planAt(where), "utf8");
  put(planAt(where), plan.replace("Dig the pond |", "Dig two ponds |"));
  expect(await type()).toMatchObject({ is: "refused", of: "deploy-db", says: [{ rule: "approval-is-of-what-was-put" }] });
  expect(addedIn(where)).toEqual([]);
  put(planAt(where), plan);
  expect((await type()).is).toBe("recorded");
}, LIMIT);
