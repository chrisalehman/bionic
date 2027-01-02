// The removal tool, in a home made for the test: what it finds of bionic's there, what it shows before anyone says yes, what it takes off
// then, and what it leaves. Nothing outside that home is removed, and no program is started.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { chmodSync, existsSync, lstatSync, mkdirSync, readdirSync, readFileSync, renameSync, symlinkSync } from "node:fs";
import { userInfo } from "node:os";
import { dirname, join } from "node:path";
import { OWN_TOOL } from "../../payload/ts/claude-code/events-in.ts";
import { CLAUDE_FUNCTION } from "../../payload/ts/domain/install/text-files.ts";
import { wordingOfQuestions, wordingOfRule } from "../../payload/ts/messages/rule.ts";
import { beforeRemoval, runRemoval, type WantedRemoval } from "../../payload/ts/operations/tools/removal.ts";
import { MARKS } from "../../payload/ts/system/earlier-version.ts";
import { worded } from "../../payload/ts/tool-calls/answering.ts";
import {
  asSessionIn, calledIn, type HomeToSetUp, homeToSetUp, INSTALLED, jsonAt, put, putEveryProgram, putJson, putPlugins, type SetUp, sessionIn, setUp, startedOf, textAt, type Yes,
} from "../support/home-to-set-up.ts";
import { directedBy, type KeptRun, keepRun } from "../support/recorded-run.ts";
import { at } from "../support/rule-cases.ts";
import { answer, call, done, message, not, ruled } from "../support/tool-answers.ts";

// ---- a home with what bionic leaves in one

interface Folders {
  readonly scratch: string;
  readonly worktrees: string;
  readonly state: string;
  readonly store: string;
  readonly machine: string;
}
const foldersOf = ({ project, git, claudeHome, temp }: HomeToSetUp): Folders => ({
  scratch: join(temp, `bionic-3-scratch-${userInfo().uid}`), worktrees: join(project, ".worktrees"), state: join(project, ".bionic/state"), store: join(git, "bionic-3"), machine: join(claudeHome, "bionic-3"),
});
const settingsAt = ({ claudeHome }: HomeToSetUp): string => join(claudeHome, "settings.json");
const startFile = ({ home }: HomeToSetUp): string => join(home, ".zshrc");
const instructionsAt = ({ claudeHome }: HomeToSetUp): string => join(claudeHome, "CLAUDE.md");
const between = (text: string, { start, end }: { readonly start: string; readonly end: string }): string => `${start}\n${text}${end}\n`;
const EXPORT = "export CLAUDE_CODE_ENABLE_TODO_TOOLS=1\n";

/** Every path under the folders of a home with what it holds, by its path. What Bun keeps of each source it read is none of it. */
function everythingIn(one: HomeToSetUp): Readonly<Record<string, string>> {
  const walk = (folder: string): readonly (readonly [string, string])[] => readdirSync(folder, { withFileTypes: true }).flatMap((entry) => {
    const path = join(folder, entry.name);
    if (entry.name === "Caches") return [];
    return entry.isDirectory() ? [[path, "a folder"] as const, ...walk(path)] : [[path, entry.isSymbolicLink() ? "a link" : readFileSync(path, "utf8")] as const];
  });
  return Object.fromEntries([one.home, one.claudeHome, one.project, one.temp].flatMap(walk));
}
/** Without the paths in these folders, and without the folders. */
const but = (all: Readonly<Record<string, string>>, ...folders: readonly string[]): Readonly<Record<string, string>> =>
  Object.fromEntries(Object.entries(all).filter(([path]) => !folders.some((folder) => path === folder || path.startsWith(`${folder}/`))));

