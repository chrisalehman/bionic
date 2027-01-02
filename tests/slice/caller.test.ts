// Who calls a tool is what the event before the call wrote, in one file under the call's id, and nothing else says it: no argument, and
// not the core's environment. A tool takes that file up once, before it does anything.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { chmodSync, existsSync, mkdirSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { OWN_TOOL } from "../../payload/ts/claude-code/events-in.ts";
import { consult } from "../../payload/ts/core/consult.ts";
import { type Id, parseId } from "../../payload/ts/core/ids.ts";
import { haltStandsToBeEnded } from "../../payload/ts/domain/run/rules.ts";
import { lastStepIsTheCloseOuts } from "../../payload/ts/domain/steps/condition-rules.ts";
import { directionFoundIn } from "../../payload/ts/domain/steps/direction.ts";
import { toolCallClaim } from "../../payload/ts/formats/claims/tool-call-claim.ts";
import { claimName } from "../../payload/ts/formats/change.ts";
import { type OneUseFormat, pathOf, read, write } from "../../payload/ts/formats/format.ts";
import { toolCall, type ToolCallFile } from "../../payload/ts/formats/records/tool-call.ts";
import { wordingOfMessage } from "../../payload/ts/messages/message.ts";
import { wordingOfRule } from "../../payload/ts/messages/rule.ts";
import { apply } from "../../payload/ts/operations/apply.ts";
import { did, directed, not, openedIn, takeCaller } from "../../payload/ts/operations/caller.ts";
import { clock } from "../../payload/ts/system/clock.ts";
import { ownIdentity } from "../../payload/ts/system/processes.ts";
import { deadlineIn } from "../../payload/ts/system/signals.ts";
import { readKept } from "../../payload/ts/system/store.ts";
import { worded } from "../../payload/ts/tool-calls/answering.ts";
import type { ClaudeCode, Result } from "../stub/claude-code.ts";
import { valueOf } from "../support/value-of.ts";
import { session, SHIPPED, storeOf, type World, world } from "../start/planted.ts";

const TOOL = "setup_version";
const VERSION = `${OWN_TOOL}${TOOL}`;
const SESSION = "5f6c0d9e-1111-4222-8333-444455556666";
const callId = (id: string): Id<"tool-call"> => valueOf(parseId("tool-call", id));

/** What the store holds under a call's id, and null where there is no such file. */
async function kept<T>(one: World, format: OneUseFormat<T, "tool-call">, id: string): Promise<T | null> {
  const found = valueOf(read(format, await readKept(pathOf((await storeOf(one)).protected, format.place, { "tool-call": callId(id) }))));
  return found.found ? found.value : null;
}
const isTaken = async (one: World, id: string): Promise<boolean> => (await kept(one, toolCallClaim, id)) !== null;
const callFile = ({ git }: World, id: string): string => join(git, "bionic-3/calls", id, "call.json");
function leave(one: World, id: string, content: string): void {
  mkdirSync(dirname(callFile(one, id)), { recursive: true });
  writeFileSync(callFile(one, id), content);
}
/** The event before a call of the tool, without the call. */
const announce = (claude: ClaudeCode, id: string) => claude.happened("PreToolUse", VERSION, { tool_input: {}, tool_use_id: id });

const WHY = ["not-told-of", "unread", "of-another-tool", "refused-before", "used-already"] as const;
/** What became of a call: it was served, or the rule's reason for which it was not, or else what was said. */
function came({ text, failed }: Result): string {
  if (!failed) return text.includes("This session runs it") ? "served" : text;
  return WHY.find((because) => text === wordingOfRule({ rule: "no-tool-without-caller", facts: { tool: TOOL, because, fault: "" } })) ?? text;
}

