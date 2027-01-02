// A question that a tool puts to the principal: what its run's record then holds, and what the tool prints of it.
import "./preload.ts";
import { expect, test } from "bun:test";
import { digestOfValue } from "../payload/ts/core/text/digest.ts";
import { replyIsShown } from "../payload/ts/domain/steps/decision-rules.ts";
import { wordingOfMessage } from "../payload/ts/messages/message.ts";
import { digestOfCommit, putToPrincipal, questionOfApproval, type ToPut } from "../payload/ts/operations/put-to-principal.ts";
import { runOf } from "../payload/ts/operations/runs.ts";
import { clock } from "../payload/ts/system/clock.ts";
import { idOf } from "./formats/samples.ts";
import { storeOf, world } from "./start/planted.ts";
import { directedBy, keepRun } from "./support/recorded-run.ts";
import { keepLines, lineOf, SESSION } from "./support/recorded-session.ts";
import { at } from "./support/rule-cases.ts";

const RUN = idOf("run", "payments");
const FIRST: ToPut = {
  question: questionOfApproval("release"), about: { is: "approval", approval: "release", changes: null }, words: "May it go out?", digest: digestOfCommit(idOf("commit", "a".repeat(40))),
  replies: ["approve release"], sentence: "May it go out?\n\n- Tests: **passed**", replyLine: "Reply **approve release**, or say what to change.",
};

async function put(one: ToPut, call: string, turn: number | null) {
  const where = world();
  keepRun(where, RUN, { at: at(0), entries: [directedBy(SESSION)] });
  if (turn !== null) keepLines(where, [lineOf(at(0), { kind: "turn-started", turn })]);
  const store = await storeOf(where);
  const called = { clock, store, over: new AbortController().signal, call: idOf("tool-call", call), caller: { session: idOf("session", SESSION), agent: null, run: RUN } };
  const told = await putToPrincipal(one, RUN, called);
  return { told, called, state: async () => { const state = await runOf(RUN, store); if (state === null) throw new Error("no run"); return state; } };
}

test("the record holds the question and the reply that is waited for, and its two texts are those the tool prints, each whole", async () => {
  const { told, state } = await put(FIRST, "toolu_1", 4);
  if (!told.ok) throw new Error(told.error);
  const printed: readonly string[] = told.value.map((one) => ("message" in one ? wordingOfMessage(one) : ""));
  const run = await state();
  expect(run.questions.map(({ question, about, words }) => [String(question), about, words])).toEqual([["approval-release", FIRST.about, FIRST.words]]);
  const [waiting] = [...run.replies.values()];
  expect(waiting).toMatchObject({ reply: "toolu_1", session: SESSION, turn: 4, digest: FIRST.digest, replies: FIRST.replies, sentence: FIRST.sentence, replyLine: FIRST.replyLine, shown: false, used: null });
  expect(printed.slice(1)).toEqual([FIRST.sentence, FIRST.replyLine]);
  const message = `Here is how it stands.\n\n${printed.slice(1).join("\n\n")}`;
  expect([message, `${message} Please.`].map((lastMessage) => replyIsShown.decide({ lastMessage, sentence: FIRST.sentence, replyLine: FIRST.replyLine }))).toEqual([true, false]);
});

test("a question put again is still one question, and each time it was put has a reply of its own", async () => {
  const { called, state } = await put(FIRST, "toolu_1", null);
  const again = await putToPrincipal({ ...FIRST, digest: digestOfValue("another") }, RUN, { ...called, call: idOf("tool-call", "toolu_2") });
  expect(again.ok).toBe(true);
  const run = await state();
  expect(run.questions).toHaveLength(1);
  expect([...run.replies.values()].map(({ reply, turn }) => [String(reply), turn])).toEqual([["toolu_1", 0], ["toolu_2", 0]]);
});

test("where the record cannot be added to, it says why and nothing is to be shown", async () => {
  const { called } = await put(FIRST, "toolu_1", 1);
  const gone = new AbortController();
  gone.abort();
  expect(await putToPrincipal(FIRST, RUN, { ...called, over: gone.signal })).toEqual({ ok: false, error: "no longer wanted" });
});

test("the question of an approval is known by its name, and two names no id admits are two questions still", () => {
  const names = ["deploy", "deploy.db", "deploy-db", "deploy_db", "x".repeat(200)];
  expect(new Set(names.map(questionOfApproval)).size).toBe(names.length);
  expect(String(questionOfApproval("deploy"))).toBe("approval-deploy");
});