/** Files of the principal's beside each folder of bionic's, under names that are nearly its own. */
function putBeside(one: HomeToSetUp): void {
  const { scratch, worktrees, state, store, machine } = foldersOf(one);
  for (const path of [`${scratch}-mine/a`, join(scratch, "a file"), `${worktrees}-mine/a`, `${state}-mine/a`, join(dirname(state), "docs/plan.md"), `${store}-mine/a`, `${machine}-mine/a`, join(one.claudeHome, "projects/mine/a")]) put(path, "mine\n");
}
/** All five kinds of folder, each with something in it, and the principal's own beside each. */
async function homeWithFolders(): Promise<HomeToSetUp> {
  const one = homeToSetUp();
  await asSessionIn(one, () => calledIn(one, null));
  const { scratch, worktrees, state, machine } = foldersOf(one);
  for (const session of ["session-a", "session-b"]) put(join(scratch, session, "agent/notes"), "a\n");
  mkdirSync(worktrees);
  put(join(state, "sessions/a"), "a\n");
  put(join(machine, "projects/other/a"), "a\n");
  keepRun(one, "payments", { at: at(0), entries: [directedBy("s-1")] });
  putBeside(one);
  return one;
}

const ALL: WantedRemoval = { is: "all" };
const item = (name: string): WantedRemoval => ({ is: "item", item: name });
/** What came of asking for a removal with a yes to what was shown. The tool is asked also where the call was refused before. */
const takeOff = (one: HomeToSetUp, wanted: WantedRemoval, { meanwhile, called = {} }: Yes = {}): Promise<SetUp> => asSessionIn(one, async () => {
  const first = await calledIn(one, null);
  const { refusals, shows } = await beforeRemoval(wanted, first.environment, first);
  const shown = shows.length === 0 ? "" : wordingOfQuestions(shows);
  meanwhile?.();
  const { says, failed } = worded(await runRemoval(wanted, await calledIn(one, shown, called)));
  return { shown, refused: refusals.map((refusal) => wordingOfRule(refusal)), answer: [says.join("\n\n"), failed] };
});

// ---- the folders

