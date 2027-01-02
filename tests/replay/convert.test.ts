// The converter of recorded calls: what each kind of kept file and each kind of line of 2.x becomes, that every store it gives is read
// by the formats without a damaged line, and that whatever it does not carry has its row in cannot-carry.tsv. The calls are made here,
// one small folder each. Where this machine has the recordings, every recorded call of a hook is converted too, and the counts are kept
// with the run's output.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { spawnSync } from "node:child_process";
import { createHash } from "node:crypto";
import { readdirSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { succeeded } from "../../payload/ts/core/result.ts";
import { digestOf } from "../../payload/ts/core/text/digest.ts";
import { ACTION_TABLE } from "../../payload/ts/domain/permissions/actions.ts";
import type { Change } from "../../payload/ts/formats/change.ts";
import { read, write } from "../../payload/ts/formats/format.ts";
import { isToolName, readCall } from "../../payload/ts/tool-calls/table.ts";
import { contentsOf, lines } from "../record/recordings.ts";
import { valueOf } from "../support/value-of.ts";
import { checksum, type Converted, type Conversion, converter, listed, type RecordedCall } from "./convert.ts";
import { type Asked, type Files, makerOf, PROJECT, SESSION, STATE, WORLD } from "./made.ts";
import { isRecorded, NOT_RUN, RECORDINGS } from "./run.ts";

const OTHER = "6e7f8091-2a3b-4c4d-9e0f-1a2b3c4d5e6f";
const AT = "2026-10-04T00:00:00Z";
const LATER = "2026-10-04T00:10:00Z";
const COMMIT = "0123456789abcdef0123456789abcdef01234567";
const NAME = "wave-01-made";
const PLAN = `${PROJECT}/.bionic/docs/plans/${NAME}.plan.md`;
const RECORD = `${PROJECT}/.bionic/docs/record/${NAME}`;
const SEAL = ".git/bionic-seal";

// ---- a recorded call, made here

/** The contents of every call made here, each by its sum, so that one converter serves them all as it does a recording. */
const contents = new Map<string, string>();
const convert = converter((id) => Buffer.from(contents.get(id) ?? ""));
const made = makerOf((text) => {
  const id = createHash("sha1").update(text).digest("hex");
  contents.set(id, text);
  return id;
});

/** The store the changes make, each file by its format's name and its ids. A name taken twice is a fault of the converter's. */
function stored(changes: readonly Change[]): ReadonlyMap<string, readonly unknown[]> {
  const files = new Map<string, { readonly change: Change; text: string }>();
  for (const change of changes) {
    const at = `${change.format.name} ${Object.values(change.ids).join(" ")}`.trim();
    const before = files.get(at);
    if (change.change === "add-entry") files.set(at, { change, text: (before?.text ?? "") + write(change.format, change.entry) });
    else if (change.change === "claim-name" || change.change === "replace-value") {
      expect(before, `${at} is made twice`).toBeUndefined();
      files.set(at, { change, text: write(change.format, change.value) });
    } else if (change.change === "keep-copy") files.set(at, { change, text: Buffer.from(change.bytes).toString("latin1") });
    else throw new Error(`no case for ${change.change}`);
  }
  return new Map([...files].map(([at, { change, text }]) => {
    if (change.change === "add-entry") {
      const found = valueOf(read(change.format, succeeded(Buffer.from(text))));
      expect(found.damaged, at).toEqual([]);
      return [at, found.entries];
    }
    if (change.change === "claim-name" || change.change === "replace-value") {
      const found = valueOf(read(change.format, succeeded(Buffer.from(text))));
      return [at, found.found ? [found.value] : []];
    }
    if (change.change !== "keep-copy") throw new Error(`no case for ${change.change}`);
    expect(change.ids).toEqual({ digest: digestOf(Buffer.from(text, "latin1")) });
    return [at, [Buffer.from(text, "latin1").toString()]];
  }));
}

/** What a made call is converted to. Whatever is converted is a store that is read whole. */
function asked(one: Asked): Conversion {
  const found = convert(made(one));
  if (found.carried) stored(found.changes);
  return found;
}
function carried(one: Asked): Converted & Conversion {
  const found = asked(one);
  if (!found.carried) throw new Error(`not converted: ${found.why.join(", ")}`);
  return found;
}

const isEntry = (one: unknown): one is { readonly entry: Readonly<Record<string, unknown>> } => typeof one === "object" && one !== null && "entry" in one;
/** What the entries of a record say, without who wrote them and when. */
const says = (found: Converted, record: string): readonly unknown[] => (stored(found.changes).get(record) ?? []).map((one) => (isEntry(one) ? one.entry : one));
const RUN = `run-record ${NAME}`;
const OWN = `session-record ${SESSION}`;

const LOGGED = { [`${SEAL}/w.copy`]: `copy/v1\nplan=${PLAN}\nlog=${RECORD}/run.log\n` };
/** A run whose log holds these lines, each with its time. */
const log = (...said: readonly string[]): Files => ({ ...LOGGED, [`${SEAL}/w.log`]: said.map((one) => `run/v1|${one}|at=${AT}\n`).join("") });
const roster = (...rows: readonly string[]): Files => ({ [`${STATE}/roster-${SESSION}.state`]: `# the list\n${rows.map((row) => `roster-state/v1|session=${SESSION}|${row}\n`).join("")}` });
const AGENT = `status=identified|name=T1|agent_id=a1|launched_at=${AT}|subagent_type=bionic:implementor|files=a.ts,b/|tool_use_id=toolu_a|plan=${PLAN}`;
const PAGE = ".bionic/docs/record/review.md";
const questionOf = (key: string, round: number): string => digestOf(`${key}\n${String(round)}`);
/** The entry of what a step line says was done. */
const shown = (step: number, name: string, value: string): unknown => ({ kind: "evidence-recorded", step, name, value, failed: [], commit: null, file: null });
const byPrompt = { how: "permission-prompt", call: "toolu_9" };

describe("CONVERT", () => {
  test("a recorded event is completed, and the entrances that hear it are those of the plugin's own list", () => {
    const whole = carried({});
    expect([whole.events, whole.project, whole.claudeHome, whole.sent["tool_use_id"]]).toEqual([["before-shell-command"], PROJECT, `${WORLD}/h/.claude`, "toolu_1"]);
    const bare = carried({ input: JSON.stringify({ session_id: SESSION, tool_input: { command: "ls" } }) });
    expect(bare.sent).toEqual({ session_id: SESSION, hook_event_name: "PreToolUse", tool_name: "Bash", tool_use_id: "recorded-made-test-sh-1", cwd: PROJECT, permission_mode: "default", tool_input: { command: "ls" } });
    expect(bare.noted).toEqual(["member event name", "member tool name", "member working folder", "member tool call", "member permission mode"]);
    expect(carried({ door: "hooks/execution-recorder.sh", args: ["evidence"], input: { hook_event_name: "SubagentStart", tool_name: undefined, agent_id: "a1", agent_type: "bionic:auditor" } }).events)
      .toEqual(["agent-start", "agent-start-task-pages", "agent-start-review-pages"]);
    expect(carried({ env: { CLAUDE_CONFIG_DIR: "/c" } }).claudeHome).toBe("/c");
  });

  test("the project is that of the git directory, a worktree's being the main one's, or the nearest folder with a .bionic", () => {
    const worktree = carried({ input: { cwd: `${PROJECT}/.worktrees/t1/src` }, files: { ".worktrees/t1/src/": "", ".worktrees/t1/.git": `gitdir: ${PROJECT}/.git/worktrees/t1\n`, [`${STATE}/engaged-${SESSION}.state`]: "" } });
    expect([worktree.project, says(worktree, OWN)]).toEqual([PROJECT, [{ kind: "session-activated", page: "canonical-sdlc" }]]);
    const bare = carried({ input: { cwd: `${WORLD}/t/bare/src` }, files: { "/t/bare/src/": "", [`/t/bare/.bionic/tmp/engaged-${SESSION}.state`]: "" } });
    expect([bare.project, says(bare, OWN).length]).toEqual([`${WORLD}/t/bare`, 1]);
    expect(carried({ input: { cwd: `${WORLD}/t/none` } }).changes).toEqual([]);
  });

  test("an event that names no working folder stands in the project of the file it writes, or where the script was started", () => {
    const written = (path: string, cwd?: string): Converted => carried({ door: "hooks/canonical-sdlc-governing-skill.sh", input: { cwd, tool_name: "Write", tool_input: { file_path: path, content: "" } }, files: { [`/t/other/.bionic/tmp/engaged-${SESSION}.state`]: "", "/t/other/.git/": "" } });
    const other = written(`${WORLD}/t/other/docs/new/page.md`);
    expect([other.project, other.sent["cwd"], says(other, OWN)]).toEqual([`${WORLD}/t/other`, `${WORLD}/t/other`, [{ kind: "session-activated", page: "canonical-sdlc" }]]);
    // A folder that is named is kept, and a file in no project or outside the world names none.
    expect(written(`${WORLD}/t/other/docs/page.md`, PROJECT).sent["cwd"]).toBe(PROJECT);
    for (const path of [`${WORLD}/t/none/page.md`, "/etc/page.md", "docs/page.md"]) expect(written(path).sent["cwd"], path).toBe(PROJECT);
  });

  test("each line of a log is the entry that says the same, or the entries", () => {
    const cases: readonly (readonly [string, readonly unknown[], Files?])[] = [
      ["ev=step|n=4", [{ kind: "step-taken", step: 4 }]],
      ["ev=step|n=9|delivered=https", [{ kind: "step-taken", step: 9 }, shown(9, "delivered", "https"), { kind: "run-closed", how: "finished", reason: "https" }]],
      // A last step is the run's end unless it says that nothing was delivered.
      ["ev=step|n=9", [{ kind: "step-taken", step: 9 }, { kind: "run-closed", how: "finished", reason: null }]],
      ["ev=step|n=9|delivered=no|archived=pending", [{ kind: "step-taken", step: 9 }, shown(9, "archived", "pending")]],
      ["ev=step|n=8|cleanup=done|tmp-wiped=no orphans|tasks-completed=2 of 2", [{ kind: "step-taken", step: 8 }, shown(8, "cleanup", "done"), shown(8, "temporary-files-removed", "no orphans"), shown(8, "tasks-done", "2 of 2")]],
      ["ev=step|n=9|delivered=v1|deployed=host|verified=seen|monitored=an hour", [
        { kind: "step-taken", step: 9 }, shown(9, "delivered", "v1"), shown(9, "deployed", "host"), shown(9, "verified", "seen"), shown(9, "monitored", "an hour"), { kind: "run-closed", how: "finished", reason: "v1" },
      ]],
      // What is another step's to say, or what nothing stands behind, says nothing.
      ["ev=step|n=8|cleanup=|delivered=v1", [{ kind: "step-taken", step: 8 }]],
      ["ev=abandon|why=no use", [{ kind: "run-closed", how: "abandoned", reason: "no use" }]],
      ["ev=cancel|of=abandon", [{ kind: "run-opened-again" }]],
      [`ev=bind|session=${SESSION}|by=engage`, [{ kind: "orchestrator-named", session: SESSION, direction: { how: "typed-command", said: "engage" } }]],
      ["ev=approval|key=step1|by=person|use=toolu_9", [{ kind: "approval-given", of: "step1", documents: [], commit: null, early: false, number: null, direction: byPrompt }]],
      ["ev=cancel|of=approval|key=step3|use=toolu_9", [{ kind: "approval-withdrawn", of: "plan", early: false, direction: byPrompt }]],
      ["ev=approval|key=D7|said=the first|use=toolu_9", [{ kind: "decision-ruled", decision: "D7", ruling: "the first", settled: null, direction: byPrompt }]],
      ["ev=approval|key=standing.1|scope=act gh pr merge on pull request 5|said=merge it|use=toolu_9", [{ kind: "standing-permission-given", permission: "standing-1", action: "merge", object: "pull request 5", words: "merge it", direction: byPrompt }]],
      ["ev=approval|key=standing.2|scope=ruling|said=go on|use=toolu_9", [{ kind: "standing-ruling-given", ruling: "standing-2", words: "go on", direction: byPrompt }]],
      ["ev=approval|key=standing.3|scope=approval:release|use=toolu_9", [{ kind: "approval-given", of: "release", documents: [], commit: null, early: true, number: "standing-3", direction: byPrompt }]],
      ["ev=approval|key=size-room|n=1,200|use=toolu_9", [{ kind: "allowance-raised", allowance: "landing-size", to: 1200, adds: null, direction: byPrompt }]],
      ["ev=raise|allowance=overrun-code|to=300|adds=40|use=toolu_9", [{ kind: "allowance-raised", allowance: "code", to: 300, adds: 40, direction: byPrompt }]],
      ["ev=raise|allowance=passes|to=3|use=toolu_9", [{ kind: "allowance-raised", allowance: "review-passes", to: 3, adds: null, direction: byPrompt }]],
      ["ev=override|setting=rigor|value=single|use=toolu_9", [{ kind: "setting-chosen", setting: "rigor", value: "single", direction: byPrompt }]],
      ["ev=cancel|of=override|setting=rigor|use=toolu_9", [{ kind: "setting-withdrawn", setting: "rigor", direction: byPrompt }]],
      ["ev=decision|verb=put|d=D1|title=Which?|opt1=a|opt2=b|rec=1", [{ kind: "decision-put", decision: "D1", question: "Which?", options: ["a", "b"], recommended: "1", whole: null }]],
      ["ev=decision|verb=ruled|d=D1|said=a|by=orchestrator", [{ kind: "decision-ruled", decision: "D1", ruling: "a", settled: null, direction: null }]],
      [`ev=waiver|ac=AC-1.1|why=not now|head=${COMMIT}|use=toolu_9`, [{ kind: "waiver-given", of: "AC-1.1", commit: COMMIT, reason: "not now", direction: byPrompt }]],
      ["ev=order|act=given|said=stop all|use=toolu_9", [{ kind: "halt-given", words: "stop all", direction: byPrompt }]],
      ["ev=order|act=lifted|use=toolu_9", [{ kind: "halt-ended", direction: byPrompt }]],
      ["ev=instruct|act=given|id=I1|said=no tabs|by=lead", [{ kind: "instruction-given", instruction: "I1", words: "no tabs", task: null, agent: null, own: null, direction: null }]],
      ["ev=instruct|act=lifted|id=I1|by=orchestrator", [{ kind: "instruction-ended", instruction: "I1", how: "withdrawn", home: null, direction: null }]],
      ["ev=instruct|act=lifted|id=I1|use=toolu_9", [{ kind: "instruction-ended", instruction: "I1", how: "withdrawn", home: null, direction: byPrompt }]],
      ["ev=instruct|act=disposed|id=I1|to=mechanism|ref=T1", [{ kind: "instruction-ended", instruction: "I1", how: "settled", home: { is: "task", task: "T1" }, direction: null }]],
      ["ev=instruct|act=disposed|id=I1|to=requirement|ref=REQ-2", [{ kind: "instruction-ended", instruction: "I1", how: "settled", home: { is: "requirement", requirement: "REQ-2" }, direction: null }]],
      ["ev=instruct|act=disposed|id=I1|to=carried|ref=next.md", [{ kind: "instruction-ended", instruction: "I1", how: "settled", home: { is: "carried", path: "next.md" }, direction: null }]],
      ["ev=instruct|act=disposed|id=I1|to=file|use=toolu_9", [{ kind: "instruction-ended", instruction: "I1", how: "settled", home: { is: "file" }, direction: byPrompt }]],
      ["ev=ruling|id=r1|row=T1|writer=T1|recorded=1|text=use it", [{ kind: "instruction-given", instruction: "r1", words: "use it", task: "T1", agent: null, own: null, direction: null }]],
      ["ev=ruling|id=r1|row=T1|writer=T1|shown=1", [{ kind: "instruction-shown", instruction: "r1", agent: "a1" }], roster(AGENT)],
      ["ev=dispatch|row=T1", [{ kind: "task-started", task: "T1", worktree: null }]],
      ["ev=drop|row=T1|why=not needed|by=orchestrator", [{ kind: "task-dropped", task: "T1", reason: "not needed", direction: null }]],
      [`ev=ready|row=T1|commit=${COMMIT}`, [{ kind: "task-ready", task: "T1", commit: COMMIT }]],
      [`ev=candidate|row=T1|commit=${COMMIT}|base=${COMMIT}`, [{ kind: "landing-prepared", task: "T1", commit: COMMIT, base: COMMIT, how: "queue" }]],
      [`ev=published|row=T1|commit=${COMMIT}`, [{ kind: "landed", task: "T1", commit: COMMIT, how: "queue" }]],
      ["ev=returned|row=T1|why=red|detail=two fail", [{ kind: "landing-returned", task: "T1", reason: "red · two fail", direction: null }]],
      ["ev=opinion|id=o1|form=plan|answer=object", [{ kind: "opinion-asked", opinion: "o1", question: "plan", documents: [] }, { kind: "opinion-given", opinion: "o1", result: "objects", reason: null, file: null }]],
      ["ev=hand|what=bypass|act=push|why=the wall was late", [{ kind: "manual-action", action: "push", reason: "the wall was late", direction: null }]],
      [`ev=hand|what=commit-unjudged|act=no wall admitted the call that made it|commit=${COMMIT}|tool_use_id=toolu_1`, [{ kind: "commit-not-admitted", commit: COMMIT }]],
      [`ev=proof|kind=criterion|ac=AC-1.1|head=${COMMIT}|evidence=record/review.md`, [{ kind: "evidence-recorded", step: 0, name: "criterion", value: "AC-1.1", failed: [], commit: COMMIT, file: `${PROJECT}/${PAGE}` }], { [PAGE]: "x" }],
      [`ev=proof|kind=regression|rc=1|head=${COMMIT}`, [{ kind: "evidence-recorded", step: 0, name: "full-test-run", value: "failed", failed: [], commit: COMMIT, file: null }]],
      [`ev=proof|kind=walk|head=${COMMIT}|evidence=record/review.md`, [{ kind: "walk-recorded", criteria: [], environments: [], commit: COMMIT, passed: true, file: `${PROJECT}/${PAGE}` }], { [PAGE]: "x" }],
      [`ev=proof|kind=review|question=structure|result=none|reader=T1|head=${COMMIT}|evidence=record/review.md`,
        [{ kind: "review-recorded", question: "structure", commit: COMMIT, reviewer: "a1", file: `${PROJECT}/${PAGE}`, digest: digestOf(Buffer.from("x")), result: "none" }], { [PAGE]: "x", ...roster(AGENT) }],
      ["ev=finding|ref=record/review.md#2|severity=high|reach=all|title=It fails|to=fix|row=T1|why=it is so", [
        { kind: "finding-recorded", review: digestOf(Buffer.from("x")), finding: 2, cause: 2, severity: "high", reach: "all", title: "It fails" },
        { kind: "cause-resolved", review: digestOf(Buffer.from("x")), cause: 2, resolution: "fix", reason: "it is so", task: "T1", direction: null },
      ], { [PAGE]: "x" }],
      ["ev=ask|key=step3|sent=2026-10-04T00:00:00Z", [{ kind: "notification-sent", about: "step3", failure: null }]],
    ];
    for (const [line, expected, more = {}] of cases) expect(says(carried({ files: { ...log(line), ...more } }), RUN), line).toEqual(expected);
  });

  test("a question is known by its key and its round, and one whose cause is gone was not answered", () => {
    const [asking, answered, again, gone] = says(carried({ files: log("ev=ask|key=step3|title=Is it right?", "ev=ask|key=step3|reply=yes", "ev=ask|key=step3|round=2|title=And now?", "ev=ask|key=step3|round=2|reply=withdrawn") }), RUN);
    const [first, second] = [questionOf("step3", 1), questionOf("step3", 2)];
    expect([asking, answered, again, gone]).toEqual([
      { kind: "open-question-asked", question: first, words: "Is it right?", about: null }, { kind: "open-question-closed", question: first, how: "answered", reason: null, direction: null },
      { kind: "open-question-asked", question: second, words: "And now?", about: null }, { kind: "open-question-closed", question: second, how: "cause-gone", reason: "withdrawn", direction: null },
    ]);
  });

  test("what a standing permission's end takes back is what its number stood for", () => {
    const files = log("ev=approval|key=standing.1|scope=act push on main|use=toolu_9", "ev=approval|key=standing.1|lifted=1|use=toolu_9", "ev=approval|key=standing.2|scope=ruling|said=go|use=toolu_9", "ev=cancel|of=approval|key=standing.2|use=toolu_9");
    expect(says(carried({ files }), RUN).filter((_, at) => at % 2 === 1)).toEqual([
      { kind: "standing-permission-withdrawn", permission: "standing-1", direction: byPrompt }, { kind: "standing-ruling-withdrawn", ruling: "standing-2", direction: byPrompt },
    ]);
  });

  test("a landing goes the way its line names, and that a line names none is told", () => {
    const landedBy = (kind: string) => carried({ files: log(`ev=published|row=T1|commit=${COMMIT}${kind}`) });
    const ways = ["|kind=queue", "|kind=record", "|kind=hand", "|kind=git", ""].map((kind) => {
      const found = landedBy(kind);
      return [says(found, RUN), found.noted.includes("member way of a landing")];
    });
    const landed = (how: string) => [{ kind: "landed", task: "T1", commit: COMMIT, how }];
    expect(ways).toEqual([[landed("queue"), false], [landed("queue"), false], [landed("by-hand"), false], [landed("by-hand"), false], [landed("queue"), true]]);
    expect(carried({ files: log(`ev=candidate|row=T1|commit=${COMMIT}|base=${COMMIT}`) }).noted).toContain("member way of a landing");
  });

  test("a start that was taken back leaves no start, and another one of the same task stands", () => {
    const started = (...more: readonly string[]): readonly unknown[] => says(carried({ files: log("ev=dispatch|row=T1", "ev=dispatch|row=T2", "ev=cancel|of=dispatch|row=T1", ...more) }), RUN);
    const start = (task: string): unknown => ({ kind: "task-started", task, worktree: null });
    expect(started()).toEqual([start("T2")]);
    expect(started("ev=dispatch|row=T1")).toEqual([start("T2"), start("T1")]);
  });

  test("an approval holds the digest of the text its checksum is of, where the text as it was approved still stands", () => {
    const text = "# the plan\n";
    const sum = checksum(Buffer.from(text));
    const files = { ...log(`ev=approval|key=step3|doc=${sum}|use=toolu_9`), [`${SEAL}/${NAME}.plan.md.approved.${sum.replace(" ", "-")}`]: text };
    const found = carried({ files });
    expect(says(found, RUN)).toEqual([{ kind: "approval-given", of: "plan", documents: [digestOf(Buffer.from(text))], commit: null, early: false, number: null, direction: byPrompt }]);
    expect(stored(found.changes).get(`document-copy ${digestOf(Buffer.from(text))}`)).toEqual([text]);
  });

  test("the checksum is the one cksum prints", () => {
    for (const text of ["", "a", "# a plan\n".repeat(40), "\u00e9\0\n".repeat(20_000)]) {
      expect(checksum(Buffer.from(text))).toBe(spawnSync("/usr/bin/cksum", { input: text, encoding: "utf8" }).stdout.trim());
    }
  });

  test("a run of a log and a run a session is bound to are begun once each, and the caller directs the run it is bound to", () => {
    const binding = { [`${SEAL}/b.binding`]: `binding/v1\nsession=${SESSION}\nstate=${PROJECT}/.bionic\nplan=${PLAN}\n` };
    const engaged = (session: string): Files => ({ [`${STATE}/engaged-${session}.state`]: `plan=${PLAN}\nengaged_at=${AT}\n` });
    const found = carried({ files: { ...log("ev=step|n=4"), ...binding, ...engaged(SESSION), ...engaged(OTHER) } });
    expect(stored(found.changes).get(`run-begun ${NAME}`)).toEqual([{ at: AT, core: { pid: 0, startedAt: AT }, session: SESSION, bionic: "2.x", plan: PLAN, project: PROJECT, recordFolder: RECORD, beginsAgain: false }]);
    expect(says(found, RUN).map((one) => (typeof one === "object" && one !== null && "session" in one ? one.session : null))).toEqual([null, OTHER, SESSION]);
    expect(found.noted).toContain("member the one orchestrator");
    expect(says(found, OWN)).toEqual([{ kind: "session-activated", page: "canonical-sdlc" }, { kind: "session-plan-set", plan: PLAN, run: NAME }]);
    // A session's plan is the one in the git directory, which no agent writes, and not the one beside it in the project.
    const moved = carried({ files: { ...engaged(SESSION), [`${SEAL}/b.binding`]: `binding/v1\nsession=${SESSION}\nstate=x\nplan=none\n` } });
    expect(says(moved, OWN)).toEqual([{ kind: "session-activated", page: "canonical-sdlc" }]);
    // 2.x held a session to the run it was bound to whatever became of the file that said it was active.
    expect(says(carried({ files: { ...log("ev=step|n=4"), ...binding } }), OWN)).toEqual([{ kind: "session-activated", page: "canonical-sdlc" }, { kind: "session-plan-set", plan: PLAN, run: NAME }]);
    expect(says(carried({ files: { ...log("ev=step|n=4"), [`${SEAL}/b.binding`]: `binding/v1\nsession=${SESSION}\nstate=x\nplan=none\n` } }), OWN)).toEqual([]);
    const bare = carried({ files: { ".bionic/docs/plans/epic/wave-02-other/epic.plan.md": "", ".bionic/docs/record/wave-02-other/run.log": `run/v1|ev=step|n=2|at=${AT}\n` } });
    expect(says(bare, "run-record wave-02-other")).toEqual([{ kind: "step-taken", step: 2 }]);
  });

  test("an agent of the list has its start, its files, its worktree and its task, and is joined to its id", () => {
    const tree = `ev=tree|row=T7|by=T1|path=.worktrees/t7|branch=wt/t7|base=${COMMIT}`;
    const found = carried({ files: { ...log(tree, "ev=dispatch|row=T7"), ...roster(AGENT.replace("identified", "intended").replace("a1", ""), AGENT) } });
    expect(says(found, OWN)).toEqual([
      { kind: "agent-started", agentCall: "toolu_a", name: "T1", role: "bionic:implementor", run: NAME, task: "T7", worktree: "t7", brief: null },
      { kind: "agent-files-added", agentCall: "toolu_a", files: ["a.ts", "b/"], reason: "2.x kept no words for this" },
    ]);
    expect(stored(found.changes).get("agent-join toolu_a")).toEqual([{ at: AT, core: { pid: 0, startedAt: AT }, session: SESSION, agent: "a1" }]);
    expect(says(found, RUN)).toEqual([{ kind: "task-started", task: "T7", worktree: "t7" }]);
    expect(stored(found.changes).get("worktree-owner t7")).toMatchObject([{ run: NAME, task: "T7", agentName: "T1", path: `${PROJECT}/.worktrees/t7`, branch: "wt/t7", base: COMMIT }]);
  });

  test("an agent has the task its start was written down for, and that task's worktree where no line says whose the worktree is", () => {
    const startedFor = (...lines: readonly string[]): readonly unknown[] => says(carried({ files: { ...log(...lines), ...roster(AGENT) } }), OWN).slice(0, 1);
    const started = (task: string | null, worktree: string | null): unknown => ({ kind: "agent-started", agentCall: "toolu_a", name: "T1", role: "bionic:implementor", run: NAME, task, worktree, brief: null });
    const tree = `ev=tree|row=T7|path=.worktrees/t7|branch=wt/t7|base=${COMMIT}`;
    expect(startedFor("ev=dispatch|row=T7|name=T1")).toEqual([started("T7", null)]);
    expect(startedFor("ev=dispatch|row=T7|name=T1", tree)).toEqual([started("T7", "t7")]);
    expect(startedFor(tree, "ev=dispatch|row=T7|name=T1")).toEqual([started("T7", "t7")]);
    expect(startedFor("ev=dispatch|row=T6|name=T1", "ev=dispatch|row=T7|name=T1", "ev=dispatch|row=T8|name=T2")).toEqual([started("T7", null)]);
    expect(startedFor("ev=dispatch|row=T7", tree)).toEqual([started(null, null)]);
  });

  test("an agent's entry is closed by a later line alone, opened again by a later start, and taken over from the session that started it", () => {
    const acked = (at: string): Files => ({ [`${STATE}/sweeper-${SESSION}.state`]: `sweeper-ledger/v1|event=ack|name=T1|at=${at}\n` });
    const kinds = (files: Files): readonly unknown[] => says(carried({ files }), OWN).map((one) => (typeof one === "object" && one !== null && "kind" in one ? one.kind : null));
    expect(kinds({ ...roster(AGENT), ...acked(LATER) })).toEqual(["agent-started", "agent-files-added", "agent-entry-closed"]);
    expect(kinds({ ...roster(AGENT), ...acked(AT) })).toEqual(["agent-started", "agent-files-added"]);
    expect(kinds({ ...roster(AGENT, `${AGENT}|restarted_at=2026-10-04T00:20:00Z`), ...acked(LATER) })).toEqual(["agent-started", "agent-files-added", "agent-entry-closed", "agent-entry-opened-again"]);
    const taken = { [`${STATE}/roster-${OTHER}.state`]: `roster-state/v1|session=${OTHER}|${AGENT}\n`, ...roster(AGENT.replace("tool_use_id=toolu_a", `tool_use_id=|adopted_from=${OTHER}`)) };
    expect(says(carried({ files: taken }), OWN)).toEqual([{ kind: "agent-adopted", agentCall: "toolu_a", from: OTHER, reason: null }]);
  });

  test("a claim joins an agent whose row names none, and a second claim of the same start joins nothing", () => {
    const claim = (agent: string): string => `start-claim/v1|at=${LATER}|session=${SESSION}|launch=toolu_a|claimed_by=${agent}\n`;
    const list = `${STATE}/roster-${SESSION}.state`;
    const found = carried({ files: { [list]: `${String(roster(AGENT.replace("a1", ""))[list])}${claim("a2")}${claim("a3")}` } });
    expect(stored(found.changes).get("agent-join toolu_a")).toMatchObject([{ at: LATER, agent: "a2" }]);
  });

  test("each other file of a session's state is the entries that say the same", () => {
    const own = (kind: string, text: string): readonly unknown[] => says(carried({ files: { ...roster(AGENT), [`${STATE}/${kind}-${SESSION}.state`]: text } }), OWN).slice(0, -2);
    const start = (kind: string, text: string): readonly unknown[] => says(carried({ files: { [`${STATE}/${kind}-${SESSION}.state`]: text } }), OWN);
    expect(start("preflight", "version=1\nkind=preflight-attestation\nwritten_at=1785790000\ngit_branch=main\ngit_dirty=3\nother_sessions=1\ncores=18\nmem_gb=2\ndisk_free_gb=3\n")).toEqual([{
      kind: "readiness-probed", canWrite: { project: true, stateFolder: true }, branch: "main", commit: null, uncommitted: 3, otherSessions: 1, cores: 18, memoryKb: 2_097_152, freeDiskKb: 3_145_728,
    }]);
    expect(start("admit", "toolu_1\ntoolu_2\n")).toEqual([{ kind: "action-let-through", action: "commit", object: "" }, { kind: "action-let-through", action: "commit", object: "" }]);
    expect(start("wall-late", "n=2\n")).toHaveLength(2);
    expect(start("owed", `run/v1|ev=asked|key=act:x|act=gh pr merge|object=pull request 5|use=toolu_2|at=${AT}\nrun/v1|ev=ask|key=act:x|title=Merge it?|at=${AT}\n`)).toEqual([
      { kind: "action-let-through", action: "merge", object: "pull request 5" }, { kind: "open-question-asked", question: questionOf("act:x", 1), words: "Merge it?" },
    ]);
    expect(own("stop-orders", `stop-order/v1|at=2026-10-03T00:00:00Z|by=human|target=T1\nstop-unrostered/v1|at=2026-10-03T00:00:00Z|why=unknown|target=a9\n`)).toEqual([
      { kind: "stop-requested", request: digestOf("T1\n2026-10-03T00:00:00Z"), agent: "a1", listed: true, reason: "2.x kept no words for this" }, { kind: "stop-requested", request: digestOf("a9\n2026-10-03T00:00:00Z"), agent: "a9", listed: false, reason: "unknown" },
    ]);
    const trees = carried({ files: { [`${STATE}/workspaces-${SESSION}.state`]: `workspace/v1|session=${SESSION}|name=T1|path=${PROJECT}/.worktrees/t1|branch=wt/t1|base=${COMMIT}|plan=${PLAN}|at=${AT}\n` } });
    expect(stored(trees.changes).get("worktree-owner t1")).toMatchObject([{ run: NAME, task: null, agentName: "T1", branch: "wt/t1" }]);
    const screen = carried({ files: { [`${SEAL}/x.screen`]: `screen/v1\nstate=${PROJECT}/.bionic\n` } });
    expect(stored(screen.changes).get("consents")).toMatchObject([{ action: "permission-screen off", object: PROJECT }]);
  });

  test("the share of the machine and the cores kept back are its settings, with what 2.x takes where one is missing", () => {
    const settings = (files: Files): readonly unknown[] | undefined => stored(carried({ files }).changes).get("machine-settings");
    const home = "/h/.claude/bionic";
    expect(settings({ [`${home}/share`]: "50\n", [`${home}/reserve`]: "2.5 cores\n" })).toEqual([{ sharePercent: 50, coresKeptBack: 2.5, notifications: null }]);
    expect(settings({ [`${home}/share`]: "50\n" })).toEqual([{ sharePercent: 50, coresKeptBack: 1, notifications: null }]);
    expect(settings({})).toBeUndefined();
  });

  /** A call for each row of the list that no name of a file or of a kind of line makes by itself. */
  const MET: Readonly<Record<string, Asked>> = {
    "call of a command or a script": { door: "hooks/session-poker.sh" },
    "call with an input that is no event": { input: "not JSON" },
    "call that asks the script itself": { door: "hooks/stop.sh", args: ["--judge"] },
    "call that no listed event hears": { door: "hooks/session-start.sh", input: { hook_event_name: "SessionStart", source: "startup" } },
    "call with no session": { input: { session_id: undefined } },
    "call with a field that is damaged": { input: { tool_input: {} } },
    "call that starts a command of 2.x": { input: { tool_input: { command: "cd x && FOO=1 bash -x \"$P/hooks/session-poker.sh\" tick" } } },
    "call with a time limit of its own": { env: { BIONIC_DEADLINE_S: "1" } },
    "call that cites a permission by its number": { input: { tool_input: { command: "BIONIC_RULING=standing.1 git push" } } },
    "call that starts an agent with a page of 2.x": { door: "hooks/dispatch-preflight.sh", input: { tool_name: "Agent", tool_input: { description: "d", prompt: "<!-- brief: rendered 1 -->\nDo it.", subagent_type: "bionic:implementor" } } },
    "line that is not in the form of the log": { files: { ...LOGGED, [`${SEAL}/w.log`]: "step=4\n" } },
    "line with no time": { files: { [`${STATE}/sweeper-${SESSION}.state`]: "sweeper-ledger/v1|event=ack|name=T1\n" } },
    "line that lacks a member": { files: log("ev=dispatch") },
    "line with a commit that is not whole": { files: log("ev=ready|row=T1|commit=0123456") },
    "line with a name that is no id": { files: log("ev=dispatch|row=T 1") },
    "line that names an agent of no list": { files: log("ev=ruling|id=r1|writer=T1|shown=1") },
    "line step with no number": { files: log("ev=step|n=5b") },
    "line approval of a text that is gone": { files: log("ev=approval|key=step3|doc=1 2") },
    "line approval at a commit": { files: log(`ev=approval|key=release|head=${COMMIT}`) },
    "line approval of a criterion": { files: log("ev=approval|key=AC-1.1") },
    "line approval lifted from nothing": { files: log("ev=approval|key=standing.4|lifted=1") },
    "line cancel of a start": { files: log("ev=cancel|of=dispatch|row=T1") },
    "line cancel of another record": { files: log("ev=cancel|of=waiver|key=x") },
    "line raise of a limit that is gone": { files: log("ev=raise|allowance=nothing|to=3") },
    "line override of a setting that is gone": { files: log("ev=override|setting=nothing|value=3") },
    "line proof by an auditor": { files: log("ev=proof|kind=verdict|ac=AC-1.1") },
    "line proof of another kind": { files: log("ev=proof|kind=nothing") },
    "line ruling on a cause": { files: log("ev=ruling|id=c1|cause=record/review.md#1|text=once more") },
    "line ruling pushed": { files: log("ev=ruling|id=r1|writer=T1|pushed=1") },
    "line hand of another kind": { files: log("ev=hand|what=nothing") },
    "line tree removed": { files: log("ev=tree|row=T1|act=removed") },
    "line published part": { files: log("ev=published|part=pr") },
    "line of an unknown kind": { files: log("ev=nothing") },
    "member who wrote it": { files: log("ev=step|n=1") },
    "member how it was said": { files: log("ev=approval|key=step1") },
    "member time of a line": { files: { ...LOGGED, [`${SEAL}/w.log`]: "run/v1|ev=step|n=4\n" } },
    "member way of a landing": { files: log(`ev=published|row=T1|commit=${COMMIT}`) },
    "member commit of a landing": { files: log("ev=published|row=T1") },
    "member digest of a page that is gone": { files: log("ev=finding|ref=record/gone.md#1|to=fix") },
    "member words": { files: log("ev=instruct|act=given|id=I1") },
    "member the one orchestrator": { files: { ...log(`ev=bind|session=${OTHER}`), [`${STATE}/engaged-${SESSION}.state`]: `plan=${PLAN}\n` } },
    "member cause of a finding": { files: { ...log("ev=finding|ref=record/review.md#1|to=fix|why=x"), [PAGE]: "x" } },
    "member commit a worktree was made from": { files: log("ev=tree|row=T1|path=.worktrees/t1|branch=b|base=abc1234") },
    "member branch of a worktree": { files: log(`ev=tree|row=T1|path=.worktrees/t1|base=${COMMIT}`) },
    "member run of a worktree": { files: { [`${STATE}/engaged-${SESSION}.state`]: `plan=${PLAN}\n`, [`${STATE}/workspaces-${SESSION}.state`]: `workspace/v1|name=T1|path=/w/t1|branch=b|base=${COMMIT}|plan=none|at=${AT}\n` } },
    "member tool that does the job": { input: { tool_input: { command: "session-poker.sh tick" } } },
    "member criteria of a walk": { files: { ...log(`ev=proof|kind=walk|head=${COMMIT}|evidence=record/review.md`), [PAGE]: "x" } },
    "member step of evidence": { files: log("ev=proof|ac=AC-1.1") },
    "member version of bionic": { files: log() },
    "member call that started an agent": { files: roster(AGENT, AGENT.replace("name=T1", "name=T2")) },
    "member brief of an agent": { files: roster(AGENT) },
    "member event that was answered late": { files: { [`${STATE}/wall-late-${SESSION}.state`]: "n=1\n" } },
    "member commit before an agent started": { files: { [`${STATE}/preflight-${SESSION}.state`]: "kind=preflight-attestation\nwritten_at=1785790000\n" } },
    "member load before an agent started": { files: { [`${STATE}/preflight-${SESSION}.state`]: "kind=preflight-attestation\nwritten_at=1785790000\n" } },
    "member event name": { input: { hook_event_name: undefined } },
    "member tool name": { input: { tool_name: undefined } },
    "member working folder": { input: { cwd: undefined } },
    "member tool call": { input: { tool_use_id: undefined } },
    "member permission mode": { door: "hooks/permission-answer.sh", input: { hook_event_name: "PermissionRequest", permission_mode: undefined, tool_use_id: undefined } },
    "member turn held before": { door: "hooks/stop.sh", input: { hook_event_name: "Stop", tool_name: undefined, tool_input: undefined } },
    "file log of a plan that is not named": { files: { [`${SEAL}/w.log`]: "" } },
    "file state that is no plain file": { files: { [`${STATE}/engaged-${SESSION}.state`]: { link: "/elsewhere" } } },
    "file state in another form": { files: { [`${STATE}/preflight-${SESSION}.state`]: "old\n" } },
    "file state of an agent that was not started": { files: roster(AGENT.replace("identified", "refused")) },
    "file state of an agent's ended turn": { files: { [`${STATE}/roster-${SESSION}.state`]: `turn-end/v1|at=${AT}|name=T1|agent_id=a1|state=MET\n` } },
    "file state that closes no agent": { files: { [`${STATE}/sweeper-${SESSION}.state`]: `sweeper-ledger/v1|event=ack|name=T1|at=${AT}\n` } },
    "file state of a worktree of no run": { files: { [`${STATE}/workspaces-${SESSION}.state`]: `workspace/v1|name=T1|path=/w/t1|branch=b|base=${COMMIT}|plan=none|at=${AT}\n` } },
  };
  /** Where the kept files of a label of the list stand. */
  const PLACES: readonly (readonly [string, string])[] = [["bionic-seal/", `${SEAL}/`], ["tmp/", `${STATE}/`], ["home/", "/h/.claude/bionic/"], ["logs/", "/h/.claude/logs/"], [".bionic/", ".bionic/"], ["bionic-", ".git/worktrees/t1/bionic-"]];
  function callFor(what: string): Asked {
    const own = MET[what];
    if (own !== undefined) return own;
    const [about, ...name] = what.split(" ");
    if (about === "line") return { files: log(name[0] === "hand" ? `ev=hand|what=${String(name[1])}` : `ev=${name.join(" ")}`) };
    const file = name.join(" ").replaceAll("*", "x");
    const [label, place] = PLACES.find(([one]) => file.startsWith(one)) ?? ["", ""];
    return { files: { [`${place}${file.slice(label.length)}`]: "x\n" } };
  }

  test("each row of the list is met by a call, costs what it says and has its reason", () => {
    const list = listed();
    expect(list.length).toBeGreaterThan(100);
    expect(new Set(list.map(({ what }) => what)).size).toBe(list.length);
    expect(Object.keys(MET).filter((what) => !list.some((row) => row.what === what))).toEqual([]);
    for (const { what, costs, reason } of list) {
      const found = asked(callFor(what));
      expect([...found.noted, ...(found.carried ? [] : found.why)], what).toContain(what);
      expect(["call", "nothing", "stand-in"], what).toContain(costs);
      if (costs === "call") expect(found.carried, what).toBe(false);
      else expect(found.noted, what).toContain(what);
      expect(reason, what).toMatch(/^[A-Z0-9].*\.$/);
    }
  });

  test("a file of no kind 2.x has is named, and a command that only names a script of 2.x starts none", () => {
    expect(carried({ files: { [`${STATE}/scratch.txt`]: "", [`${SEAL}/stray`]: "" } }).strange).toEqual(["bionic-seal/stray", "tmp/scratch.txt"]);
    for (const command of ["git add hooks/session-poker.sh", "echo 'bash session-poker.sh'", "grep x session-poker.sh"]) expect(asked({ input: { tool_input: { command } } }).carried, command).toBe(true);
    for (const command of ["cd /w && bash session-poker.sh tick", "session-poker.sh tick > out", "session-poker.sh nosuch", "x=$(bash session-poker.sh tick)", "bash -c 'sh ./session-poker.sh tick'"]) expect(asked({ input: { tool_input: { command } } }).carried, command).toBe(false);
  });

  test("each action 2.x let the principal permit is the one the program lists, by the name it has there, in a command and in the log", () => {
    const names = ["gh pr merge", "pushes to the integration branch", "rewrites or deletes", "leaves the machine", "pushes a tag", "publishes", "changes protection", "changes the screen"].map((act) => {
      const typed = carried({ input: { tool_input: { command: `bash "/p/hooks/session-poker.sh" standing permit 'yes' --act '${act}' --on 'x'` } } }).sent["tool_input"];
      const [kept] = says(carried({ files: log(`ev=approval|key=standing.1|scope=act ${act} on x|said=yes|use=toolu_9`) }), RUN);
      const inCommand = typed !== null && typeof typed === "object" && "action" in typed ? typed.action : null;
      expect(kept, act).toMatchObject({ kind: "standing-permission-given", action: inCommand, object: "x" });
      return inCommand;
    });
    expect(names).toEqual(ACTION_TABLE.map(({ name }) => name));
  });

  test("a command line that only starts a script of 2.x is the call of the tool that does its job", () => {
    const cases: readonly (readonly [string, string, Readonly<Record<string, unknown>>])[] = [
      ["approve plan", "approval_record", { name: "plan" }],
      ["approve plan --undo", "approval_record", { name: "plan", undo: true }],
      ["approve raise overrun-code --to 400 --adds 0", "approval_raise", { allowance: "code", to: 400, adds: 0 }],
      ["approve size-room --to 3000", "approval_raise", { allowance: "landing-size", to: 3000 }],
      ["approve raise passes --to 4 --adds 10", "approval_raise", { allowance: "review-passes", to: 4, adds: 10 }],
      ["approve D2 --option 1", "decision_rule", { decision: "D2", option: 1 }],
      ["decisions rule D7 --option 1", "decision_rule", { decision: "D7", option: 1 }],
      ["decisions rule --all D2.3=2 D4.1=yes D5.1=1", "decision_rule", { each: [{ decision: "D2", round: 3, answer: 2 }, { decision: "D4", round: 1, answer: "yes" }, { decision: "D5", round: 1, answer: 1 }] }],
      ["decisions", "decision_list", {}],
      ["finding-move record/x.md#1 fix --why 'my word' --starter person", "finding_resolve", { finding: "record/x.md#1", resolution: "fix", why: "my word", byPrincipal: true }],
      ["finding-move record/x.md#1 fixed T4", "finding_link", { finding: "record/x.md#1", fixedBy: "T4" }],
      ["waive AC-1.1 --why 'no host'", "criterion_waive", { criterion: "AC-1.1", why: "no host" }],
      ["waive structure --why 'read by hand'", "review_waive", { kind: "structure", why: "read by hand" }],
      ["order lift", "run_continue", {}],
      ["order 'hold all'", "run_halt", { text: "hold all" }],
      ["judge 5 6", "run_advance", { steps: [5, 6], dryRun: true }],
      ["standing permit 'ship it' --act publishes --on 'npm publish'", "standing_permit", { text: "ship it", action: "publish", on: "npm publish" }],
      ["standing permit 'spend it' --act 'session-poker.sh approve raise live-spend' --on '--to 600'", "standing_permit", { text: "spend it", action: "session-poker.sh approve raise live-spend", on: "--to 600" }],
      ["standing give approval:release,deploy", "standing_approve-early", { names: ["release", "deploy"] }],
      ["release --by-hand https://code.invalid/7", "release_publish", { pullRequest: "https://code.invalid/7" }],
      ["task-add T5 --drop --why gone", "task_drop", { task: "T5", why: "gone" }],
      [`sitrep ${PLAN}`, "report_status", { run: NAME }],
    ];
    for (const [words, tool, given] of cases) {
      const found = carried({ input: { tool_input: { command: `bash "/p/hooks/session-poker.sh" ${words}` } } });
      expect([found.events, found.sent["tool_name"], found.sent["tool_input"]], words).toEqual([["before-bionic-tool"], `mcp__plugin_bionic_core__${tool}`, given]);
      expect(isToolName(tool) && readCall(tool, given).ok, `${tool} reads what it is given`).toBe(true);
    }
    // Digits that are no number to the tool stay a text, and so does a limit no tool has.
    for (const [words, given] of [["order 5", { text: "5" }], ["approve raise extra-cap --to 5", { allowance: "extra-cap", to: 5 }]] as const) {
      expect(carried({ input: { tool_input: { command: `session-poker.sh ${words}` } } }).sent["tool_input"], words).toEqual(given);
    }
    // What stands for itself in a form takes itself alone: a round follows a point.
    expect(asked({ input: { tool_input: { command: "session-poker.sh decisions rule --all D23=2" } } })).toMatchObject({ carried: false });
    const asking = carried({ door: "hooks/permission-answer.sh", input: { hook_event_name: "PermissionRequest", tool_input: { command: "session-poker.sh approve step1" } } });
    expect([asking.events, asking.sent["tool_input"]]).toEqual([["permission-request"], { name: "step1" }]);
    const after = { hook_event_name: "PostToolUse", tool_input: { command: "session-poker.sh approve step1" }, tool_response: { stdout: "done" } };
    expect(asked({ door: "hooks/execution-recorder.sh", input: after }).carried).toBe(false);
  });

  test.skipIf(!isRecorded)(`every recorded call of a hook is converted or has its reasons${NOT_RUN}`, () => {
    const recorded = contentsOf(RECORDINGS);
    const counts = new Map<string, number>();
    const count = (...of: readonly string[]): void => { counts.set(of.join("\t"), (counts.get(of.join("\t")) ?? 0) + 1); };
    const files = readdirSync(join(RECORDINGS, "calls"));
    for (const file of files) {
      const ofThisTest = converter(recorded.read);
      for (const line of lines(join(RECORDINGS, "calls", file))) {
        const call = JSON.parse(line) as RecordedCall;
        const found = ofThisTest(call);
        const [first = "converted"] = found.carried ? [] : found.why;
        if (found.carried) stored(found.changes);
        count("door", call.door, first);
        if (first !== "call of a command or a script") count("test", call.test, first);
        for (const what of new Set([...found.noted, ...(found.carried ? [] : found.why)])) count("met", what);
        for (const name of new Set(found.strange)) count("strange", name.replaceAll(/\d+/g, "#"));
      }
    }
    writeFileSync(join(process.env["BIONIC_SANDBOX_KEEP"] ?? "", "converted.tsv"), [...counts].map(([what, times]) => `${what}\t${String(times)}\n`).toSorted().join(""));
    expect(files.length).toBeGreaterThan(90);
    expect([...counts.keys()].filter((what) => what.endsWith("\tconverted")).length).toBeGreaterThan(0);
  }, 1_200_000);
});
