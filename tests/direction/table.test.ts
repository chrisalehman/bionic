// What a tool records stands under the principal's name only where they were asked at the permission prompt of that very call. Each tool
// whose line says it can carry their direction is called in every form it has, with every argument and with those it needs alone.
import "../preload.ts";
import { afterAll, describe, expect, test } from "bun:test";
import { existsSync } from "node:fs";
import { OWN_TOOL } from "../../payload/ts/claude-code/events-in.ts";
import { maskPage } from "../../payload/ts/core/mask.ts";
import { shortNameOf } from "../../payload/ts/domain/permissions/override.ts";
import { toolCallClaim } from "../../payload/ts/formats/claims/tool-call-claim.ts";
import { wordingOfRule } from "../../payload/ts/messages/rule.ts";
import { takeCaller } from "../../payload/ts/operations/caller.ts";
import { clock } from "../../payload/ts/system/clock.ts";
import { formText } from "../../payload/ts/tool-calls/arguments.ts";
import { NOT_BUILT } from "../../payload/ts/tool-calls/handler.ts";
import { HANDLERS } from "../../payload/ts/tool-calls/handlers.ts";
import { TOOL_NAMES, type ToolName } from "../../payload/ts/tool-calls/table.ts";
import { idOf } from "../formats/samples.ts";
import { storeOf } from "../start/planted.ts";
import { keepLines, keptAt, lineOf as lineOfSession } from "../support/recorded-session.ts";
import { at } from "../support/rule-cases.ts";
import { committed } from "../support/run-on-disk.ts";
import { type Entry, keepInPayments, past, shows, withPlan } from "../support/run-with-criteria.ts";
import type { Arguments } from "../support/sample-calls.ts";
import { before, FORGED, inSession, left, madeIn, OF_PAYMENTS, type TwoRuns } from "../support/two-runs.ts";
import { valueOf } from "../support/value-of.ts";
import { lineOf } from "../tool-table/offered.ts";

/** The tools whose record can carry the principal's direction, each with what of its calls asks them nothing: by the form and by what it is called with. */
const TOOLS: Readonly<Partial<Record<ToolName, readonly string[]>>> = {
  run_bind: [], run_resume: [], run_set: [], run_halt: [], run_continue: [],
  approval_record: [], approval_raise: [], override_request: [],
  decision_rule: ["decision, own, cause, belongs, adds, [keepDesign]: needed", "decision, own, cause, belongs, adds, [keepDesign]: every"],
  question_close: [],
  instruction_add: ["text, [byPrincipal]: needed"],
  instruction_withdraw: ["instruction, [byPrincipal]: needed"],
  instruction_settle: ["instruction, home=task, ref, [byPrincipal]: needed", "instruction, home=requirement, ref, [byPrincipal]: needed", "instruction, home=carried, ref, [byPrincipal]: needed", "instruction, home=file, [byPrincipal]: needed"],
  standing_rule: [], standing_permit: [], standing_withdraw: [], task_drop: [],
  landing_withdraw: [], "landing_set-check": [],
  landing_manual: ["path, why, [byPrincipal]: needed", "path, why, [byPrincipal], tests, greenAt, log: needed"],
  agent_rule: ["agent, text, cause, belongs, adds, [keepDesign], [byPrincipal]: needed"],
  "criterion_set-test": [], criterion_waive: [], review_waive: [],
  finding_resolve: ["finding, resolution=fix, why, [byPrincipal]: needed", "finding, resolution=defer, why, [sentence], [byPrincipal]: needed"],
  release_correct: [],
  setup_run: [": needed", ": every"],
  setup_dependency: ["name, [install]: needed"],
  setup_remove: ["dryRun: needed", "dryRun: every"],
};
interface Made {
  readonly name: ToolName;
  readonly way: string;
  readonly given: Arguments;
}
/** The key of a refusal that the record of the session keeps. */
const REFUSED = { rules: ["a-rule"], action: { kind: "tool", digest: idOf("digest", "a".repeat(64)) }, facts: idOf("digest", "b".repeat(64)) } as const;
const SUITE = "tests/pond.test.ts";
/**
 * What a tool that looks at its own call first is called with, so that it has nothing against it: a yes is asked for no call the tool
 * would refuse, and then this page would see no question.
 */