describe("a folder of bionic's", () => {
  const ITEMS = [["scratch", "scratch"], ["worktrees", "worktrees"], ["project-state", "state"], ["project-store", "store"], ["machine-store", "machine"]] as const;

  test.each(ITEMS)("the item %s removes what bionic made and nothing beside it", async (name, folder) => {
    const one = await homeWithFolders();
    const before = everythingIn(one);
    const at = foldersOf(one)[folder];
    // Beside the folders of the sessions may stand what nobody knows.
    const goes = name === "scratch" ? [join(at, "session-a"), join(at, "session-b")] : [at];
    expect(goes.map((path) => before[path])).toEqual(goes.map(() => "a folder"));
    const { shown, refused, answer: said } = await takeOff(one, item(name));
    for (const path of goes) expect(shown).toContain(`The folder ${path} is removed with all that is in it.`);
    expect([refused, said]).toEqual([[], done(message("removal-item-gone", { item: name, places: goes }))]);
    expect(goes.map((path) => existsSync(path))).toEqual(goes.map(() => false));
    expect(everythingIn(one)).toEqual(but(before, ...goes));
  });

  test("of every item at once all go, and what the principal put beside them stays", async () => {
    const one = await homeWithFolders();
    const { scratch, worktrees, state, store, machine } = foldersOf(one);
    const before = everythingIn(one);
    const { shown, answer: [words, failed] } = await takeOff(one, ALL);
    expect(failed).toBe(false);
    expect(shown).toContain("These runs are open, or could not be read or listed and count as open. None can be gone on with afterwards: payments.");
    expect(words).toEndWith(message("removal-ends", { bionics: dirname(state), emptied: [scratch] }));
    expect(everythingIn(one)).toEqual(but(before, join(scratch, "session-a"), join(scratch, "session-b"), worktrees, state, store, machine));
  });

  test("a link in its place is refused before anyone is asked, and neither it nor what it leads to is touched", async () => {
    for (const [name, folder] of ITEMS.filter(([one]) => one === "worktrees" || one === "scratch")) {
      const one = homeToSetUp();
      const [at, theirs] = [foldersOf(one)[folder], join(one.home, "theirs")];
      put(join(theirs, "session-a/a"), "mine\n");
      symlinkSync(theirs, at);
      const { shown, refused, answer: said } = await takeOff(one, item(name));
      const path = name === "scratch" ? join(at, "7b8e2f1a-1111-4222-8333-444455556666") : at;
      const says = ruled("only-own-folders-go", { path, why: name === "scratch" ? "no-proof" : "link" });
      expect([name, shown, refused, said]).toEqual([name, "", [says], not(says)]);
      expect([lstatSync(at).isSymbolicLink(), textAt(join(theirs, "session-a/a"))]).toEqual([true, "mine\n"]);
    }
  });
  test("a link that takes its place after the yes is refused too, and what it leads to stays", async () => {
    const one = await homeWithFolders();
    const theirs = join(one.home, "theirs");
    put(join(theirs, "a"), "mine\n");
    const { state } = foldersOf(one);
    await asSessionIn(one, async () => {
      const first = await calledIn(one, null);
      const { shows } = await beforeRemoval(item("project-state"), first.environment, first);
      const called = await calledIn(one, wordingOfQuestions(shows));
      renameSync(state, `${state}-aside`);
      symlinkSync(theirs, state);
      const says = ruled("only-own-folders-go", { path: state, why: "link" });
      const { says: words, failed } = worded(await runRemoval(item("project-state"), called));
      expect([words.join("\n\n"), failed]).toEqual([says, true]);
    });
    expect([lstatSync(state).isSymbolicLink(), textAt(join(theirs, "a")), textAt(`${state}-aside/sessions/a`)]).toEqual([true, "mine\n", "a\n"]);
  });

  test("the worktrees stay while anything stands among them, and the machine's store goes all the same", async () => {
    const one = await homeWithFolders();
    const { worktrees, machine } = foldersOf(one);
    put(join(worktrees, "task/.git"), "gitdir: elsewhere\n");
    const { answer: [words, failed] } = await takeOff(one, ALL);
    expect([failed, words.includes(message("removal-stays", { items: ["worktrees"], because: "holds-something" }))]).toEqual([false, true]);
    expect([textAt(join(worktrees, "task/.git")), existsSync(machine)]).toEqual(["gitdir: elsewhere\n", false]);
  });

  test("a repository somebody made in one keeps it where it is, and the store of the machine waits for it", async () => {
    const one = await homeWithFolders();
    const { state, machine } = foldersOf(one);
    for (const name of ["objects", "refs"]) mkdirSync(join(state, `clone/.git/${name}`), { recursive: true });
    put(join(state, "clone/.git/HEAD"), "ref: refs/heads/main\n");
    const { answer: [words, failed] } = await takeOff(one, ALL);
    expect(failed).toBe(true);
    expect(words).toContain(message("removal-folder-left", { item: "project-state", path: join(state, "clone"), why: "git-folder", places: [] }));
    expect(words).toContain(message("removal-store-waits", { item: "machine-store" }));
    expect([existsSync(join(state, "clone/.git/HEAD")), textAt(join(machine, "projects/other/a"))]).toEqual([true, "a\n"]);
  });
});

// ---- the work of other projects that goes with the machine's store

/** A project with no git folder keeps its runs in the machine's store, in a folder by its name. Gives that folder. */
function projectInHome(one: HomeToSetUp, name: string, runs: Readonly<Record<string, KeptRun["entries"]>>): string {
  const [git, store] = [join(one.temp, name), join(foldersOf(one).machine, "projects", name)];
  for (const [run, entries = []] of Object.entries(runs)) keepRun({ ...one, git, project: `/work/${name}` }, run, { at: at(0), entries });
  mkdirSync(dirname(store), { recursive: true });
  renameSync(join(git, "bionic-3"), store);
  return store;
}
const CLOSED = [directedBy("s-1"), { kind: "run-closed", how: "finished", reason: null }] as const satisfies KeptRun["entries"];
const shownFor = async (one: HomeToSetUp, wanted: WantedRemoval): Promise<string> => asSessionIn(one, async () => {
  const first = await calledIn(one, null);
  return wordingOfQuestions((await beforeRemoval(wanted, first.environment, first)).shows);
});

