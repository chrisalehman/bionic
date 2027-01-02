// The tool that asks for an override, from end to end: what was refused is shown to the principal, their yes lets that very action through
// once, and nothing else. Each call goes through the stub to the plugin as it ships.
import "../preload.ts";
import { expect, test } from "bun:test";
import { readFileSync } from "node:fs";
import { shortNameOf } from "../../payload/ts/domain/permissions/override.ts";
import { read } from "../../payload/ts/formats/format.ts";
import { type SessionEntry, sessionRecord } from "../../payload/ts/formats/records/session-record.ts";
import { idOf } from "../formats/samples.ts";
import type { World } from "../start/planted.ts";
import type { ClaudeCode } from "../stub/claude-code.ts";
import { keepLines, keptAt, lineOf } from "../support/recorded-session.ts";
import { at } from "../support/rule-cases.ts";
import { committed, planAt, put, RUN } from "../support/run-on-disk.ts";
import { DESIGN, designAt, headOf, planText, REQUIREMENTS, requirementsAt, runToApprove, SESSION } from "../support/run-to-approve.ts";
import type { Arguments } from "../support/sample-calls.ts";
import { type Answer, answer, answerOf, call, done, entriesIn, expectOnlyTheOrchestrator, message, ruled } from "../support/tool-answers.ts";
import { inSession, twoRuns } from "../support/two-runs.ts";
import { valueOf } from "../support/value-of.ts";

const LIMIT = 60_000;
type Kept = SessionEntry["entry"];
const session = (where: World): ClaudeCode => inSession(where, SESSION);
const keptIn = (where: World): readonly Kept[] =>
  valueOf(read(sessionRecord, { ok: true, value: new Uint8Array(readFileSync(keptAt(where, sessionRecord.place, { session: SESSION }))) })).entries.map(({ entry }) => entry);
const keyIn = (words: string): string => /override_request, key (\S+)\.(?:\n|$)/.exec(words)?.[1] ?? "no key";
const given = (where: World) => entriesIn(where, RUN, "override-given");
const wasGiven = (where: World): Answer => done(message("override-was-given", { commit: headOf(where) }));
const unshown = (name: string): string => ruled("no-override-of-what-cannot-be-shown", { name, because: "not-shown" });

/** A run whose requirements have a fault, so that they are refused when they are to be put to the principal. */
function withAFault(): World {
  const where = runToApprove();
  put(requirementsAt(where), REQUIREMENTS.replace("provenance: asked by the owner\n", ""));
  return where;
}
const ask = (claude: ClaudeCode): Promise<Answer> => answer(claude, "approval_request", { name: "step1" });
const request = (claude: ClaudeCode, key: string, answers: "person-yes" | "person-no" = "person-yes") => call(claude, "override_request", { key }, answers);

test("the principal is shown what was refused and why, and their yes lets that very call through once", async () => {
  const where = withAFault();
  await using claude = session(where);
  const [refused] = await ask(claude);
  const key = keyIn(refused);
  const no = await request(claude, key, "person-no");
  const [asked = ""] = no.before.reasons;
  expect([no.before.decision, no.ran, given(where)]).toEqual(["asked", false, []]);
  expect(["Let this through once?", "approval_request\nname: \"step1\"", ruled("requirement-says-where-it-comes-from", { requirements: ["REQ-1"] })].filter((one) => !no.before.reasons.join("\n").includes(one))).toEqual([]);
  expect(asked).not.toBe("");

  const yes = await request(claude, key);
  expect(answerOf(yes)).toEqual(wasGiven(where));
  const [entry] = given(where);
  expect([entry?.commit, entry?.direction, entry === undefined ? "" : shortNameOf(entry.key)]).toEqual([headOf(where), { how: "permission-prompt", call: idOf("tool-call", yes.id) }, key]);

  const [words, failed] = await ask(claude);
  expect([failed, words.includes("Reply **approve step1**, or say what to change.")]).toEqual([false, true]);
  expect(entriesIn(where, RUN, "reply-awaited")).toHaveLength(1);
  expect(keptIn(where).filter(({ kind }) => kind === "action-let-through")).toHaveLength(1);
  // It was used up, so the same call is refused as it was, with the same key.
  const [again, failedAgain] = await ask(claude);
  expect([failedAgain, keyIn(again)]).toEqual([true, key]);
  expect(entriesIn(where, RUN, "reply-awaited")).toHaveLength(1);
}, LIMIT);

