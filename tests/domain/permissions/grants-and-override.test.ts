// Who may call a tool, what a session may write and delete, a permission given beforehand, the answer to a permission request, and the
// override. What the shell answers to the same request is in tests/compare/permission.test.ts.
import "../../preload.ts";
import { describe, expect, test } from "bun:test";
import type { Requested } from "../../../payload/ts/core/calls.ts";
import { consult } from "../../../payload/ts/core/consult.ts";
import { type FactsShape, refuses } from "../../../payload/ts/core/rule.ts";
import { digestOf } from "../../../payload/ts/core/text/digest.ts";
import { isUnder } from "../../../payload/ts/core/text/paths.ts";
import { parseId } from "../../../payload/ts/core/ids.ts";
import { isCovered, maskCommand } from "../../../payload/ts/core/mask.ts";
import { type ActionsNamed, actionsNamed, actionsOf, type FoundAction, projectActions } from "../../../payload/ts/domain/permissions/actions.ts";
import type { AgentEntry } from "../../../payload/ts/domain/agents/types.ts";
import { callerRules, directingCallAsks, noYesAtThePromptInAutoMode, toolIsForItsCaller } from "../../../payload/ts/domain/permissions/callers.ts";
import { type Asker, type GrantPlaces, grantOf, requestedFiles } from "../../../payload/ts/domain/permissions/grants.ts";
import {
  type Asking, eachFileLiesInTheGrant, noGrantForBionicsOwnFiles, noGrantForPlaceNotFound, noGrantForSharedFolders, noGrantForWhatIsNotKnown, permissionRequestCanBeJudged, permissionRequestIsAnsweredBy, requestRules, reservedActionIsNotGranted,
} from "../../../payload/ts/domain/permissions/requests.ts";
import {
  keyNamed, keyOf, noOverrideOfWhatCannotBeShown, openedRefusalStillAsks, overrideIsAsked, overrideIsOffered, overrideRules, overrideStands, overrideWaitsForItsUseToBeKept, shortNameOf,
} from "../../../payload/ts/domain/permissions/override.ts";
import {
  permittedActionIsListed, permittedActionIsRecordedFirst, permittedThingIsOne, standingPermissionCovers, standingRules, standingWordIsThereToWithdraw, standingWordsAreOnOneLine,
} from "../../../payload/ts/domain/permissions/standing.ts";
import type { Caller, Override, StandingPermission } from "../../../payload/ts/domain/permissions/types.ts";
import { readCommand } from "../../../payload/ts/domain/shell-command/command-text.ts";
import { filesTouched } from "../../../payload/ts/domain/shell-command/files-touched.ts";
import type { FileAccess } from "../../../payload/ts/domain/shell-command/types.ts";
import { commandsRun } from "../../../payload/ts/domain/shell-command/where.ts";
import { wordings } from "../../../payload/ts/messages/rules/permissions.ts";
import { TABLE, TOOL_NAMES, type ToolName } from "../../../payload/ts/tool-calls/table.ts";
import { at, ruleCases } from "../../support/rule-cases.ts";
import { valueOf } from "../../support/value-of.ts";

const { rule, tried } = ruleCases();

// ---- who may call a tool

type Called = Parameters<typeof toolIsForItsCaller.decide>[0];
const ENTRY: AgentEntry = {
  at: at(0), agentCall: valueOf(parseId("tool-call", "c1")), name: "builder", role: "bionic:implementor", run: valueOf(parseId("run", "a")), task: valueOf(parseId("task", "T3")), worktree: null, brief: null,
  joined: null, state: { is: "working" }, moreTime: [], moreFiles: [], takenOver: [],
};
const CALLING = valueOf(parseId("session", "s1"));
const agentOf = (entry: AgentEntry | null): Caller => ({ is: "agent", session: CALLING, agent: valueOf(parseId("agent", "a1")), entry });
const ORCHESTRATOR: Caller = { is: "orchestrator", session: CALLING, run: valueOf(parseId("run", "a")) };
const [AGENT, UNLISTED] = [agentOf(ENTRY), agentOf(null)];
const OTHER: Caller = { is: "another-session", session: CALLING };
const NOBODY = { agent: null, task: null };
const called = (tool: ToolName, caller: Called["caller"], about: Partial<Called["about"]> = {}): Called => ({ tool, mayCall: TABLE[tool].mayCall, caller, about: { ...NOBODY, ...about } });

rule(toolIsForItsCaller, wordings["tool-is-for-its-caller"],
  [
    ["a tool of the orchestrator's that an agent calls", called("task_start", AGENT), { tool: "task_start", only: "orchestrator", by: "agent" }, ["task_start did nothing", "only the orchestrator of the run may call it", "an agent's"]],
    ["one that an agent calls that is on no list", called("task_start", UNLISTED), { tool: "task_start", only: "orchestrator", by: "agent-not-recorded" }, ["start is not recorded"]],
    ["one that another session calls", called("task_start", OTHER), { tool: "task_start", only: "orchestrator", by: "another-session" }, ["this session directs no open run"]],
    ["one that is called while it cannot be told who calls", called("task_start", null), { tool: "task_start", only: "orchestrator", by: "not-known" }, ["cannot be told who calls"]],
    ["more files for another agent", called("agent_add-files", AGENT, { agent: "reviewer" }), { tool: "agent_add-files", only: "orchestrator-or-own-agent", by: "agent" }, ["or the agent it is about may call it"]],
    ["the part of the release another task writes", called("release_write-part", AGENT, { task: "T4" }), { tool: "release_write-part", only: "orchestrator-or-own-agent", by: "agent" }, ["or the agent it is about may call it"]],
    ["a tool for an agent itself that names none", called("agent_add-files", AGENT), { tool: "agent_add-files", only: "orchestrator-or-own-agent", by: "agent" }, ["an agent's"]],
    ["one for an agent itself, of one that is on no list", called("agent_add-files", UNLISTED, { agent: "builder" }), { tool: "agent_add-files", only: "orchestrator-or-own-agent", by: "agent-not-recorded" }, ["start is not recorded"]],
    ["one for an agent itself that another session calls", called("agent_add-files", OTHER, { agent: "builder" }), { tool: "agent_add-files", only: "orchestrator-or-own-agent", by: "another-session" }, ["directs no open run"]],
    ["one for an agent itself while it cannot be told who calls", called("agent_add-files", null, { agent: "builder" }), { tool: "agent_add-files", only: "orchestrator-or-own-agent", by: "not-known" }, ["cannot be told who calls"]],
    ["the beginning of a run by an agent", called("run_bind", AGENT), { tool: "run_bind", only: "main-thread", by: "agent" }, ["only the main thread of any session may call it", "an agent's"]],
    ["the resuming of one while it cannot be told who calls", called("run_resume", null), { tool: "run_resume", only: "main-thread", by: "not-known" }, ["cannot be told who calls"]],
    ["a tool that writes to a run, of another session", called("landing_submit", OTHER), { tool: "landing_submit", only: "orchestrator-or-any-agent", by: "another-session" }, ["only the orchestrator of the run or an agent may call it"]],
    ["one that writes to a run while it cannot be told who calls", called("task_brief", null), { tool: "task_brief", only: "orchestrator-or-any-agent", by: "not-known" }, ["cannot be told who calls"]],
  ],
  [
    ["every tool of the orchestrator's that it calls", called("task_start", ORCHESTRATOR)],
    ["more files for the agent that calls", called("agent_add-files", AGENT, { agent: "builder" })], ["the part its own task writes", called("release_write-part", AGENT, { task: "T3" })], ["what is another agent's, of the orchestrator", called("agent_add-files", ORCHESTRATOR, { agent: "reviewer" })],
    ["the beginning of a run by a session that has none", called("run_bind", OTHER)], ["the resuming of one", called("run_resume", OTHER)],
    ["what writes to a run, of an agent", called("landing_submit", AGENT)], ["and of one that is on no list", called("landing_submit", UNLISTED)],
    ["what writes to no run, of another session", called("session_activate", OTHER)], ["and while it cannot be told who calls", called("session_activate", null)], ["what only reads, of another session", called("report_status", OTHER)], ["and while it cannot be told who calls", called("report_status", null)],
  ]);