describe("the machine's store holds the runs of every project without a git folder", () => {
  test("and those that are open, or that nobody can read or list, are named before anyone says yes, each with its project", async () => {
    const one = await homeWithFolders();
    const { machine } = foldersOf(one);
    projectInHome(one, "shop-11111111", { checkout: [directedBy("s-1")], refunds: [directedBy("s-2")], done: CLOSED });
    projectInHome(one, "quiet-22222222", { settled: CLOSED });
    put(join(projectInHome(one, "torn-33333333", { half: [], sound: CLOSED }), "runs/half/begun.json"), "{");
    const locked = join(projectInHome(one, "locked-44444444", { any: [] }), "runs");
    symlinkSync(one.home, join(machine, "projects/linked-55555555"));
    put(join(machine, "projects/.DS_Store"), "");
    chmodSync(locked, 0o000);
    for (const wanted of [item("machine-store"), ALL]) {
      const shown = await shownFor(one, wanted);
      const line = shown.split("\n").find((each) => each.includes(`The folder ${machine} is removed`)) ?? "";
      const [, named = ""] = line.split("None can be gone on with afterwards: ");
      for (const part of [
        "checkout (/work/shop-11111111), refunds (/work/shop-11111111)", "runs/half/begun.json was not read", "(torn-33333333)",
        "could not be listed: EACCES (locked-44444444)", `${join(machine, "projects/linked-55555555")}: link`,
      ]) expect(named).toContain(part);
      for (const part of ["done", "settled", "sound", "quiet", "DS_Store", "payments"]) expect(named).not.toContain(part);
    }
    chmodSync(locked, 0o700);
  });

  test("and where the folder of those projects cannot be listed, that is said in place of the runs", async () => {
    const one = await homeWithFolders();
    const projects = join(foldersOf(one).machine, "projects");
    chmodSync(projects, 0o000);
    expect(await shownFor(one, item("machine-store"))).toContain(`count as open. None can be gone on with afterwards: ${projects}: EACCES.`);
    chmodSync(projects, 0o700);
  });

  test("and a run that is begun in another project after the question is not taken by the yes", async () => {
    const one = await homeWithFolders();
    const { machine } = foldersOf(one);
    const { shown, answer: [words, failed] } = await takeOff(one, item("machine-store"), { meanwhile: () => projectInHome(one, "shop-11111111", { checkout: [directedBy("s-1")] }) });
    expect([shown.includes("checkout"), failed, words]).toEqual([false, true, ruled("file-is-as-it-was-shown", { path: machine })]);
    expect(existsSync(join(machine, "projects/shop-11111111/runs/checkout/begun.json"))).toBe(true);
    expect((await takeOff(one, item("machine-store"))).answer).toEqual(done(message("removal-item-gone", { item: "machine-store", places: [machine] })));
    expect(existsSync(machine)).toBe(false);
  });
});

// ---- what setup wrote

/** A home with files of the principal's, in which setup then did everything it can without a program of its own. */
async function homeSetUp(): Promise<{ readonly one: HomeToSetUp; readonly before: Readonly<Record<string, string>> }> {
  const one = homeToSetUp();
  putEveryProgram(one);
  put(settingsAt(one), textAt(settingsAt(one))?.replace("{", '{\n  "model": "opus",') ?? "");
  put(startFile(one), "export A=1\n\n");
  put(instructionsAt(one), "# Mine\n");
  const before = everythingIn(one);
  for (const name of ["tool:ccstatusline", "environment", "claude-proxy", "permission-mode", "working-principles"]) {
    const { answer: [words, failed] } = await setUp(one, { item: name, word: null });
    expect([name, failed, words.includes(`${name} is set up. Written: `)]).toEqual([name, false, true]);
  }
  return { one, before };
}