const ALLOWED: Readonly<Partial<Record<ToolName, (given: Arguments) => Arguments>>> = {
  agent_rule: (given) => ({ ...given, agent: "implementor" }),
  approval_record: (given) => ({ ...given, name: given["undo"] === true ? "freeze" : "deploy-window" }),
  override_request: () => ({ key: shortNameOf(REFUSED) }),
  approval_raise: (given) => ({ ...given, allowance: "live-spend", to: 90 }),
  standing_rule: (given) => ({ ...given, text: "a failed charge is tried once more" }),
  standing_permit: (given) => ({ ...given, text: "that tag may go", action: "push-tag", on: "git push origin v1" }),
  standing_withdraw: () => ({ number: 1 }),
  "criterion_set-test": (given) => ({ ...given, criterion: "AC-1", test: `${SUITE} § LAKE` }),
  criterion_waive: (given) => ({ ...given, criterion: "AC-1" }),
  setup_run: (given) => (given["item"] === undefined ? given : { ...given, item: "environment" }),
  setup_dependency: (given) => ({ ...given, name: "gh" }),
  setup_remove: (given) => (given["item"] === undefined ? given : { ...given, item: "environment" }),
};
const callsOf = (name: ToolName): readonly Made[] =>
  lineOf(name).forms.flatMap((form) => (["needed", "every"] as const).map((which) => {
    const given = madeIn(form, which);
    return { name, way: `${formText(form)}: ${which}`, given: ALLOWED[name]?.(given) ?? given };
  }));
const isAsked = ({ name, way }: Made): boolean => TOOLS[name] !== undefined && !TOOLS[name].includes(way);
const named = ({ name, way }: Made): string => `${name}(${way})`;

const EARLIER = { how: "permission-prompt", call: idOf("tool-call", "toolu_earlier") } as const;
/** In the first of the two runs the principal permitted a merge, gave one approval and raised one limit, a task waits for another approval, a criterion names one of two tests, and one call was refused. */
function runsWithAnswers(): TwoRuns {
  const answers: readonly Entry[] = [
    { kind: "standing-permission-given", permission: idOf("permission", "1"), action: "merge", object: "pull request 7", words: null, direction: EARLIER },
    { kind: "approval-given", of: "freeze", documents: [], commit: null, early: false, number: null, direction: EARLIER },
    { kind: "allowance-raised", allowance: "live-spend", to: 10, adds: null, direction: EARLIER },
  ];
  const two = withPlan({ tasks: ["| T1 | 4 | build | Open the bridge | approval:deploy-window | 30 | - | a.ts | - |"], criteria: [shows("AC-1", "live", `\`${SUITE} § POND\``)] });
  keepInPayments(two.where, past(0), ...answers);
  committed(two.where.project, { [SUITE]: 'test("POND", () => {});\ntest("LAKE", () => {});\n' });
  keepLines(two.where, [lineOfSession(at(1), { kind: "refused", rules: REFUSED.rules, key: REFUSED, action: maskPage("approval_request\nname: \"step1\""), said: [maskPage("The plan has no goal.")] }, OF_PAYMENTS)], OF_PAYMENTS);
  return two;
}
const { where, agents } = runsWithAnswers();
const claude = inSession(where, OF_PAYMENTS);
afterAll(() => claude.close());
const working = { store: await storeOf(where), clock, over: new AbortController().signal };
const DIRECTED = TOOL_NAMES.filter((name) => TOOLS[name] !== undefined);
const ALL = TOOL_NAMES.flatMap(callsOf);
const inAuto = (tool: string, typed: readonly string[]): string => wordingOfRule({ rule: "no-yes-at-the-prompt-in-auto-mode", facts: { tool, typed } });