const APPROVAL = { tool: "approval_record", does: "Records an approval.", shown: ['name: "plan"'], directs: true, typed: ["approve plan"] } as const;
const OWN_CALL = { ...APPROVAL, directs: false, typed: [] } as const;
rule(noYesAtThePromptInAutoMode, wordings["no-yes-at-the-prompt-in-auto-mode"],
  [
    ["an approval in auto mode", { called: APPROVAL, permission: "judged" }, { tool: "approval_record", typed: ["approve plan"] }, ["approval_record did nothing", "type exactly this", "approve plan"]],
    ["the answers to two decisions", { called: { ...APPROVAL, tool: "decision_rule", typed: ["D7: 2", "D8: yes"] }, permission: "judged" }, { tool: "decision_rule", typed: ["D7: 2", "D8: yes"] }, ["type exactly these", "D7: 2; D8: yes"]],
    ["what nothing they type stands for", { called: { ...APPROVAL, tool: "setup_run", typed: [] }, permission: "judged" }, { tool: "setup_run", typed: [] }, ["leave auto mode"]],
  ],
  [["the same where the principal is asked", { called: APPROVAL, permission: "asked" }], ["the same where Claude Code asks nothing of its own", { called: APPROVAL, permission: "never-asked" }], ["a call that directs nothing, in auto mode", { called: OWN_CALL, permission: "judged" }]]);
rule(directingCallAsks, wordings["directing-call-asks"],
  [
    ["a call that directs, with each argument on a line of its own", { called: { ...APPROVAL, shown: ['name: "plan"', 'says: "yes\\nname: release"'] } }, { does: "Records an approval.", given: ['name: "plan"', 'says: "yes\\nname: release"'] }, ["Do this on your word?", "Records an approval.", 'name: "plan"\nsays: "yes\\nname: release"']],
    ["one without an argument", { called: { ...APPROVAL, shown: [] } }, { does: "Records an approval.", given: [] }, ["Records an approval."]],
    ["one that holds a secret", { called: { ...APPROVAL, shown: ['text: "TOKEN=abcdef1234567890abcdef"'] } }, { does: "Records an approval.", given: ['text: "TOKEN=[masked]"'] }, ["[masked]"]],
  ],
  [["a call that directs nothing", { called: OWN_CALL }]]);

describe("the tools each caller is let through to", () => {
  const through = (caller: Called["caller"], about?: Partial<Called["about"]>): number => TOOL_NAMES.filter((name) => toolIsForItsCaller.decide(called(name, caller, about)) === null).length;
  test("the orchestrator to all, an agent to those for anyone and its own two, another session to what touches no run", () => {
    expect(through(ORCHESTRATOR)).toBe(TOOL_NAMES.length);
    expect([through(AGENT), through(AGENT, { agent: "builder" }), through(UNLISTED, { agent: "builder", task: "T3" })]).toEqual([43, 45, 43]);
    expect([through(OTHER), through(null)]).toEqual([32 + 7 + 2, 32 + 7]);
  });
  test("an agent whose entry has no name and no task has nothing of its own, and one that names another's beside its own asks for both", () => {
    expect(through(AGENT, { agent: "builder", task: "T4" })).toBe(43);
    const nameless = agentOf({ ...ENTRY, name: null, task: null });
    expect([through(nameless, { agent: "", task: "" }), through(nameless)]).toEqual([43, 43]);
  });
});

// ---- what a session may write and delete

const PLACES: GrantPlaces = { scratch: ["/s", "/tmp/one/"], record: "/p/.bionic/docs/record/a", run: ["/p/.worktrees/a", "/p/.bionic/docs/plans/a.plan.md"] };
const WRITING: Asker = { is: "writing-agent", worktree: "/p/.worktrees/T3" };
const readOnly = (report: string | null): Asker => ({ is: "read-only-agent", report });

describe("a grant", () => {
  test("nothing lies under itself, not even all there is", () => expect([isUnder("/", "/"), isUnder("/a", "/a"), isUnder("/", "/a"), isUnder("/a", "/a/b"), isUnder("/a", "/ab")]).toEqual([false, false, true, true, false]));
  const SCRATCH = ["/s", "/tmp/one"];
  test("the orchestrator has the run's places and the scratch folders, a session with no run only these", () => {
    const own = [...SCRATCH, "/p/.worktrees/a", "/p/.bionic/docs/plans/a.plan.md", "/p/.bionic/docs/record/a"];
    expect(grantOf({ is: "orchestrator" }, PLACES)).toEqual({ write: own, delete: own });
    expect(grantOf({ is: "session" }, PLACES)).toEqual({ write: SCRATCH, delete: SCRATCH });
  });
  test("a writing agent has its worktree and adds to the record, where it deletes nothing", () => {
    expect(grantOf(WRITING, PLACES)).toEqual({ write: [...SCRATCH, "/p/.worktrees/T3", "/p/.bionic/docs/record/a"], delete: [...SCRATCH, "/p/.worktrees/T3"] });
    expect(grantOf(WRITING, { ...PLACES, record: null }).write).toEqual([...SCRATCH, "/p/.worktrees/T3"]);
  });
  test("a reading agent writes the one file of its report, and that only under the record or a scratch folder", () => {
    expect(grantOf(readOnly("/p/.bionic/docs/record/a/r.md"), PLACES)).toEqual({ write: [...SCRATCH, "/p/.bionic/docs/record/a/r.md"], delete: SCRATCH });
    for (const report of [null, "/p/r.md", "/p/.bionic/docs/record/a", "/p/.bionic/docs/record/ab/r.md", "/p/.bionic/docs/record/a/../r.md"]) expect(grantOf(readOnly(report), PLACES)).toEqual({ write: SCRATCH, delete: SCRATCH });
  });
  test("a place that is no folder of its own grants nothing", () => {
    for (const place of ["/", "//", "a", "", "/p/../q", "/p/.."]) expect(grantOf({ is: "session" }, { ...PLACES, scratch: [place] })).toEqual({ write: [], delete: [] });
    expect(grantOf({ is: "session" }, { ...PLACES, scratch: ["/s", "/s/", "/s/."] })).toEqual({ write: ["/s"], delete: ["/s"] });
  });
});