describe("what setup wrote", () => {
  const WRITTEN = ["environment", "claude-proxy", "permission-mode", "working-principles", "status-line"] as const;

  test("is taken out of each file by its item or by all at once, and each file is then what it was before setup", async () => {
    for (const wanted of [WRITTEN.map(item), [ALL]]) {
      const { one, before } = await homeSetUp();
      const files = [settingsAt(one), startFile(one), instructionsAt(one)];
      expect(files.map((path) => textAt(path) === before[path])).toEqual([false, false, false]);
      for (const each of wanted) expect((await takeOff(one, each)).answer[1]).toBe(false);
      expect(files.map((path) => textAt(path))).toEqual(files.map((path) => before[path] ?? null));
      expect(startedOf(one)).toBeNull();
    }
  });

  test("is named where the principal changed it, and is theirs", async () => {
    const one = homeToSetUp();
    putJson(settingsAt(one), { permissions: { defaultMode: "plan" }, statusLine: { type: "command", command: "mine.sh" } });
    const changed = between(CLAUDE_FUNCTION.replace("  command claude", "  export MINE=1\n  command claude"), MARKS.shellStart);
    put(startFile(one), changed);
    const before = everythingIn(one);
    for (const name of ["permission-mode", "status-line", "environment"]) expect((await takeOff(one, item(name))).answer).toEqual(done(message("removal-item-not-there", { item: name })));
    const says = ruled("changed-function-stays", { path: startFile(one), from: 1, to: 10 });
    expect(await takeOff(one, item("claude-proxy"))).toEqual({ shown: "", refused: [says], answer: not(says) });
    expect([textAt(startFile(one)), textAt(settingsAt(one))]).toEqual([changed, before[settingsAt(one)] ?? null]);
  });

  test("principles that are not as this version writes them are shown whole first, and another text than the one shown is not taken", async () => {
    const one = homeToSetUp();
    put(instructionsAt(one), `# Mine\n${between("An older rule.\n", MARKS.instructions)}After\n`);
    const first = await takeOff(one, item("working-principles"), { meanwhile: () => put(instructionsAt(one), `# Mine\n${between("An older rule.\nAnd mine.\n", MARKS.instructions)}After\n`) });
    expect(first.shown).toContain("    An older rule.");
    expect(first.answer).toEqual(not(ruled("file-is-as-it-was-shown", { path: instructionsAt(one) })));
    const second = await takeOff(one, item("working-principles"));
    expect(second.shown).toContain("    An older rule.\n    And mine.");
    expect([second.answer[1], textAt(instructionsAt(one))]).toEqual([false, "# Mine\nAfter\n"]);
  });

  test("the programs and plugins: a plugin of a catalog setup takes from gets its command, and the rest are named and stay", async () => {
    const { one } = await homeSetUp();
    const { answer: [words] } = await takeOff(one, ALL);
    for (const id of ["impeccable@bionic", "document-skills@anthropic-agent-skills", "bionic@bionic"]) {
      const name = id === "bionic@bionic" ? "plugin" : `tool:${id.split("@")[0] ?? ""}`;
      expect(words).toContain(message("removal-command-to-type", { item: name, command: `claude plugin uninstall ${id} --yes` }));
    }
    expect(words).toContain(message("removal-by-hand", { item: "tool:humanizer", because: "not-known-to-be-ours", command: "", settings: [], folders: [join(one.claudeHome, "skills/humanizer")] }));
    expect(words).toContain(message("removal-stays", { items: ["tool:superpowers", "tool:agent-skills"], because: "goes-with-bionic" }));
    expect([startedOf(one), existsSync(join(one.claudeHome, "skills/humanizer/SKILL.md")), Object.keys(jsonAt(join(one.claudeHome, "plugins/installed_plugins.json"))["plugins"] ?? {}).length]).toEqual([null, true, 6]);
  });
});

// ---- what an earlier version left