test("a call that asks the principal is let through in its turn: with the yes to the refusal they are asked about the call itself", async () => {
  const where = runToApprove();
  await using claude = session(where);
  const refused = await call(claude, "approval_record", { name: "step1" });
  expect([refused.before.decision, refused.before.reasons]).toEqual(["refused", [ruled("approval-answers-a-request", { of: "step1" })]]);
  await request(claude, keyIn(refused.before.context.join("\n")));
  const [other, same] = [await call(claude, "approval_record", { name: "step2" }), await call(claude, "approval_record", { name: "step1" })];
  expect([other.before.decision, same.before.decision, answerOf(same)]).toEqual(["refused", "asked", done(message("approval-was-given", { of: "step1", commit: headOf(where), amends: false }))]);
  expect(entriesIn(where, RUN, "approval-given").map(({ of }) => of)).toEqual(["step1"]);
}, LIMIT);

test("a yes is for the call with every argument it had, and the same refusal of another call stands", async () => {
  const where = runToApprove();
  put(designAt(where), DESIGN.replace(" (D1; REQ-1)", ""));
  await using claude = session(where);
  const design = (more: Arguments = {}): Promise<Answer> => answer(claude, "approval_request", { name: "step2", ...more });
  const [[part], [whole]] = [await design(), await design({ whole: true })];
  const without = (words: string): string => words.replace(keyIn(words), "");
  expect([without(part), keyIn(part) === keyIn(whole)]).toEqual([without(whole), false]);
  await request(claude, keyIn(part));
  expect([(await design({ whole: true }))[1], (await design())[1], (await design())[1]]).toEqual([true, false, true]);
}, LIMIT);

test("a yes holds at the commit it was given at, and for the fault it was given for", async () => {
  const where = withAFault();
  await using claude = session(where);
  await request(claude, keyIn((await ask(claude))[0]));
  committed(where.project, { "guide.md": "dig\n" });
  expect((await ask(claude))[1]).toBe(true);
  expect(entriesIn(where, RUN, "reply-awaited")).toEqual([]);
}, LIMIT);

test("the same call to a core that was started again gives the same answer, and each yes lets one call through", async () => {
  const where = withAFault();
  const once = async <Found>(does: (claude: ClaudeCode) => Promise<Found>): Promise<Found> => { await using claude = session(where); return await does(claude); };
  const key = keyIn((await once(ask))[0]);
  const request_ = async (claude: ClaudeCode): Promise<Answer> => answerOf(await request(claude, key));
  expect([await once(request_), await once(request_)]).toEqual([wasGiven(where), wasGiven(where)]);
  expect([(await once(ask))[1], (await once(ask))[1], (await once(ask))[1]]).toEqual([false, false, true]);
}, LIMIT);

test("where nobody can show what was refused the principal is not asked, and neither is one where the working branch has no commit", async () => {
  const where = withAFault();
  keepLines(where, [lineOf(at(1), { kind: "refused", rules: ["document-is-sound-before-it-is-approved"], key: { rules: ["document-is-sound-before-it-is-approved"], action: { kind: "tool", digest: idOf("digest", "a".repeat(64)) }, facts: idOf("digest", "b".repeat(64)) }, action: null, said: [] })]);
  const last = keptIn(where).at(-1);
  const lost = last?.kind === "refused" && last.key !== null ? shortNameOf(last.key) : "";
  await using claude = session(where);
  for (const name of ["no-such-rule.000000000000", lost]) {
    const came = await request(claude, name);
    expect([came.before.decision, came.before.reasons, came.ran]).toEqual(["refused", [unshown(name)], false]);
  }
  const key = keyIn((await ask(claude))[0]);
  put(planAt(where), planText(headOf(where)).replace("working-branch: main", "working-branch: gone"));
  expect((await request(claude, key)).before.reasons).toEqual([ruled("no-override-of-what-cannot-be-shown", { name: key, because: "no-commit" })]);
  expect(given(where)).toEqual([]);
}, LIMIT);

test("another session and an agent may not", () => expectOnlyTheOrchestrator(twoRuns(), "override_request", { key: "a.0" }), LIMIT);