// ---- the answer to a permission request

const readOf = (raw: string, folder = "/w") => {
  const run = commandsRun(readCommand({ raw }), { folder, variables: { HOME: "/home/a" } });
  return { text: { raw }, run, files: filesTouched(run) };
};
const command = (raw: string): Requested => ({ of: "call", call: { kind: "shell-command", command: { raw }, background: false, timeLimitMs: null } });
const write = (path: string): Requested => ({ of: "call", call: { kind: "file-write", path, change: { how: "notebook-cell" } } });
const LISTED = projectActions([{ command: "deploy.sh --live", class: "public", question: "Put it live?" }], []);
const PLACE = { branch: "feature", branches: new Set(["feature", "work"]), tags: new Set(["v1"]), settings: [] };
const named = (raw: string, folder?: string): ActionsNamed => actionsNamed(readOf(raw, folder), LISTED);
const actionsIn = (raw: string): readonly FoundAction[] => {
  const one = named(raw);
  return actionsOf(one, { places: one.pushes.map(() => PLACE), integrationBranch: "work", changesSettings: false });
};

describe("the files of a request", () => {
  const files = (request: Requested) => requestedFiles(request, null);
  const filesOf = (raw: string, touched = readOf(raw).files) => requestedFiles(command(raw), touched);
  test("a tool for files touches the one it names", () => {
    expect(files(write("/a"))).toEqual({ accesses: [{ access: "write", path: "/a", whole: false }], notKnown: [] });
    expect(files({ of: "file-read", path: "/a" })).toEqual({ accesses: [{ access: "read", path: "/a", whole: false }], notKnown: [] });
    for (const request of [write(""), { of: "file-read", path: "" }] as const) expect(files(request)).toEqual({ accesses: [], notKnown: [{ why: "no-file", part: "" }] });
  });
  test("a command touches what its text says, and each part it cannot tell is said with its secrets covered", () => {
    expect(filesOf("rm /a > b")).toEqual({ accesses: readOf("rm /a > b").files.accesses, notKnown: [] });
    expect(filesOf("make a").notKnown).toEqual([{ why: "program-not-known", part: "make a" }]);
    const [told] = filesOf(`deploy --token=${"k".repeat(30)}`).notKnown;
    expect(told?.part).toContain("--token=");
    expect(told?.part).not.toContain("kkkk");
    expect(filesOf(`make ${"a b ".repeat(100)}`).notKnown[0]?.part).toHaveLength(200);
  });
  test("one that is empty, too long or of too many files is not known at all", () => {
    expect(filesOf("")).toEqual({ accesses: [], notKnown: [{ why: "no-command", part: "" }] });
    const long = `rm /a #${"a ".repeat(40_000)}`;
    expect(filesOf(long, readOf("rm /a").files)).toMatchObject({ accesses: [], notKnown: [{ why: "command-too-long" }] });
    const exactly = (length: number) => filesOf("rm /a #".padEnd(length, "a"), readOf("rm /a").files).notKnown;
    expect([exactly(65_536), exactly(65_537)]).toMatchObject([[], [{ why: "command-too-long" }]]);
    const many = (count: number): string => `rm ${Array.from({ length: count }, (_, at) => `/s/${at}`).join(" ")}`;
    expect(filesOf(many(201))).toMatchObject({ accesses: [], notKnown: [{ why: "too-many-files" }] });
    expect(filesOf(many(200)).accesses).toHaveLength(200);
    // What is in doubt counts as well.
    expect(filesOf(`${many(199)}; rm $X; rm $Y`)).toMatchObject({ accesses: [], notKnown: [{ why: "too-many-files" }] });
  });
  test("a command that nobody read is not known, and one that is too long need not be read", () => {
    expect(files(command("rm /a"))).toEqual({ accesses: [], notKnown: [{ why: "not-understood", part: "rm /a" }] });
    expect(files(command("a".repeat(65_537)))).toMatchObject({ accesses: [], notKnown: [{ why: "command-too-long" }] });
  });
  test("what another tool does is not known", () => {
    for (const [request, part] of [[{ of: "other", tool: "WebFetch" }, "WebFetch"], [{ of: "call", call: { kind: "task-stop", target: "a1" } }, "task-stop"], [{ of: "bionic-tool", call: { tool: "run_bind", arguments: {} } }, "run_bind"], [{ of: "question" }, "question"]] as const)
      expect(files(request)).toEqual({ accesses: [], notKnown: [{ why: "tool-not-known", part }] });
  });
});

const LEAD: Asker = { is: "orchestrator" };
/** A request with the places of its files. Each lies where it is named, but for those that are said otherwise. */
const asking = (request: Requested | string, asker: Asker = LEAD, lies: Readonly<Record<string, string | null>> = {}): Asking => {
  const read = typeof request === "string" ? readOf(request) : null;
  const { accesses, notKnown } = requestedFiles(typeof request === "string" ? command(request) : request, read?.files ?? null);
  const touched = accesses.map((one: FileAccess) => ({ ...one, lies: one.path in lies ? (lies[one.path] ?? null) : one.path }));
  return { asker, grant: grantOf(asker, PLACES), command: read?.run ?? null, touched, notKnown, home: "/home/a", project: "/p", own: ["/p/.git/bionic-3", "/p/.bionic/state", "/home/a/.claude/bionic-3"], shared: ["/p/.bionic", "/p/.worktrees"] };
};
const granted = (asker: Asker) => grantOf(asker, PLACES);
const said = (by: Asker, more = 0) => ({ by: by.is, ...granted(by), more });
const SESSION: Asker = { is: "session" };

