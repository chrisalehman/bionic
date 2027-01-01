// The table of tools, whole: what Claude is offered is what stands in it, and what Claude is offered is taken. Each call goes through
// the stub, in one session, since no call rests on another.
import "../preload.ts";
import { afterAll, describe, expect, test } from "bun:test";
import { OWN_TOOL } from "../../payload/ts/claude-code/events-in.ts";
import { BIONIC_VERSION } from "../../payload/ts/core/version.ts";
import { runRecord } from "../../payload/ts/formats/records/run-record.ts";
import { isObject, type Plan } from "../../payload/ts/formats/shape.ts";
import { argumentsSchema, type Form, readArguments } from "../../payload/ts/tool-calls/arguments.ts";
import { NOT_BUILT } from "../../payload/ts/tool-calls/handler.ts";
import { HANDLERS } from "../../payload/ts/tool-calls/handlers.ts";
import { toolIsForItsCaller } from "../../payload/ts/domain/permissions/callers.ts";
import type { MayCall } from "../../payload/ts/domain/permissions/types.ts";
import { wordingOfRule } from "../../payload/ts/messages/rule.ts";
import { PROJECT_COMMANDS } from "../../payload/ts/tool-calls/line.ts";
import { type GivenTo, GROUPS, isToolName, nameOf, OFFERED, readCall, spoken, TOOL_NAMES, type ToolName } from "../../payload/ts/tool-calls/table.ts";
import { JOB_LIST } from "../../tools/ts/job-list.ts";
import { notInNames } from "../shape/glossary.ts";
import { session, SHIPPED } from "../start/planted.ts";
import { valueOf } from "../support/value-of.ts";
import { GROUP_NAMES, lineOf, PAGE, READS_OF_NO_RUN, SUMS, toolsThat } from "./offered.ts";

const claude = session();
afterAll(() => claude.close());

type Arguments = Readonly<Record<string, unknown>>;
interface Values {
  readonly takes: readonly unknown[];
  readonly not: readonly unknown[];
}
/** For each kind of single value: values it takes, and values near them that it does not. */
const SINGLES: Readonly<Record<string, Values>> = {
  "text": { takes: ["some words"], not: ["", "  \n", 7] },
  "absolute path": { takes: ["/some/folder"], not: ["some/folder", ""] },
  "timestamp": { takes: ["2026-10-20T16:43:24Z"], not: ["2026-10-20", "yesterday"] },
  "whole number": { takes: [0, 12], not: [-1, 1.5, "12"] },
  "flag": { takes: [true, false], not: ["true", 1] },
  "mark": { takes: [true], not: [false, "true", 1] },
  "number from 1": { takes: [1, 30], not: [0, -1, 1.5, "1"] },
  "answer to a decision": { takes: [1, "yes", "no"], not: [0, "maybe", true] },
  "percentage": { takes: [1, 100], not: [0, 101, "92"] },
  "step": { takes: [0, 9], not: [10, -1, "5"] },
  "span of time": { takes: ["90m", "2h"], not: ["soon", "90", ""] },
  "how often the full test run is made": { takes: ["yes", "no", "end", "5"], not: ["sometimes", "0", 5] },
  "name for git": { takes: ["work/one", "2f45ba492"], not: ["--force", "two words", ""] },
  "web address": { takes: ["https://code.invalid/pull/7"], not: ["code.invalid/pull/7", "file:///etc", "https://code.invalid/two words"] },
  "finding": { takes: ["record/wave/critic.md#3", "record/wave/critic.md#AC-1.2"], not: ["record/wave/critic.md", "#3", "critic.md#"] },
  "criterion's test": { takes: ["tests/one.test.ts § ONE"], not: ["tests/one.test.ts", "§ ONE", "tests/one.test.ts § "] },
};
function single(of: string): Values {
  const own = SINGLES[of];
  if (own !== undefined) return own;
  if (of.endsWith(" id")) return { takes: ["T7"], not: ["../T7", "", 7] };
  throw new Error(`this test knows no value of the kind ${of}`);
}

const mapped = <From, To>(of: Readonly<Record<string, From>>, make: (one: From, name: string) => To): Readonly<Record<string, To>> =>
  Object.fromEntries(Object.entries(of).map(([name, one]) => [name, make(one, name)]));