describe("what an earlier version left", () => {
  test("each folder it kept is named and stays, the one in the git folder too", async () => {
    const one = homeToSetUp();
    const left = [join(one.claudeHome, "bionic"), join(one.claudeHome, "logs"), join(one.project, ".bionic/tmp"), join(one.temp, "bionic-scratch-1"), join(one.temp, "bionic-held-2"), join(one.git, "bionic-seal")];
    for (const folder of left) put(join(folder, "a"), "a\n");
    for (const wanted of [{ is: "list" }, ALL] as const) expect((await takeOff(one, wanted)).answer[0]).toContain(message("setup-earlier-folders", { folders: left }));
    expect(left.map((folder) => textAt(join(folder, "a")))).toEqual(left.map(() => "a\n"));
  });

  test("the export between its own marks goes with the empty line above it, and a line that names it elsewhere is the principal's", async () => {
    const one = homeToSetUp();
    const theirs = "alias a=b\n# CLAUDE_CODE_ENABLE_TODO_TOOLS is mine\n";
    put(startFile(one), `${theirs}\n${between(EXPORT, MARKS.exports)}export CLAUDE_CODE_ENABLE_TODO_TOOLS=2\n`);
    expect((await takeOff(one, { is: "list" })).answer[0]).toContain(message("removal-lines-of-yours", { path: startFile(one), lines: ["2", "7"] }));
    expect((await takeOff(one, item("earlier-environment"))).answer).toEqual(done(message("removal-item-gone", { item: "earlier-environment", places: [startFile(one)] })));
    expect(textAt(startFile(one))).toBe(`${theirs}export CLAUDE_CODE_ENABLE_TODO_TOOLS=2\n`);
  });

  test("where the principal's shell is none whose file is known, its text is looked for in bash's, as earlier versions did", async () => {
    const one = homeToSetUp();
    const path = join(one.home, ".bashrc");
    put(path, `a\n${between(CLAUDE_FUNCTION, MARKS.shellStart)}`);
    await using claude = sessionIn(one, { env: { SHELL: "/usr/bin/fish" } });
    expect((await call(claude, "setup_remove", { item: "claude-proxy" })).result).toEqual({ text: message("removal-item-gone", { item: "claude-proxy", places: [path] }), failed: false });
    expect(textAt(path)).toBe("a\n");
  });

  test("the export stays where lines of the principal's stand round it, and where the file is not sound", async () => {
    for (const [text, why] of [[`if true; then\n${between(EXPORT, MARKS.exports)}fi\n`, "not-sound"], [`if true; then\n${between(EXPORT, MARKS.exports)}`, "not-sound-with-them-either"]] as const) {
      const one = homeToSetUp();
      put(startFile(one), text);
      const says = ruled("earlier-export-goes-alone", { path: startFile(one), from: 2, to: 4, why });
      expect(await takeOff(one, item("earlier-environment"))).toEqual({ shown: "", refused: [says], answer: not(says) });
      expect(textAt(startFile(one))).toBe(text);
    }
  });
});

// ---- the yes