const answered: Parameters<typeof permissionRequestIsAnsweredBy.decide>[0] = { isActive: true, isOn: true, permission: "never-asked", requested: "call", actions: [], unread: null, changesSettings: false, standing: null, isAgent: false };
const PROMPT = { how: "permission-prompt", call: valueOf(parseId("tool-call", "toolu_1")) } as const;
const PERMISSION: StandingPermission = { at: at(0), permission: valueOf(parseId("permission", "3")), action: "push-tag", object: "git push origin v1", words: null, direction: PROMPT };
test("who answers a permission request", () => {
  tried.add(permissionRequestIsAnsweredBy.name);
  const by = (change: Partial<typeof answered>): string => permissionRequestIsAnsweredBy.decide({ ...answered, ...change });
  expect([by({}), by({ permission: "judged" }), by({ isAgent: true })]).toEqual(["the-grant", "the-grant", "the-grant"]);
  expect([by({ isActive: false }), by({ isOn: false }), by({ permission: "asked" }), by({ requested: "question" }), by({ requested: "bionic-tool" }), by({ changesSettings: true })]).toEqual(Array(6).fill("the-principal"));
  expect([by({ actions: actionsIn("git push origin v1") }), by({ actions: actionsIn("git push origin feature") }), by({ unread: named("$X push").unread })]).toEqual(Array(3).fill("the-principal"));
  expect(by({ actions: actionsIn("git push origin v1"), standing: PERMISSION })).toBe("the-permission");
  // A permission lets through what the principal's own session does. It is no agent's, and where they chose to be asked it answers nothing.
  for (const change of [{ isAgent: true }, { permission: "asked" }, { isOn: false }, { isActive: false }] as const) expect(by({ actions: actionsIn("git push origin v1"), standing: PERMISSION, ...change })).toBe("the-principal");
});

rule(permissionRequestCanBeJudged, wordings["permission-request-can-be-judged"],
  [
    ["what nobody could read", { because: "request-not-read", fault: "no tool" }, { because: "request-not-read", fault: "no tool" }, ["denied", "no tool"]], ["one of an agent on no list", { because: "agent-not-recorded", fault: "a1" }, { because: "agent-not-recorded", fault: "a1" }, ["a1", "start is not recorded"]],
    ["one while the session's record is not read", { because: "record-not-read", fault: "EACCES" }, { because: "record-not-read", fault: "EACCES" }, ["EACCES"]], ["one while the run is not read", { because: "run-not-read", fault: "line 3" }, { because: "run-not-read", fault: "line 3" }, ["line 3"]],
    ["one in a project that is not found", { because: "project-not-found", fault: "/p" }, { because: "project-not-found", fault: "/p" }, ["/p"]],
  ],
  [["one of which all is known", null]]);

const reserves = (raw: string): string | null => reservedActionIsNotGranted.decide(asking(raw))?.category ?? null;
rule(reservedActionIsNotGranted, wordings["reserved-action-is-not-granted"],
  [
    ["a push", asking("git push origin feature"), { category: "leaves-the-machine", by: "orchestrator" }, ["leaves this machine", "Tell the user"]], ["a key that is read", asking("cat ~/.ssh/id_rsa", WRITING), { category: "credentials", by: "writing-agent" }, ["credentials", "Tell the orchestrator"]],
    ["a change of a cluster", asking("kubectl apply -f a"), { category: "production-infrastructure", by: "orchestrator" }, ["runs for others"]], ["a bill that is asked for", asking("aws ce get-cost-and-usage"), { category: "billing", by: "orchestrator" }, ["costs or is billed"]],
    ["a key a tool reads", asking({ of: "file-read", path: "/home/a/.npmrc" }, SESSION), { category: "credentials", by: "session" }, ["credentials"]],
    ["what is called one and leads elsewhere", asking({ of: "file-read", path: "/home/a/.netrc" }, SESSION, { "/home/a/.netrc": "/s/a" }), { category: "credentials", by: "session" }, ["credentials"]],
    ["what only leads to one", asking({ of: "file-read", path: "/s/a" }, SESSION, { "/s/a": "/home/a/.netrc" }), { category: "credentials", by: "session" }, ["credentials"]],
  ],
  [["a command on the project's files", asking("rm /s/a")], ["a file with such a name in another place of it", asking("cat /s/a.ssh/b /s/env /s/.envy")], ["what the code host is only asked of its runs", asking("gh run view 5")], ["the install of a package", asking("npm install a")]]);
test("what each category takes in", () => {
  const CASES: Readonly<Record<string, readonly string[]>> = {
    "leaves-the-machine": [
      "git push", "git send-pack a", "bash -c 'git push origin a'", "git subtree push --prefix a b c", "gh pr view 5", "gh issue list", "gh release download v1", "gh repo view", "gh api repos/o/r", "GH pr view 5", "gh secret set A", "gh gist create a", "npm publish", "npm owner add a b", "cargo publish",
      "git PUSH", "git SUBTREE push --prefix a b c", "gem push a", "twine upload a", "python3 -m twine upload a", "env A=1 npx npm publish", "ls; git push",
    ],
    "credentials": [
      "cat /x/.aws/credentials", "cat a/.env", "cat a/.env.local", "rm /home/a/.SSH/b", "tool --key=/a/.ssh/id", "cp a ~/.docker/config.json", "gh auth token", "security find-generic-password -s a", "npm login", "npm token list", "cargo login", "gem signin", "grep -r a ~", "grep -r a /", "grep -r a ~/.config",
      "ls ~/.ssh/", "ls > .git-credentials", "tool --env-file=.env", "tool .netrc/", "KEY=/a/.ssh/id make", "env -C /a/.ssh make", "grep -r a /",
    ],
    "production-infrastructure": ["terraform plan", "vercel", "gcloud a", "az vm list", "aws s3 ls", "KUBECTL get a"],
    "billing": ["aws budgets describe-budgets", "gcloud billing accounts list", "az consumption usage list"],
    "none": ["git status", "git subtree pull", "gh status", "gh run list", "gh search repos a", "gh", "npm ci", "npm run publish", "echo git push", "grep -r a .", "grep a ~/b", "ls ~", "cat a.env", "cat .envrc", "make kubectl"],
  };
  for (const [category, commands] of Object.entries(CASES)) expect(commands.map((one) => [one, reserves(one) ?? "none"])).toEqual(commands.map((one) => [one, category]));
  // A path that goes up is judged by where it really lies. Where that was not found, nothing of it is read.
  for (const [lies, category] of [["/s/b", undefined], ["/home", "credentials"], [null, undefined]] as const) expect(reservedActionIsNotGranted.decide(asking("ls -R /s/../b", LEAD, { "/s/../b": lies }))?.category).toBe(category);
  // Where the home is not known, whatever is read with all under it may hold a key.
  expect(reservedActionIsNotGranted.decide({ ...asking("grep -r a ."), home: null })?.category).toBe("credentials");
});