describe("CALLER", () => {
  test("the event before a call keeps the caller under the call's id, and the tool takes that file up", async () => {
    const one = world();
    await using claude = session(SHIPPED, { session: SESSION, coreSession: "another-session" }, one);
    const from = clock.now();
    const { id, result } = await claude.call(VERSION, {});
    expect(came(result)).toBe("served");
    const [left, taken] = [await kept(one, toolCall, id), await kept(one, toolCallClaim, id)];
    expect<unknown>(left).toMatchObject({ session: SESSION, agent: null, run: null, tool: TOOL, answer: { is: "no-objection" } });
    expect<unknown>(taken).toEqual({ at: taken?.at, core: left?.core, session: SESSION });
    for (const at of [left?.at ?? "", taken?.at ?? ""]) expect([at >= from, at <= clock.now()]).toEqual([true, true]);
    expect(left?.core.pid).not.toBe(process.pid);
  });

  test("an agent's call is kept as the agent's, by its id and its type", async () => {
    const one = world();
    await using claude = session(SHIPPED, { session: SESSION }, one);
    await claude.happened("PreToolUse", VERSION, { tool_input: {}, tool_use_id: "toolu_agent", agent_id: "a7f3c21", agent_type: "bionic:researcher" });
    expect(came(await claude.send(TOOL, {}, "toolu_agent"))).toBe("served");
    expect<unknown>(await kept(one, toolCall, "toolu_agent")).toMatchObject({ session: SESSION, agent: { id: "a7f3c21", type: "bionic:researcher" }, tool: TOOL });
  });

  test("a call that no event came before is refused, with an id and without one, and leaves nothing", async () => {
    const one = world();
    await using claude = session(SHIPPED, {}, one);
    for (const id of ["toolu_alone", null]) expect([id, came(await claude.send(TOOL, {}, id))]).toEqual([id, "not-told-of"]);
    expect(existsSync(join(one.git, "bionic-3/calls"))).toBe(false);
  });

  test("a file is taken up once: a second call under its id is refused, and of many at once one is served", async () => {
    const one = world();
    await using claude = session(SHIPPED, {}, one);
    await announce(claude, "toolu_twice");
    expect(came(await claude.send(TOOL, {}, "toolu_twice"))).toBe("served");
    expect(came(await claude.send(TOOL, {}, "toolu_twice"))).toBe("used-already");

    await announce(claude, "toolu_many");
    const all = await Promise.all(Array.from({ length: 12 }, () => claude.send(TOOL, {}, "toolu_many")));
    expect(all.map(came).sort()).toEqual(["served", ...Array.from({ length: 11 }, () => "used-already")]);
  });

  test("the caller is known also to a core that was started between the event and the call", async () => {
    const one = world();
    await using claude = session(SHIPPED, {}, one);
    await announce(claude, "toolu_between");
    await claude.endCore();
    expect(came(await claude.send(TOOL, {}, "toolu_between"))).toBe("served");
    const [left, taken] = [await kept(one, toolCall, "toolu_between"), await kept(one, toolCallClaim, "toolu_between")];
    expect(left?.core.pid).not.toBe(taken?.core.pid);
  });

  test("a tool is handed what the event kept: the call's id, its folder, who calls, and what the principal was asked, which the call's coming answers", async () => {
    const one = world();
    await using claude = session(SHIPPED, { session: SESSION }, one);
    const working = { store: await storeOf(one), clock, over: new AbortController().signal };
    await claude.happened("PreToolUse", VERSION, { tool_input: {}, tool_use_id: "toolu_plain", cwd: join(one.project, "docs") });
    const caller = { session: valueOf(parseId("session", SESSION)), agent: null, run: null };
    const plain = { call: callId("toolu_plain"), folder: join(one.project, "docs"), caller, asked: null, direction: null };
    expect<unknown>(await takeCaller(callId("toolu_plain"), TOOL, working)).toEqual({ ok: true, value: plain });
    const model = await kept(one, toolCall, "toolu_plain");
    if (model === null) throw new Error("the event left no file");
    const asked = { question: "May it?", moves: { run: valueOf(parseId("run", "wave-1")), from: valueOf(parseId("session", "another")) } };
    leave(one, "toolu_put", write(toolCall, { ...model, answer: { is: "question", ...asked } }));
    expect<unknown>(await takeCaller(callId("toolu_put"), TOOL, working)).toEqual({ ok: true, value: { ...plain, call: callId("toolu_put"), asked, direction: { how: "permission-prompt", call: callId("toolu_put") } } });
  });

  test("a tool answers in several sentences, its own, its rules' and those of what a pass found, in the order it gave them, and never in none", () => {
    const [refusal, told, message] = [
      { rule: "halt-stands-to-be-ended", says: "refuse", facts: { run: "wave-1" } },
      { rule: "handoff-resumes-nothing", says: "tell", facts: { file: "/a.md", why: "no-run", run: "" } },
      { message: "setup-version", facts: { version: "3.0.0", folder: "/plugin" } },
    ] as const;
    expect(worded({ did: false, says: [refusal, message] })).toEqual({ failed: true, says: [wordingOfRule(refusal), wordingOfMessage(message)] });
    expect(worded({ did: true, says: [message, told] })).toEqual({ failed: false, says: [wordingOfMessage(message), wordingOfRule(told)] });
    const found = { message: "late-answer-is-told", facts: { event: "before-shell-command", times: 1 } } as const;
    expect(worded({ did: true, says: [message, { found }, message, told] }).says).toEqual([wordingOfMessage(message), wordingOfRule({ rule: found.message, facts: found.facts }), wordingOfMessage(message), wordingOfRule(told)]);
    expect(() => worded({ did: true, says: [] })).toThrow("a tool answered nothing");
  });

  test("what the principal let through of a call is handed to each list of rules for the rules it holds, and opens those refusals alone", () => {
    const rules = [lastStepIsTheCloseOuts] as const;
    const said = consult(rules, { step: 9, before: "next-step" }, [], "never");
    expect(said).toHaveLength(1);
    const elsewhere = { rule: "halt-stands-to-be-ended", says: "refuse", facts: { run: "payments" } } as const;
    const called = { opened: [elsewhere, ...said] };
    expect(openedIn(rules, called)).toEqual(said);
    expect(openedIn([haltStandsToBeEnded] as const, called)).toEqual([elsewhere]);
    expect(consult(rules, { step: 9, before: "next-step" }, openedIn(rules, called), "never")).toEqual([]);
    expect(consult(rules, { step: 9, before: "next-step" }, openedIn(rules, { opened: [elsewhere] }), "never")).toEqual(said);
  });

  test("a file that is of another tool, holds a refusal or cannot be read serves no call, and is not taken up", async () => {
    const one = world();
    await using claude = session(SHIPPED, {}, one);
    await announce(claude, "toolu_model");
    const model = await kept(one, toolCall, "toolu_model");
    if (model === null) throw new Error("the event left no file");
    const sound = (more: Partial<ToolCallFile>): string => write(toolCall, { ...model, ...more });
    const files: readonly (readonly [string, string, string])[] = [
      ["toolu_other", sound({ tool: "task_land" }), "of-another-tool"],
      ["toolu_refusal", sound({ answer: { is: "refusal", rules: ["a-rule"] } }), "refused-before"],
      ["toolu_damaged", sound({}).slice(0, -9), "unread"],
      ["toolu_empty", "", "unread"],
      ["toolu_newer", sound({}).replace('"version": 1', '"version": 2').replace('"version":1', '"version":2'), "unread"],
    ];
    for (const [id, content, why] of files) {
      leave(one, id, content);
      expect([id, came(await claude.send(TOOL, {}, id)), await isTaken(one, id)]).toEqual([id, why, false]);
    }
    // The same file as it was left serves, as does one that holds the principal's question, to which the call's coming is their yes.
    for (const [id, content] of [["toolu_sound", sound({})], ["toolu_asked", sound({ answer: { is: "question", question: "May it?", moves: null } })]] as const) {
      leave(one, id, content);
      expect([id, came(await claude.send(TOOL, {}, id)), await isTaken(one, id)]).toEqual([id, "served", true]);
    }
  });

  test("where the caller cannot be kept the event refuses, and the call does not come", async () => {
    const one = world();
    await using claude = session(SHIPPED, {}, one);
    await claude.tools();
    writeFileSync(join(one.git, "bionic-3/calls"), "");
    const { ran, before, result } = await claude.call(VERSION, {});
    expect([ran, before.decision, before.reasons.length, result.failed]).toEqual([false, "refused", 1, true]);
    expect(before.reasons[0]).toStartWith(`bionic: ${TOOL} did nothing, because who calls it could not be kept (not-a-folder, at ${join(one.git, "bionic-3/calls")})`);
  });

  test("what a tool did and what it did not do are told apart, and an answer without a word is the tool's fault", () => {
    const said = { message: "tool-not-built", facts: { tool: TOOL } } as const;
    const says = [wordingOfMessage(said)];
    expect([worded(did(said)), worded(not(said))]).toEqual([{ says, failed: false }, { says, failed: true }]);
    for (const answer of [did(), not()]) expect(() => worded(answer)).toThrow("a tool answered nothing");
  });

  test("what stands under the principal's name has their yes to this very call, and a call with none stops before it is recorded", () => {
    const direction = directionFoundIn({ how: "permission-prompt", call: callId("toolu_asked"), answer: { is: "question", question: "May it?", moves: null } });
    expect(directed({ direction })).toMatchObject({ how: "permission-prompt", call: "toolu_asked" });
    expect(() => directed({ direction: null })).toThrow("under the principal's name and they were not asked");
  });

  test("an id whose caller was kept already is refused at the event, and the first caller stands", async () => {
    const one = world();
    await using claude = session(SHIPPED, { session: SESSION }, one);
    expect((await announce(claude, "toolu_again")).decision).toBe("none");
    const again = await claude.happened("PreToolUse", VERSION, { tool_input: {}, tool_use_id: "toolu_again", agent_id: "a7f3c21", agent_type: "x" });
    expect([again.decision, came({ text: again.reasons.join(), failed: true })]).toEqual(["refused", "used-already"]);
    expect<unknown>(await kept(one, toolCall, "toolu_again")).toMatchObject({ agent: null });
  });

  test("where the file cannot be taken up the tool does nothing", async () => {
    const one = world();
    await using claude = session(SHIPPED, {}, one);
    await announce(claude, "toolu_shut");
    chmodSync(dirname(callFile(one, "toolu_shut")), 0o500);
    const { text, failed } = await claude.send(TOOL, {}, "toolu_shut");
    expect([failed, text]).toEqual([true, `bionic: ${TOOL} did nothing, because who calls it could not be kept (EACCES, at ${join(dirname(callFile(one, "toolu_shut")), "taken.json")}). Mend that, or tell the user of it, and call it again.`]);
  });

  test("once the answer is no longer wanted nothing more is kept, and before that the same change is", async () => {
    const one = world();
    const store = await storeOf(one);
    const core = valueOf(await ownIdentity(deadlineIn(5000)));
    const stop = new AbortController();
    const change = (id: string) => claimName(toolCallClaim, { "tool-call": callId(id) }, { at: clock.now(), core, session: valueOf(parseId("session", SESSION)) });
    expect(await apply(change("toolu_wanted"), { store, clock, over: stop.signal })).toEqual({ gave: "done" });
    stop.abort();
    expect(await apply(change("toolu_unwanted"), { store, clock, over: stop.signal })).toMatchObject({ gave: "failed" });
    expect([await isTaken(one, "toolu_wanted"), await isTaken(one, "toolu_unwanted")]).toEqual([true, false]);
  });
});