const without = (of: Arguments, left: string): Arguments => Object.fromEntries(Object.entries(of).filter(([name]) => name !== left));
/** Each object a word of a variants' plan makes. */
const variantPlans = (plan: Extract<Plan, { readonly is: "variants" }>): readonly Extract<Plan, { readonly is: "members" }>[] =>
  Object.entries(plan.variants).map(([word, parts]) => ({ is: "members", members: { [plan.by]: { is: "word", words: [word] }, ...parts } }));

/** The kinds of entry in a run's record that have a place for the principal's direction. */
const entryPlan = runRecord.shape.is === "members" ? runRecord.shape.members["entry"] : undefined;
const DIRECTED_KINDS: readonly string[] = entryPlan?.is === "variants" ? Object.keys(entryPlan.variants).filter((kind) => Object.hasOwn(entryPlan.variants[kind] ?? {}, "direction")) : [];

/** Values the plan takes: between them, each value of every kind within it and each closed word. */
function taken(plan: Plan): readonly unknown[] {
  switch (plan.is) {
    case "one": return single(plan.of).takes;
    case "word": return plan.words;
    case "or-null": return taken(plan.plan);
    case "list": return taken(plan.plan).map((one) => [one]);
    case "members": {
      const whole = mapped(plan.members, sample);
      return [whole, ...Object.entries(plan.members).flatMap(([name, part]) => taken(part).slice(1).map((one) => ({ ...whole, [name]: one })))];
    }
    case "variants": return variantPlans(plan).flatMap(taken);
  }
}
const sample = (plan: Plan): unknown => taken(plan)[0];
/** The kinds of single value within the plan. */
function kindsIn(plan: Plan): readonly string[] {
  switch (plan.is) {
    case "one": return [plan.of];
    case "word": return [];
    case "or-null": case "list": return kindsIn(plan.plan);
    case "members": return Object.values(plan.members).flatMap(kindsIn);
    case "variants": return variantPlans(plan).flatMap(kindsIn);
  }
}
/** Values the plan does not take, built from those of the kinds within it. */
function wrong(plan: Plan): readonly unknown[] {
  switch (plan.is) {
    case "one": return single(plan.of).not;
    case "word": return ["no such word", 7, [plan.words[0]]];
    case "or-null": return wrong(plan.plan);
    case "list": return [[], ...wrong(plan.plan).map((one) => [sample(plan.plan), one])];
    case "members": {
      const whole = mapped(plan.members, sample);
      return [
        "words", { ...whole, invented: 1 }, ...Object.keys(whole).map((left) => without(whole, left)),
        ...Object.entries(plan.members).flatMap(([name, part]) => wrong(part).map((one) => ({ ...whole, [name]: one }))),
      ];
    }
    case "variants": return variantPlans(plan).flatMap(wrong);
  }
}
/** A call in this form with every argument, or only with those it needs. */
const callIn = (form: Form, which: "every" | "needed"): Arguments =>
  Object.fromEntries(Object.entries(form).filter(([, one]) => which === "every" || one.needed).map(([name, { shape }]) => [name, sample(shape)]));

const call = async (name: string, given: Arguments): Promise<{ readonly text: string; readonly failed: boolean }> => (await claude.call(`${OWN_TOOL}${name}`, given)).result;
const isTaken = (name: ToolName, given: Arguments): boolean => readCall(name, given).ok;