rule(noGrantForBionicsOwnFiles, wordings["no-grant-for-bionics-own-files"],
  [
    ["a write into the state folder", asking("touch /p/.bionic/state/a"), { path: "/p/.bionic/state/a", access: "write", ...said(LEAD) }, ["/p/.bionic/state/a", "only its own tools", "/p/.worktrees/a"]], ["the removal of what holds it", asking("rm /p/.bionic"), { path: "/p/.bionic", access: "delete", ...said(LEAD) }, ["/p/.bionic"]],
    ["a place that leads into the store", asking("touch /s/a /x", WRITING, { "/s/a": "/p/.git/bionic-3/b" }), { path: "/p/.git/bionic-3/b", access: "write", ...said(WRITING, 1) }, ["/p/.git/bionic-3/b", "1 more", "Tell the orchestrator"]],
    ["the folder itself", asking("touch /p/.bionic/state"), { path: "/p/.bionic/state", access: "write", ...said(LEAD) }, ["/p/.bionic/state"]],
    ["one of which nobody knows where it leads", asking("touch /p/.bionic/state/a", LEAD, { "/p/.bionic/state/a": null }), { path: "/p/.bionic/state/a", access: "write", ...said(LEAD) }, ["/p/.bionic/state/a"]],
  ],
  [["what is read there", asking("cat /p/.bionic/state/a")], ["a write beside it", asking("touch /p/.bionic/states")], ["a write to what holds it", asking("touch /p/.bionic")]]);
rule(noGrantForWhatIsNotKnown, wordings["no-grant-for-what-is-not-known"],
  [
    ["a program nobody knows", asking("make a"), { why: "program-not-known", part: "make a", ...said(LEAD) }, ["make a", "/s"]], ["a path only the shell knows, beside two others", asking("rm $B /x /y", WRITING), { why: "known-only-when-run", part: "$B", ...said(WRITING, 2) }, ["$B", "2 more"]],
    ["another tool", asking({ of: "other", tool: "WebFetch" }, SESSION), { why: "tool-not-known", part: "WebFetch", ...said(SESSION) }, ["WebFetch"]], ["a tool for files that names none", asking(write("")), { why: "no-file", part: "", ...said(LEAD) }, ["names no file"]],
    ["a command that is empty", asking(""), { why: "no-command", part: "", ...said(LEAD) }, ["names no command"]],
  ],
  [["a command that is read whole", asking("rm /x")], ["one that touches nothing", asking("true")]]);
rule(noGrantForPlaceNotFound, wordings["no-grant-for-a-place-not-found"],
  [["a path that leads nobody knows where", asking("touch /s/a", LEAD, { "/s/a": null }), { path: "/s/a", access: "write", ...said(LEAD) }, ["/s/a", "whole path"]], ["the removal of one", asking("rm /s/a/../b", WRITING, { "/s/a/../b": null }), { path: "/s/a/../b", access: "delete", ...said(WRITING) }, ["/s/a/../b"]]],
  [["one that was found", asking("touch /s/a")], ["one that is only read", asking("cat /s/a", LEAD, { "/s/a": null })], ["what goes to a device", asking("echo a > /dev/null", LEAD, { "/dev/null": null })]]);
rule(noGrantForSharedFolders, wordings["no-grant-for-shared-folders"],
  [
    ["a file of the project's git folder", asking("touch /p/.git/config"), { path: "/p/.git/config", access: "write", because: "git", ...said(LEAD) }, ["/p/.git/config", "git keeps"]], ["the removal of the project", asking("rm /p"), { path: "/p", access: "delete", because: "holds-the-project", ...said(LEAD) }, ["whole project"]],
    ["the removal of what the project stands in", asking("rm /"), { path: "/", access: "delete", because: "holds-the-project", ...said(LEAD) }, ["whole project"]],
    ["a shared folder of a project that is itself in the grant", { ...asking("touch /p/.worktrees/b/c; rm /p/.Worktrees/d/e", WRITING), grant: { write: ["/p"], delete: ["/p"] } }, { path: "/p/.worktrees/b/c", access: "write", because: "shared", by: "writing-agent", write: ["/p"], delete: ["/p"], more: 1 }, ["/p/.worktrees/b/c", "every run of the project", "1 more"]],
  ],
  [["the one file of a report", asking("touch /p/.bionic/docs/record/a/r.md", readOnly("/p/.bionic/docs/record/a/r.md"))], ["what the run has there", asking("touch /p/.worktrees/a/b; rm /p/.bionic/docs/record/a/b")], ["what lies outside of it all", asking("touch /x")], ["another project's", asking("touch /q/.git/a")], ["a write to the project's own folder", asking("touch /p")]]);
rule(eachFileLiesInTheGrant, wordings["each-file-lies-in-the-grant"],
  [
    ["a write outside", asking("touch /x", WRITING), { path: "/x", access: "write", because: "outside", ...said(WRITING) }, ["/x is outside", "/p/.worktrees/T3", "delete under"]], ["one beside a folder with such a name", asking("touch /p/.worktrees/T33/a", WRITING), { path: "/p/.worktrees/T33/a", access: "write", because: "outside", ...said(WRITING) }, ["T33"]],
    ["the removal of a folder of the grant", asking("rm /s"), { path: "/s", access: "delete", because: "the-folder-itself", ...said(LEAD) }, ["what is in it may go"]], ["the removal of what may only be added to", asking("rm /p/.bionic/docs/record/a/b", WRITING), { path: "/p/.bionic/docs/record/a/b", access: "delete", because: "may-only-add", ...said(WRITING) }, ["only add to"]],
    ["a removal outside", asking("rm /x", SESSION), { path: "/x", access: "delete", because: "outside", ...said(SESSION) }, ["/x is outside", "ask the user"]],
    ["a file that leads out of it", asking("echo a > /s/a", LEAD, { "/s/a": "/x" }), { path: "/x", access: "write", because: "outside", ...said(LEAD) }, ["/x is outside", "You may write and delete under /s, /tmp/one, /p/.worktrees/a, /p/.bionic/docs/plans/a.plan.md and /p/.bionic/docs/record/a."]],
    ["any write where nothing is granted", { ...asking("touch /x"), grant: { write: [], delete: [] } }, { path: "/x", access: "write", because: "outside", by: "orchestrator", write: [], delete: [], more: 0 }, ["Nothing is granted"]],
    ["the report of an agent that only reads", asking("rm /p/.bionic/docs/record/a/r.md", readOnly("/p/.bionic/docs/record/a/r.md")), { path: "/p/.bionic/docs/record/a/r.md", access: "delete", because: "may-only-add", ...said(readOnly("/p/.bionic/docs/record/a/r.md")) }, ["only add to"]],
  ],
  [["what lies in it", asking("mkdir -p /s/a; rm /s/b /tmp/one/c; cp /x /s")], ["what is read outside", asking("cat /x")], ["what goes to a device", asking("echo a > /dev/null 2> /dev/fd/2; tee /dev/tty /dev/stdout /dev/stderr")]]);
test("what only looks like a device is a file", () => {
  for (const path of ["/dev/disk0", "/dev/fd/a", "/dev/fd/", "/dev/nullx"]) expect(eachFileLiesInTheGrant.decide(asking(write(path)))?.because).toBe("outside");
  expect(eachFileLiesInTheGrant.decide(asking("rm /dev/null"))?.because).toBe("outside");
});

// ---- a permission given beforehand