describe("the principal", () => {
  test("is shown each thing whole, and with a no, with nobody there or in auto mode nothing is taken off", async () => {
    const one = await homeWithFolders();
    put(instructionsAt(one), between("An older rule.\n", MARKS.instructions));
    const { store, machine, worktrees } = foldersOf(one);
    const theirs = (): Readonly<Record<string, string>> => but(everythingIn(one), store, machine, foldersOf(one).state);
    await using claude = sessionIn(one);
    const before = theirs();
    const declined = await call(claude, "setup_remove", { all: true }, "person-no");
    const nobody = await claude.call(`${OWN_TOOL}setup_remove`, { item: "worktrees" }, { answers: "another-hook" });
    expect([declined.before.decision, declined.ran, nobody.before.decision, nobody.ran]).toEqual(["asked", false, "asked", false]);
    const asked = declined.before.reasons.join("\n");
    for (const part of ["Do this on your word?", "    An older rule.", ...[store, machine, worktrees].map((path) => `The folder ${path} is removed`)]) expect(asked).toContain(part);
    await using auto = sessionIn(one, { mode: "auto" });
    const inAuto = await call(auto, "setup_remove", { all: true });
    expect([inAuto.before.decision, inAuto.ran]).toEqual(["refused", false]);
    expect([theirs(), textAt(join(machine, "projects/other/a")), existsSync(store)]).toEqual([before, "a\n", true]);
  });

  test("with a yes in a session everything goes, and the session goes on", async () => {
    const one = await homeWithFolders();
    putPlugins(one, INSTALLED);
    const { store, machine, state } = foldersOf(one);
    await using claude = sessionIn(one);
    const { result: { text, failed }, before: { decision } } = await call(claude, "setup_remove", { all: true });
    expect([decision, failed, text.includes("claude plugin uninstall bionic@bionic --yes")]).toEqual(["asked", false, true]);
    expect([store, machine, state].map((path) => existsSync(path))).toEqual([false, false, false]);
    // What the answer gives to type is judged by the same core, which may make a folder of its own again for it.
    expect((await claude.call("Bash", { command: "claude plugin list" })).before.decision).toBe("none");
  });

  test("is not asked for an item there is none of, nor for the list, and the list changes nothing", async () => {
    const one = await homeWithFolders();
    const { refused, shown, answer: [words, failed] } = await takeOff(one, item("environmant"));
    expect([shown, refused, failed]).toEqual(["", [words], true]);
    expect(words).toStartWith("bionic: The removal has no item “environmant” on this machine, so nothing was done.");
    const before = everythingIn(one);
    await using claude = sessionIn(one);
    expect((await call(claude, "setup_remove", { dryRun: true })).before.decision).toBe("none");
    expect((await answer(claude, "setup_remove", { dryRun: true }))[0]).toEndWith(message("removal-listed", { toDo: 5 }));
    const { store, state, machine } = foldersOf(one);
    expect(but(everythingIn(one), store, state, machine)).toEqual(but(before, store, state, machine));
  });
});

describe("the machine's store goes last", () => {
  test("and stays whole where something before it waits for the principal, who is not asked about it then", async () => {
    const one = await homeWithFolders();
    const { machine, store } = foldersOf(one);
    put(startFile(one), `${MARKS.shellStart.start}\n`);
    const { shown, answer: [words, failed] } = await takeOff(one, ALL);
    expect([failed, shown.includes(machine), shown.includes(store)]).toEqual([true, false, true]);
    for (const part of [ruled("marks-pair-up", { path: startFile(one), line: 1 }), message("removal-store-waits", { item: "machine-store" })]) expect(words).toContain(part);
    expect([textAt(join(machine, "projects/other/a")), existsSync(store)]).toEqual(["a\n", false]);
    put(startFile(one), "");
    expect((await takeOff(one, ALL)).answer[1]).toBe(false);
    expect(existsSync(machine)).toBe(false);
  });

  test("and stays whole where something before it could not be taken off after the yes", async () => {
    const one = await homeWithFolders();
    const { machine } = foldersOf(one);
    putJson(settingsAt(one), { permissions: { defaultMode: "auto" } });
    chmodSync(settingsAt(one), 0o600);
    const { answer: [words, failed] } = await takeOff(one, ALL, { meanwhile: () => putJson(settingsAt(one), { permissions: { defaultMode: "auto" }, env: { BASH_MAX_TIMEOUT_MS: "5" } }) });
    expect(failed).toBe(true);
    for (const part of [ruled("file-is-as-it-was-shown", { path: settingsAt(one) }), message("removal-store-waits", { item: "machine-store" })]) expect(words).toContain(part);
    expect(textAt(join(machine, "projects/other/a"))).toBe("a\n");
  });

  test("and nothing goes any more once the answer is no longer wanted", async () => {
    const one = await homeWithFolders();
    const before = everythingIn(one);
    expect((await takeOff(one, ALL, { called: { over: AbortSignal.abort() } })).answer).toEqual(not(message("removal-stopped", { items: ["scratch", "worktrees", "project-state", "project-store", "machine-store"] })));
    expect(everythingIn(one)).toEqual(before);
  });
});