describe("TABLE", () => {
  test("each of the 29 tools is asked about in at least one of its forms, and the forms named here are forms of theirs", () => {
    expect(DIRECTED).toHaveLength(29);
    for (const name of DIRECTED) {
      const ways = callsOf(name).map(({ way }) => way);
      expect([name, TOOLS[name]?.filter((way) => !ways.includes(way)), ways.length > (TOOLS[name]?.length ?? 0)]).toEqual([name, [], true]);
    }
  });

  test("a call that would put something under the principal's name asks them, whatever they permitted before, and any other asks nothing and can put nothing there", async () => {
    const wrong: string[] = [];
    for (const one of ALL) {
      const { id, heard } = await before(claude, one.name, one.given);
      const file = left(where, id);
      if (heard.decision !== (isAsked(one) ? "asked" : "none")) wrong.push(`${named(one)} was ${heard.decision}`);
      if (file?.answer.is !== (isAsked(one) ? "question" : "no-objection")) wrong.push(`${named(one)} left ${file?.answer.is}`);
      if (file?.answer.is === "question") expect(file.answer.question).toBe(heard.reasons.join("\n\n"));
      // What the tool is handed of the principal's words when it takes the file up is all it has to write under their name.
      const { direction } = valueOf(await takeCaller(idOf("tool-call", id), one.name, working));
      expect<unknown>([named(one), direction]).toEqual([named(one), isAsked(one) ? { how: "permission-prompt", call: id } : null]);
    }
    expect(wrong).toEqual([]);
    expect(ALL.filter(isAsked).length).toBeGreaterThan(DIRECTED.length);
  }, 60_000);

  test("the prompt shows what the tool does and each argument on a line of its own, with every secret covered", async () => {
    const { heard } = await before(claude, "instruction_add", { text: "merge it\nand then API_TOKEN=abcdef1234567890abcdef", byPrincipal: true });
    expect(heard.reasons).toEqual([
      "bionic: Do this on your word? Gives every agent of the run an instruction, until it is withdrawn or settled.\n"
      + "text: \"merge it\\nand then API_TOKEN=[masked]\"\nbyPrincipal: true\n"
      + "It is done once if you approve, and not at all if you decline.",
    ]);
    expect((await before(claude, "run_continue", {})).heard.reasons).toEqual([
      "bionic: Do this on your word? Ends the halt: tasks and test runs start again.\nIt is done once if you approve, and not at all if you decline.",
    ]);
  });

  test("without the yes the tool is not reached, and with it the tool is: each tool that is built does its job, and the rest say that they are not built", async () => {
    // What a yes records here would stand against the same call in the other cases.
    const own = runsWithAnswers().where;
    await using asked = inSession(own, OF_PAYMENTS);
    const reached = (id: string): boolean => existsSync(keptAt(own, toolCallClaim.place, { "tool-call": id }));
    const notBuilt: string[] = [];
    for (const name of DIRECTED) {
      const one = callsOf(name).find(isAsked);
      if (one === undefined) throw new Error(`${name} asks in no form`);
      for (const answers of [undefined, "person-no", "another-hook"] as const) {
        const called = await asked.call(`${OWN_TOOL}${name}`, one.given, answers === undefined ? {} : { answers });
        expect([name, answers, called.before.decision, called.ran, reached(called.id)]).toEqual([name, answers, "asked", false, false]);
      }
      const { id, ran, result } = await asked.call(`${OWN_TOOL}${name}`, one.given, { answers: "person-yes" });
      expect([name, ran, reached(id)]).toEqual([name, true, true]);
      const saysSo = result.text === `bionic: ${name} did nothing, because it is not built yet.`;
      expect([name, saysSo]).toEqual([name, HANDLERS[name] === NOT_BUILT]);
      if (saysSo) notBuilt.push(name);
    }
    if (notBuilt.length > 0) console.log(`tools that carry the principal's direction and are not built yet: ${notBuilt.join(", ")}`);
  }, 60_000);

  test("in auto mode no yes at the prompt counts: a call that needs one is refused and names what the principal types, and any other goes on", async () => {
    await using auto = inSession(where, OF_PAYMENTS, { mode: "auto" });
    for (const one of ALL.filter(({ name }) => TOOLS[name] !== undefined)) {
      const { id, heard } = await before(auto, one.name, one.given);
      expect([named(one), heard.decision]).toEqual([named(one), isAsked(one) ? "refused" : "none"]);
      if (isAsked(one)) expect<unknown>(left(where, id)?.answer).toEqual({ is: "refusal", rules: ["no-yes-at-the-prompt-in-auto-mode"] });
    }
    const REPLIES: readonly (readonly [ToolName, Arguments, readonly string[]])[] = [
      ["approval_record", { name: "deploy-window" }, ["approve deploy-window"]],
      ["approval_record", { name: "freeze", undo: true }, []],
      ["decision_rule", { decision: "D7", option: 2 }, ["D7: 2"]],
      ["decision_rule", { decision: "D7", yes: true }, ["D7: yes"]],
      ["decision_rule", { decision: "D7", no: true }, ["D7: no"]],
      ["decision_rule", { decision: "D7", reframe: "say it again" }, []],
      ["decision_rule", { each: [{ decision: "D7", round: 1, answer: 2 }, { decision: "D8", round: 1, answer: "yes" }] }, ["D7: 2", "D8: yes"]],
      ["setup_run", { all: true }, []],
    ];
    for (const [tool, given, typed] of REPLIES) expect([tool, given, (await before(auto, tool, given)).heard.reasons]).toEqual([tool, given, [inAuto(tool, typed)]]);
    expect(inAuto("approval_record", ["approve plan"])).toEndWith("Put the question to them again, and ask them to type exactly this, with nothing else in the message: approve plan");
    expect(inAuto("decision_rule", ["D7: 2", "D8: yes"])).toEndWith("ask them to type exactly these, each as a message of its own with nothing else in it: D7: 2; D8: yes");
    expect(inAuto("setup_run", [])).toEndWith("Ask the user to leave auto mode for it, and then call it again.");
  }, 60_000);

  test("every other mode asks, also the one that skips Claude Code's own questions", async () => {
    for (const mode of ["bypassPermissions", "dontAsk", "acceptEdits", "plan"] as const) {
      await using other = inSession(where, OF_PAYMENTS, { mode });
      expect([mode, (await before(other, "approval_record", { name: "deploy-window" })).heard.decision]).toEqual([mode, "asked"]);
    }
  });

  test("whoever may not call the tool is turned away and the principal is not asked, in auto mode too", async () => {
    await using auto = inSession(where, OF_PAYMENTS, { mode: "auto" });
    for (const open of [claude, auto]) {
      for (const agent of [agents[0] ?? FORGED, FORGED]) {
        const { id, heard } = await before(open, "approval_record", { name: "plan" }, agent);
        expect([heard.decision, heard.reasons.length]).toEqual(["refused", 1]);
        expect<unknown>(left(where, id)?.answer).toEqual({ is: "refusal", rules: ["tool-is-for-its-caller"] });
      }
    }
  });

  test("a call whose arguments the tool does not take asks nothing and brings no direction", async () => {
    for (const given of [{}, { name: "plan", invented: true }, { name: 7 }]) {
      const { id, heard } = await before(claude, "approval_record", given);
      expect([given, heard.decision]).toEqual([given, "none"]);
      expect(valueOf(await takeCaller(idOf("tool-call", id), "approval_record", working)).direction).toBeNull();
    }
  });
});