const permission = (number: string, action: string, object: string): StandingPermission => ({ ...PERMISSION, permission: valueOf(parseId("permission", number)), action, object });
const covered = (raw: string, permissions: readonly StandingPermission[], folder = "/w"): string | null => {
  const { run } = readOf(raw, folder);
  const one = named(raw, folder);
  return standingPermissionCovers.decide({ permissions, actions: actionsIn(raw), unread: one.unread, misstated: one.misstated, run, root: "/w" })?.permission ?? null;
};
test("the permission that covers a command", () => {
  tried.add(standingPermissionCovers.name);
  const TAG = permission("7", "push-tag", "git push origin v1");
  const MERGE = permission("2", "merge", "gh pr merge 5 --squash at 1234567890ab");
  const all = [TAG, permission("10", "push-tag", "git push origin v1"), MERGE, permission("4", "deploy.sh --live", "deploy.sh --live"), permission("5", "push-to-integration-branch", "git push on work")];
  expect(covered("git push origin v1", all)).toBe("7");
  expect(covered("git push origin v1", all.toReversed())).toBe("7");
  expect(covered("git push origin v1 2>&1", all)).toBe("7");
  expect(covered("deploy.sh --live", all)).toBe("4");
  expect(covered("gh pr merge 5 --squash --match-head-commit 1234567890ab1234567890ab1234567890ab1234", all)).toBe("2");
  const NOT: readonly (readonly [string, string])[] = [
    ["another thing", "git push origin v2"], ["an option more", "git push --follow-tags origin v1"], ["another folder", "cd /x && git push origin v1"], ["what it stands beside", "git push origin v1; ls"], ["what it stands before", "git push origin v1 && git push origin v1"], ["a value for its environment", "GIT_DIR=/x git push origin v1"],
    ["a program that starts it", "sudo git push origin v1"], ["a shell that starts it", "bash -c 'git push origin v1'"], ["a loop", "for a in b; do git push origin v1; done"], ["a file it writes too", "git push origin v1 > /x"], ["the end of a pipe", "echo a | git push origin v1"], ["what runs on", "git push origin v1 &"],
    ["what another command says first", "git push origin v1 $(ls)"], ["what may send more", "git push origin v1 $X"], ["a merge at another commit", "gh pr merge 5 --squash --match-head-commit ffffffffffff1234567890ab1234567890ab1234"], ["a merge at any", "gh pr merge 5 --squash"], ["a free command", "git status"], ["what is turned round", "! git push origin v1"],
  ];
  for (const [what, raw] of NOT) expect([what, covered(raw, all)]).toEqual([what, null]);
  expect(covered("git push origin v1", all, "/x")).toBeNull();
  expect(covered("git push origin v1", [permission("1", "publish", "git push origin v1")])).toBeNull();
  // A push of a branch it does not name is the one of the branch it stands on.
  expect([covered("git push", [permission("1", "push", "git push on feature")]), covered("git push", [permission("1", "push", "git push")])]).toEqual(["1", null]);
  expect(covered("gh pr merge 5", [permission("1", "merge", "gh pr merge 5")])).toBeNull();
  // What else is known of the command holds it back: a second action, a push that may send more, a part nobody can read, and a row that is stated wrong.
  const [tag] = actionsIn("git push origin v1");
  if (tag === undefined) throw new Error("the push of a tag is no action");
  const facts = { permissions: all, actions: [tag], unread: null, misstated: null, run: readOf("git push origin v1", "/w").run, root: "/w" };
  const HELD = [{}, { actions: [tag, tag] }, { actions: [{ ...tag, notes: ["may-send-more"] as const }] }, { unread: { why: "is-fed", named: "sh" } as const }, { misstated: "deploy.sh" }];
  expect(HELD.map((more) => standingPermissionCovers.decide({ ...facts, ...more })?.permission ?? null)).toEqual([TAG.permission, null, null, null, null]);
  // A part that is covered stands for any secret, so a thing that holds one is no one thing.
  const secret = `gh api -X POST repos/o/r/hooks -f token=${"k".repeat(36)}`;
  expect(isCovered(actionsIn(secret)[0]?.command ?? "")).toBe(true);
  expect(covered(secret, [permission("1", actionsIn(secret)[0]?.name ?? "", actionsIn(secret)[0]?.command ?? "")])).toBeNull();
});
rule(permittedActionIsListed, wordings["permitted-action-is-listed"],
  [["what never asks", { action: "push", own: LISTED }, { action: "push", listed: ["merge", "push-to-integration-branch", "rewrite-or-delete", "change-code-host", "push-tag", "publish", "change-protection", "change-permission-settings", "deploy.sh --live"] }, ["“push”", "push-tag, publish"]], ["a command of the project's that is stated wrong", { action: "wipe.sh", own: projectActions([], [{ line: 1, key: "screen-commands", how: "not-a-value", part: "wipe.sh", words: "wipe.sh" }]) }, { action: "wipe.sh", listed: ["merge", "push-to-integration-branch", "rewrite-or-delete", "change-code-host", "push-tag", "publish", "change-protection", "change-permission-settings"] }, ["“wipe.sh”"]]],
  [["one of the table", { action: "publish", own: [] }], ["one of the project's", { action: "deploy.sh --live", own: LISTED }]]);
/** A command as it is kept, with the secret in it covered. */
const KEPT = maskCommand({ raw: `gh api -f token=${"k".repeat(36)}` });
const thing = (on: string, text = "yes, that one") => ({ action: "push-tag", on, text });
rule(permittedThingIsOne, wordings["permitted-thing-is-one"],
  [
    ["a variable", thing("git push origin $TAG"), { on: "git push origin $TAG", because: "filled-in" }, ["$TAG", "one thing"]], ["a pattern", thing("git push origin 'v*'"), { on: "git push origin 'v*'", because: "filled-in" }, ["one thing"]], ["what a command says", thing("git push origin `a`"), { on: "git push origin `a`", because: "filled-in" }, ["one thing"]],
    ["two lines", thing("a\nb"), { on: "a\nb", because: "lines" }, ["one line"]], ["a secret", thing(KEPT), { on: KEPT, because: "covered" }, ["secret"]], ["one more than is shown at once", thing("a".repeat(300 - "push-tag  ".length), ""), { on: "a".repeat(300 - "push-tag  ".length), because: "too-long" }, ["shown whole"]], ["words that are that long", thing("a", "b".repeat(300)), { on: "a", because: "too-long" }, ["shown whole"]],
  ],
  [["one thing", thing("git push origin v1")], ["a merge at its commit", thing("gh pr merge 5 at 1234567890ab")], ["the longest that is shown whole", thing("a".repeat(299 - "push-tag  ".length), "")]]);