describe("OFFERED", () => {
  test("Claude is offered the tools of the table and no other, each with the arguments of its line", async () => {
    const offered = await claude.tools();
    expect(offered.map(({ name }) => name)).toEqual(TOOL_NAMES.map((name) => `${OWN_TOOL}${name}`));
    for (const [at, name] of TOOL_NAMES.entries()) {
      const { says, atOnce, forms } = lineOf(name);
      const shown = offered[at];
      const { properties: all, ...rest } = shown?.input ?? {};
      const properties = isObject(all) ? Object.keys(all) : [];
      expect([name, shown?.atOnce, shown?.description.startsWith(says)]).toEqual([name, atOnce, true]);
      expect([name, [...properties].sort()]).toEqual([name, [...new Set(forms.flatMap((form) => Object.keys(form)))].sort()]);
      // The keys are whole: Claude Code refuses a tool that asks for one of several forms at the top of its arguments.
      const required = properties.filter((argument) => forms.every((form) => form[argument]?.needed === true));
      expect([name, rest]).toEqual([name, { type: "object", ...(required.length > 0 ? { required } : {}), additionalProperties: false }]);
    }
  });

  test("what Claude is shown of an argument is its kind, with closed words whole, and of a tool what its line says", () => {
    const shown = (name: ToolName) => OFFERED.find((one) => one.name === name);
    expect(shown("run_set")?.arguments["properties"]).toEqual({
      setting: { type: "string", enum: ["regression", "rigor", "design-interview", "design"], description: "The setting." },
      value: {
        anyOf: [{ type: "string", enum: ["single", "double", "true", "false", "required", "waived"] }, { type: "string", description: "yes, no, end, or after how many tasks." }],
        description: "The value chosen.",
      },
      undo: { type: "boolean", enum: [true], description: "Take the principal's choice back." },
    });
    expect(shown("finding_link")).toMatchObject({
      offered: "on-demand",
      description: "Records which task a finding ends with. It is called in one of these ways, where what stands in brackets may be left out: finding, fixedBy; or finding, carriedBy. Only the orchestrator of the run may call it.",
      arguments: { required: ["finding"] },
    });
    const ofLog = shown("run_log")?.arguments["properties"];
    expect(ofLog).toMatchObject({ kinds: { type: "array", minItems: 1, items: { type: "string" } } });
    expect(JSON.stringify(ofLog)).toContain('"step-taken"');
    expect(toolsThat(({ atOnce }) => atOnce)).toEqual(["session_pending", "report_status"]);
  });

  test("the sums of the table", () => {
    const { carriesDirection, ...sums } = SUMS;
    expect(sums).toEqual({ tools: 102, groups: 22, anyone: 39, anyoneReads: 32, anyoneWrites: 7, orchestrator: 55, orchestratorOrOwnAgent: 2, orchestratorOrAnyAgent: 4, mainThread: 2 });
    // Which tools they are follows from the run's record, in the test below.
    expect(carriesDirection).toBe(toolsThat((line) => line.carriesDirection).length);
  });

  test("the tools that can record the principal's direction are those whose entries have a place for it, and the ten that still lack one", () => {
    /** The run's record has no place yet for the direction of the first seven. The yes to a change of the machine is kept outside any run. */
    const NO_PLACE: readonly ToolName[] = [
      "question_close", "instruction_withdraw", "instruction_settle", "landing_withdraw", "landing_manual", "landing_set-check", "release_correct",
      "setup_run", "setup_dependency", "setup_remove",
    ];
    expect(toolsThat(({ carriesDirection }) => carriesDirection)).toEqual(TOOL_NAMES.filter((name) => lineOf(name).directed.length > 0 || NO_PLACE.includes(name)));
    expect(NO_PLACE.filter((name) => lineOf(name).directed.length > 0)).toEqual([]);
    // Every kind of entry with a place for it is some tool's, so the one tool that adds a kind cannot be left unmarked. An action is permitted where it is asked about, by no tool.
    const adding = DIRECTED_KINDS.map((kind) => [kind, toolsThat(({ directed }) => directed.some((one) => one === kind))] as const);
    expect(DIRECTED_KINDS).toContain("standing-permission-withdrawn");
    expect(adding.filter(([, tools]) => tools.length === 0).map(([kind]) => kind)).toEqual(["action-permitted"]);
    // Where more than one tool adds a kind, the others would hide the one that is left unmarked.
    expect(Object.fromEntries(adding.filter(([, tools]) => tools.length > 1))).toEqual({
      "orchestrator-named": ["run_bind", "run_resume"],
      "approval-given": ["approval_record", "decision_rule"],
      "waiver-given": ["decision_rule", "criterion_waive", "review_waive"],
      "instruction-given": ["instruction_add", "agent_rule"],
      "allowance-raised": ["approval_raise", "decision_rule"],
      "cause-resolved": ["decision_rule", "finding_resolve"],
    });
  });

  test("Claude is shown more of an argument than that it is text, wherever not every text is taken", () => {
    const bare = TOOL_NAMES.flatMap((name) => lineOf(name).forms.flatMap((form) => Object.entries(form).flatMap(([argument, { shape, says }]) => {
      if (shape.is !== "one" || shape.of === "text" || shape.of.endsWith(" id")) return [];
      const { properties } = argumentsSchema([{ [argument]: { shape, says, needed: true } }]);
      const shown = isObject(properties) ? properties[argument] : undefined;
      const limits = isObject(shown) ? Object.entries(shown).filter(([key, value]) => key !== "type" && !(key === "description" && value === says)) : [];
      return limits.length > 0 || (isObject(shown) && shown["type"] === "boolean") ? [] : [`${name}: ${argument}`];
    })));
    expect(bare).toEqual([]);
    expect(OFFERED.find(({ name }) => name === "task_start")?.arguments["properties"]).toMatchObject({
      role: { type: "string", enum: ["implementor", "senior-implementor", "researcher", "test-runner", "auditor", "critic"] },
    });
  });

  test("a tool that only reads is anyone's, records no direction, and takes a run that may be left out, but for seven that read nothing of a run", () => {
    const reading = toolsThat(({ onlyReads }) => onlyReads);
    expect(reading.filter((name) => lineOf(name).mayCall !== "anyone" || lineOf(name).carriesDirection)).toEqual([]);
    expect(READS_OF_NO_RUN).toEqual(["session_pending", "session_notice", "machine_probe", "evidence_check", "setup_list", "setup_doctor", "setup_version"]);
    // `decision list` can be asked about every run, and is then told none.
    expect(reading.filter((name) => !READS_OF_NO_RUN.includes(name) && !lineOf(name).forms.every((form) => form["run"]?.needed === false))).toEqual(["decision_list"]);
    // A tool that writes has the run from who calls it, and is told none.
    expect(toolsThat(({ onlyReads, forms }) => !onlyReads && forms.some((form) => Object.hasOwn(form, "run")))).toEqual([]);
  });

  test("who may call each tool, where it is not the orchestrator alone", () => {
    const of = (who: MayCall): readonly ToolName[] => toolsThat(({ mayCall, onlyReads }) => mayCall === who && !onlyReads);
    expect(of("anyone")).toEqual(["session_activate", "session_cleanup", "agent_check-readiness", "agent_adopt", "setup_run", "setup_dependency", "setup_remove"]);
    expect(of("orchestrator-or-any-agent")).toEqual(["run_promote", "task_brief", "landing_submit", "release_propose"]);
    expect(of("orchestrator-or-own-agent")).toEqual(["agent_add-files", "release_write-part"]);
    // No session could come to direct a run if only its orchestrator might begin one.
    expect(of("main-thread")).toEqual(toolsThat(({ directed }) => directed.includes("orchestrator-named")));
    expect(of("main-thread")).toEqual(["run_bind", "run_resume"]);
  });

  test("what Claude reads of a tool, what it is told when it may not call it and what the page shows name the same callers, for every tool", () => {
    const pageOf = (name: ToolName): string => PAGE.split("\n").find((line) => line.startsWith(`| \`${spoken(name)}\` |`)) ?? "";
    for (const { name, description } of OFFERED) {
      const { mayCall } = lineOf(name);
      const said = toolIsForItsCaller.consult({ tool: name, mayCall, caller: null, about: { agent: null, task: null } });
      const [who] = /(?<=because only ).*?(?= may call it)/.exec(said === null ? "" : wordingOfRule(said)) ?? [];
      expect([name, who === undefined]).toEqual([name, mayCall === "anyone"]);
      expect([name, / Only (.*?) may call it\./.exec(description)?.[1]]).toEqual([name, who]);
      expect([name, pageOf(name).includes(` | ${who ?? "anyone"} | `)]).toEqual([name, true]);
    }
    const sentences = (names: readonly ToolName[]): readonly (string | undefined)[] => names.map((name) => /Only .*? may call it\./.exec(OFFERED.find((one) => one.name === name)?.description ?? "")?.[0]);
    expect(sentences(["run_bind", "run_resume"])).toEqual(["Only the main thread of any session may call it.", "Only the main thread of any session may call it."]);
    expect(sentences(["task_brief", "agent_add-files", "task_start", "setup_run"])).toEqual([
      "Only the orchestrator of the run or an agent may call it.", "Only the orchestrator of the run or the agent it is about may call it.", "Only the orchestrator of the run may call it.", undefined,
    ]);
  });

  test("each exact command of the project is given by one tool, which only reads", () => {
    expect(Object.fromEntries(PROJECT_COMMANDS.map((command) => [command, toolsThat(({ gives }) => gives.includes(command))]))).toEqual({
      "task-test-run": ["task_show"], "landing-check": ["task_show"], "full-test-run": ["test_regression-status"], "release-check": ["release_show"],
    });
    expect(toolsThat(({ gives, onlyReads }) => gives.length > 0 && !onlyReads)).toEqual([]);
  });

  test("every name is its group and its job, and every group has a tool", () => {
    expect(GROUP_NAMES.join(" ")).toBe(Object.keys(GROUPS).join(" "));
    for (const name of TOOL_NAMES) {
      const { group, job } = nameOf(name);
      expect(String(name)).toBe(`${group}_${job}`);
      expect(job).toMatch(/^[a-z]+(-[a-z]+)*$/);
    }
  });

  test("the words of the names are the glossary's: one it replaced stands only in a sense it still has", () => {
    const names = new Set(TOOL_NAMES.flatMap((name) => [name, ...lineOf(name).forms.flatMap((form) => Object.keys(form))]));
    expect(names).toContain("question_close");
    expect(["verb_list", "agentRoster", "task_reader-of-door"].map((name) => notInNames(name).length)).toEqual([1, 1, 1]);
    expect([...names].flatMap(notInNames)).toEqual([]);
  });

  test("every tool is taken in each way its line has, with every argument and with those it needs alone", async () => {
    for (const name of TOOL_NAMES) {
      const answer = name === "setup_version"
        ? { text: `bionic ${BIONIC_VERSION}. This session runs it, from ${SHIPPED}.`, failed: false }
        : { text: `bionic: ${name} did nothing, because it is not built yet.`, failed: true };
      for (const form of lineOf(name).forms) {
        for (const which of ["every", "needed"] as const) expect([name, await call(name, callIn(form, which))]).toEqual([name, answer]);
      }
    }
    expect(TOOL_NAMES.filter((name) => HANDLERS[name] !== NOT_BUILT)).toEqual(["setup_version"]);
  }, 300_000);

  test("an argument the table does not show is refused for every tool, and is not repeated", async () => {
    for (const name of TOOL_NAMES) {
      const [form = {}] = lineOf(name).forms;
      const { text, failed } = await call(name, { ...callIn(form, "needed"), invented: "zzz" });
      expect([name, failed, text.startsWith(`bionic: ${name} did nothing, because its arguments are not those it takes. It takes `)]).toEqual([name, true, true]);
      expect(text).not.toMatch(/invented|zzz/);
    }
  }, 300_000);

  test("a name the table does not show is no tool", async () => {
    for (const name of ["run", "run_", "_bind", "run bind", "decision_reply", "agent_replies", "test_run", "test_stop", "toString", "__proto__", ""]) {
      const { text, failed } = await claude.send(name, {}, "toolu_none");
      expect([name, isToolName(name), failed, text.startsWith("MCP error: ")]).toEqual([name, false, true, true]);
    }
  });

  test("each argument of every tool takes its kind of value, and none that is near it", () => {
    const kinds = new Set<string>();
    for (const name of TOOL_NAMES) {
      for (const form of lineOf(name).forms) {
        const whole = callIn(form, "every");
        for (const [argument, { shape }] of Object.entries(form)) {
          for (const kind of kindsIn(shape)) kinds.add(kind);
          for (const value of taken(shape)) expect([name, argument, value, isTaken(name, { ...whole, [argument]: value })]).toEqual([name, argument, value, true]);
          // Of this form alone, since another form of the tool may take the word.
          for (const value of [...wrong(shape), null]) expect([name, argument, value, readArguments([form], { ...whole, [argument]: value })]).toEqual([name, argument, value, { ok: false, error: { arguments: [argument] } }]);
        }
      }
    }
    expect(Object.keys(SINGLES).filter((kind) => !kinds.has(kind))).toEqual([]);
  });

  test("an argument that is needed is asked for, and one of another form is refused beside it", () => {
    for (const name of TOOL_NAMES) {
      for (const form of lineOf(name).forms) {
        const needed = callIn(form, "needed");
        for (const left of Object.keys(needed)) expect([name, left, readArguments([form], without(needed, left))]).toEqual([name, left, { ok: false, error: { arguments: [] } }]);
      }
    }
    const MIXED: readonly (readonly [ToolName, Arguments])[] = [
      ["finding_link", { finding: "a.md#1", fixedBy: "T1", carriedBy: "T2" }],
      ["run_set", { setting: "rigor", value: "true" }],
      ["run_set", { setting: "design", value: "waived", undo: true }],
      ["approval_request", { name: "plan", whole: true }],
      ["approval_raise", { allowance: "landing-size", to: 9, adds: 4 }],
      ["approval_raise", { allowance: "review-passes", to: 9 }],
      ["evidence_add", { kind: "task", evidence: ["a.md"], environments: ["local"] }],
      ["task_add", { task: "T9", newApproach: "another way", cause: "a cause", belongs: "a place" }],
      ["task_add", { task: "T9", fixes: ["a.md#1"], own: true }],
      ["finding_resolve", { finding: "a.md#1", resolution: "fix", why: "it breaks", sentence: "It breaks." }],
      ["report_landings", { since: "2026-10-20T16:43:24Z" }],
      ["release_publish", {}],
      ["setup_remove", {}],
      ["setup_run", { item: "jq", all: true }],
    ];
    expect(MIXED.filter(([name, given]) => isTaken(name, given))).toEqual([]);
  });

  test("the handler is given every argument of the form the call is in, with null for what was left out", () => {
    const linked: GivenTo["finding_link"] = valueOf(readCall("finding_link", { finding: "a.md#1", carriedBy: "T2" }));
    // The compiler knows the form by a name that only that form has.
    const ends: string = "fixedBy" in linked ? linked.fixedBy : linked.carriedBy;
    expect([ends, JSON.stringify(linked)]).toEqual(["T2", '{"finding":"a.md#1","carriedBy":"T2"}']);
    const shown: GivenTo["run_log"] = valueOf(readCall("run_log", { last: 5 }));
    expect(shown).toEqual({ run: null, last: 5, kinds: null, lines: null });
    expect(readCall("run_log", { last: 0, kinds: ["step-taken"] })).toEqual({ ok: false, error: { arguments: ["last"] } });
  });

  test("a refused call is told each way the tool takes, and which argument it cannot take", async () => {
    expect((await call("finding_resolve", { finding: "critic.md", resolution: "ignore", why: "it is fine" })).text).toBe(
      "bionic: finding_resolve did nothing, because its arguments are not those it takes. It cannot take what came as finding, resolution. "
      + "It takes finding, resolution=fix, why, [byPrincipal]; or finding, resolution=defer, why, [sentence], [byPrincipal]. What stands in brackets may be left out. Call it again so.",
    );
  });

  test("the job list names no tool, argument or word that the table does not have, and every tool does one of its jobs", () => {
    const wrongly: string[] = [];
    const jobs = JOB_LIST.filter(({ kind }) => kind === "tool");
    for (const { id, by, arguments: given } of jobs) {
      const names = by.map((one) => one.replace(" ", "_"));
      if (names.length === 0 || !names.every(isToolName)) wrongly.push(`${id}: ${by.join(", ")}`);
      const forms = names.filter(isToolName).flatMap((name) => lineOf(name).forms);
      for (const target of given.flatMap(({ to }) => to)) {
        const [, name = "", part, word] = /^(\w+)(?:\[\])?(?:\.(\w+)(?:\[\])?)?(?:=(.+))?$/.exec(target) ?? [];
        const plans = forms.flatMap((form): readonly Plan[] => (form[name] === undefined ? [] : [form[name].shape])).map((plan) => (plan.is === "list" ? plan.plan : plan));
        const within = part === undefined ? plans : plans.flatMap((plan): readonly Plan[] => (plan.is === "members" && plan.members[part] !== undefined ? [plan.members[part]] : []));
        const value = word === "true" ? true : word;
        if (!within.some((shape) => value === undefined || readArguments([{ it: { shape, needed: true, says: "" } }], { it: value }).ok)) wrongly.push(`${id}: ${target}`);
      }
    }
    expect(jobs.length).toBeGreaterThan(100);
    expect(wrongly).toEqual([]);
    const named = new Set(jobs.flatMap(({ by }) => by));
    expect(TOOL_NAMES.map(spoken).filter((name) => !named.has(name))).toEqual([]);
  });

  test("the page shows each tool once, with what its line says, and the sums", () => {
    const rows = PAGE.split("\n").filter((line) => /^\| `\w+ [a-z-]+` \|/.test(line)).map((line) => line.split(" | ").map((cell) => cell.replace(/^\| | \|$/g, "")));
    expect(rows.map(([name]) => name)).toEqual(TOOL_NAMES.map((name) => `\`${spoken(name)}\``));
    const count = (column: number, says: string): number => rows.filter((row) => row[column]?.trim() === says).length;
    expect([count(3, "anyone"), count(3, "the orchestrator of the run"), count(4, "yes"), count(5, "yes")]).toEqual([SUMS.anyone, SUMS.orchestrator, SUMS.anyoneReads, SUMS.carriesDirection]);
    expect(PAGE).toContain("- 4 may be called by the orchestrator of the run or an agent: `run promote`, `task brief`, `landing submit`, `release propose`.");
    expect(PAGE).toContain("- the full test run: `test regression-status`");
  });
});