rule(standingWordsAreOnOneLine, wordings["standing-words-are-on-one-line"],
  [["two lines", { words: "a\nb" }, { words: "a\nb" }, ["not on one line"]], ["a line that is ended as another system ends one", { words: "a\r\nb" }, { words: "a\r\nb" }, ["not on one line"]], ["a line that goes back to its beginning", { words: "a\rb" }, { words: "a\rb" }, ["not on one line"]], ["a tab", { words: "a\tb" }, { words: "a\tb" }, ["no tab"]]],
  [["one line", { words: "try it once more, and then not again" }]]);
rule(standingWordIsThereToWithdraw, wordings["standing-word-is-there-to-withdraw"],
  [["a number that is not there", { number: 4, given: [1, 3] }, { number: 4, given: ["1", "3"] }, ["4", "1, 3"]], ["any where none stands", { number: 1, given: [] }, { number: 1, given: [] }, ["none"]]],
  [["one that stands", { number: 3, given: [1, 3] }]]);
rule(permittedActionIsRecordedFirst, wordings["permitted-action-is-recorded-first"],
  [["what could not be recorded", { permission: PERMISSION, change: { gave: "failed", why: "ENOSPC" } }, { permission: "3", fault: "ENOSPC" }, ["did not run", "ENOSPC"]], ["what another was first at", { permission: PERMISSION, change: { gave: "name-taken" } }, { permission: "3", fault: "name-taken" }, ["did not run", "could not be recorded (name-taken)"]]],
  [["what was recorded", { permission: PERMISSION, change: { gave: "done" } }], ["what has no permission", { permission: null, change: null }]]);

// ---- the override

const COMMIT = valueOf(parseId("commit", "1234567890ab1234567890ab1234567890ab1234"));
const HERE = valueOf(parseId("session", "s1"));
const ACTION = { kind: "shell-command", digest: digestOf("git push origin main") } as const;
const refusing = <const Name extends string>(name: Name, override: "allowed" | "never", measuredAfresh: readonly "free"[] = []) => refuses({ name, decides: "", appliesTo: "shell-command", override, measuredAfresh, decide: (): { readonly branch: string; readonly free: number } | null => null });
const PUSH = refusing("push", "allowed", ["free"]);
const SQL = refusing("sql", "allowed");
const FIXED = refusing("fixed", "never");
const ASKED_OF = [PUSH, SQL, FIXED];
const refusal = <const Name extends string>(name: Name, facts: FactsShape = { branch: "main", free: 1 }) => ({ rule: name, facts });

describe("the key of an override", () => {
  const key = keyOf([refusal("push"), refusal("sql")], ASKED_OF, ACTION);
  test("holds the rules in their order, the action, and the facts that stay", () => {
    expect(key).toMatchObject({ rules: ["push", "sql"], action: ACTION });
    expect(keyOf([refusal("push", { branch: "main", free: 2 }), refusal("sql")], ASKED_OF, ACTION)).toEqual(key);
    for (const other of [
      keyOf([refusal("sql"), refusal("push")], ASKED_OF, ACTION), keyOf([refusal("push")], ASKED_OF, ACTION), keyOf([refusal("push", { branch: "master", free: 1 }), refusal("sql")], ASKED_OF, ACTION),
      keyOf([refusal("push"), refusal("sql", { branch: "main", free: 2 })], ASKED_OF, ACTION), keyOf([refusal("push"), refusal("sql")], ASKED_OF, { ...ACTION, digest: digestOf("git push origin master") }), keyOf([refusal("push"), refusal("sql")], ASKED_OF, { ...ACTION, kind: "file-write" }),
    ]) expect(other).not.toEqual(key);
  });
  test("there is none where nothing was refused, or one of the refusals may not be passed", () => {
    expect(keyOf([], ASKED_OF, ACTION)).toBeNull();
    expect(keyOf([refusal("push"), refusal("fixed")], ASKED_OF, ACTION)).toBeNull();
    expect(keyOf([refusal("push"), refusal("nobody")], ASKED_OF, ACTION)).toBeNull();
  });
  test("is known by a short name", () => {
    if (key === null) throw new Error("no key");
    const other = keyOf([refusal("push")], ASKED_OF, ACTION);
    if (other === null) throw new Error("no other key");
    expect(shortNameOf(key)).toMatch(/^push\.[0-9a-f]{12}$/);
    expect(shortNameOf(other)).not.toBe(shortNameOf(key));
    expect(keyNamed(shortNameOf(key), [other, null, key])).toEqual(key);
    expect(keyNamed("push", [other, key])).toBeNull();
  });
});

const KEY = keyOf([refusal("push")], ASKED_OF, ACTION);
if (KEY === null) throw new Error("no key");
const given = (change: Partial<Override> = {}): Override => ({ at: at(1), session: HERE, key: KEY, commit: COMMIT, direction: PROMPT, used: null, ...change });
test("which override stands", () => {
  tried.add(overrideStands.name);
  const asked = { overrides: [given()], key: KEY, session: HERE, commit: COMMIT, isDryRun: false };
  const USED = { at: at(2), core: { pid: 1, startedAt: at(0) }, session: HERE, call: PROMPT.call, key: KEY };
  expect(overrideStands.decide(asked)).toEqual(given());
  expect(overrideStands.decide({ ...asked, overrides: [given({ used: USED }), given({ at: at(5) })] })).toEqual(given({ at: at(5) }));
  const NOT: Readonly<Record<string, Partial<typeof asked> | { readonly commit: null } | { readonly key: null }>> = {
    "none": { overrides: [] }, "used": { overrides: [given({ used: USED })] }, "of another session": { session: valueOf(parseId("session", "s2")) }, "at another commit": { commit: valueOf(parseId("commit", "f".repeat(40))) },
    "of another refusal": { overrides: [given({ key: { ...KEY, facts: digestOf("a") } })] }, "of another action": { overrides: [given({ key: { ...KEY, action: { ...ACTION, digest: digestOf("a") } } })] }, "of a dry run": { isDryRun: true }, "where no commit is known": { commit: null }, "of what may not be passed": { key: null },
  };
  for (const [what, change] of Object.entries(NOT)) expect([what, overrideStands.decide({ ...asked, ...change })]).toEqual([what, null]);
});

const BOTH = keyOf([refusal("push"), refusal("sql")], ASKED_OF, ACTION);
if (BOTH === null) throw new Error("no key of both");
const shown = (action: string, ...refusals: readonly string[]) => ({ key: refusals.length > 1 ? BOTH : KEY, action: { raw: action }, refusals });
const asked = (action: string, refusals: readonly string[], cut: { readonly actionCut?: number; readonly refusalsCut?: readonly string[] } = {}) => ({ action, actionCut: 0, refusals, refusalsCut: refusals.map(() => "0"), ...cut });
rule(overrideIsAsked, wordings["override-is-asked"],
  [
    ["a refusal that can be shown", shown("git push origin main", "main is protected"), asked("git push origin main", ["main is protected"]), ["Let this through once?", "git push origin main", "\n\nWhy:\nmain is protected"]],
    ["one of two rules", shown("git commit -m a", "no test", "no review"), asked("git commit -m a", ["no test", "no review"]), ["refused for 2 reasons, and one yes passes them all", "no test\n\nno review"]],
    ["a long one, cut between two words", shown("a", `${"word ".repeat(500)}\nb\nc`), asked("a", ["word ".repeat(400).trimEnd()], { refusalsCut: ["3"] }), ["lines not shown: 3"]],
    ["a long one before another, which it does not hide", shown("a", `${"word ".repeat(500)}\nb\nc`, "no review"), asked("a", ["word ".repeat(400).trimEnd(), "no review"], { refusalsCut: ["3", "0"] }), ["lines not shown: 3)\n\nno review"]],
    ["a long action", shown(`${"to ".repeat(700)}`, "no"), asked("to ".repeat(667).trimEnd(), ["no"], { actionCut: 1 }), ["lines not shown: 1"]],
  ],
  [["nothing that can be shown", null], ["one of two refusals, without the other", { ...shown("a", "no test"), key: BOTH }]]);
test("the question covers a secret of the action", () => expect(overrideIsAsked.decide(shown(`curl -H 'Authorization: Bearer ${"k".repeat(40)}' http://h.invalid`, "no"))?.action).not.toContain("kkkk"));
rule(noOverrideOfWhatCannotBeShown, wordings["no-override-of-what-cannot-be-shown"],
  [
    ["a key no refusal of this session has", { name: "push.1", shown: null, commit: COMMIT }, { name: "push.1", because: "not-shown" }, ["push.1", "Try the action again"]], ["a run whose branch has no commit", { name: "push.1", shown: shown("a", "b"), commit: null }, { name: "push.1", because: "no-commit" }, ["no commit"]],
    ["a key of two refusals, of which one is shown", { name: "push.1", shown: { ...shown("a", "b"), key: BOTH }, commit: COMMIT }, { name: "push.1", because: "not-shown" }, ["its words are gone"]],
  ],
  [["what can be shown", { name: "push.1", shown: shown("a", "b"), commit: COMMIT }]]);

describe("a yes to a refused commit", () => {
  /** What each of two rules finds wrong with the commit. Null where it finds nothing. */
  interface Commit { readonly test: string | null; readonly review: string | null }
  const finding = <const Name extends keyof Commit>(name: Name) => refuses({
    name, decides: "", appliesTo: "shell-command", override: "allowed", measuredAfresh: [],
    decide: (commit: Commit): { readonly found: string } | null => { const found = commit[name]; return found === null ? null : { found }; },
  });
  const RULES = [finding("test"), finding("review")] as const;
  const refusalsOf = (commit: Commit, opened: ReturnType<typeof consult<Commit, typeof RULES>> = []) => consult(RULES, commit, opened, "never");
  /** The principal is asked for what was refused, says yes, and the same commit is tried once more, as it then is. */
  const afterYes = (refused: Commit, then: Commit) => {
    const [first, next] = [refusalsOf(refused), refusalsOf(then)];
    const key = keyOf(first, RULES, ACTION);
    if (key === null) throw new Error("no key");
    const question = overrideIsAsked.decide({ key, action: { raw: "git commit -m a" }, refusals: first.map(({ facts }) => facts.found) });
    const stands = overrideStands.decide({ overrides: [given({ key })], key: keyOf(next, RULES, ACTION), session: HERE, commit: COMMIT, isDryRun: false });
    return { shown: question?.refusals, left: refusalsOf(then, stands === null ? [] : first).map(({ facts }) => facts.found) };
  };
  const BROKEN: Commit = { test: "no test", review: "no review" };
  test("two rules refuse it: both stand in the one question, and the one yes passes both", () => expect(afterYes(BROKEN, BROKEN)).toEqual({ shown: ["no test", "no review"], left: [] }));
  test("the rule after the first that refuses is asked too, so none is passed unread", () => {
    expect(refusalsOf(BROKEN).map(({ rule: name }) => name)).toEqual(["test", "review"]);
    expect(refusalsOf({ ...BROKEN, test: null }).map(({ rule: name }) => name)).toEqual(["review"]);
  });
  test("a refusal that came after the question is not passed, by another rule or by the same", () => {
    expect(afterYes({ ...BROKEN, review: null }, { ...BROKEN, review: null })).toEqual({ shown: ["no test"], left: [] });
    expect(afterYes({ ...BROKEN, review: null }, BROKEN)).toEqual({ shown: ["no test"], left: ["no test", "no review"] });
    expect(afterYes(BROKEN, { ...BROKEN, review: "another review" })).toEqual({ shown: ["no test", "no review"], left: ["no test", "another review"] });
  });
});
rule(overrideWaitsForItsUseToBeKept, wordings["override-waits-for-its-use-to-be-kept"],
  [["a use that could not be kept", { changes: [{ gave: "done" }, { gave: "failed", why: "ENOSPC" }] }, { because: "failed", fault: "ENOSPC" }, ["ENOSPC", "stays refused"]], ["one that was used already", { changes: [{ gave: "name-taken" }] }, { because: "used", fault: "" }, ["used already"]]],
  [["a use that was kept", { changes: [{ gave: "done" }, { gave: "done" }] }], ["no use at all", { changes: [] }]]);
rule(overrideIsOffered, wordings["override-is-offered"],
  [["a refusal the principal may pass", { key: KEY, hasRun: true, isDryRun: false }, { key: shortNameOf(KEY) }, ["override_request", shortNameOf(KEY)]]],
  [["one they may not", { key: null, hasRun: true, isDryRun: false }], ["any in a session with no run", { key: KEY, hasRun: false, isDryRun: false }], ["any of a dry run", { key: KEY, hasRun: true, isDryRun: true }]]);
rule(openedRefusalStillAsks, wordings["opened-refusal-still-asks"],
  [
    ["a command that was not read whole", { opened: ["no-forced-push"], readWhole: false }, { opened: ["no-forced-push"] }, ["Run this?", "no-forced-push", "runs once"]],
    ["what was refused because nobody could read it", { opened: ["command-is-read-whole-to-be-asked"], readWhole: true }, { opened: ["command-is-read-whole-to-be-asked"] }, ["command-is-read-whole-to-be-asked"]], ["a statement for a database", { opened: ["no-destructive-database-statement"], readWhole: true }, { opened: ["no-destructive-database-statement"] }, ["no-destructive-database-statement"]],
  ],
  [["what was read whole and refused for another reason", { opened: ["no-forced-push"], readWhole: true }], ["what no override opened", { opened: [], readWhole: false }]]);

// ---- all of them

// The other rules of the module have theirs in actions-and-places.test.ts, which leaves these four lists to this file.
const OWN = [...callerRules, ...requestRules, ...standingRules, ...overrideRules];
test("every rule of this part has its cases", () => expect(OWN.map(({ name }) => String(name)).filter((name) => !tried.has(name))).toEqual([]));
