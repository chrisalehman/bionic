// The recorded calls of the events before a shell command and before a file write, put to the new program. Each gives the shell's
// decision and, where it refused or asked, the shell's rule; or a difference of the record alone says why not, and it stands by its name
// and its new answer in excused.tsv; or the converter could not carry it, and says why; or it stands by its name in failing.tsv, where it
// is owed. No call is in none of the four.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { spawnSync } from "node:child_process";
import { appendFileSync, existsSync, mkdtempSync, readFileSync, realpathSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { allRules } from "../../payload/ts/domain/declared.ts";
import { ROOT } from "../../tools/ts/sandbox.ts";
import { instead, planted, SHIPPED } from "../start/planted.ts";
import { listed } from "./convert.ts";
import { command, FORCED, MERGE, PROJECT, recordingOf, SESSION, STATE } from "./made.ts";
import { ASKED_IN, SECOND } from "./pinned.ts";
import { type Before, compared, countsOf, EXCUSED, isRecorded, NOT_RUN, NOT_YET, type Now, notReplayed, type Outcome, OWED, recorded, replay, ofTheShell, STRICTER_BY, summed, unlisted } from "./run.ts";

const rule = (name: string): Before["carriers"][number] => ({ by: "rule", rule: name });
const shell = (decision: Before["decision"], ...carriers: Before["carriers"]): Before => ({ decision, carriers, beside: [] });
const program = (decision: Now["decision"], ...rules: readonly string[]): Now => ({ decision, rules, fault: null });
const difference = (number: number): Before["carriers"][number] => ({ by: "difference", number });
const shownOf = (outcomes: readonly Outcome[]): readonly string[] => outcomes.map((one) => `${one.is}${one.is === "failing" ? `: ${one.what}` : one.is === "not-carried" ? `: ${one.why}` : ""}`);

/** The text of a planted plugin that has the system's shell do something. */
const does = (words: string): string => `Bun.spawnSync(["/bin/sh", "-c", ${JSON.stringify(words)}])`;
/** What a planted plugin does where it is to be counted, and how often it did. */
function noting(): { readonly note: string; readonly count: () => number } {
  const at = join(realpathSync(mkdtempSync(join(tmpdir(), "noted-"))), "times");
  writeFileSync(at, "");
  return { note: does(`printf x >> ${at}`), count: () => readFileSync(at, "utf8").length };
}

describe("EVENTS", () => {
  test("two answers are the same where they decide the same, and a refusal and a question by one rule", () => {
    expect(compared(shell("none"), program("none"))).toEqual({ is: "same" });
    expect(compared(shell("refused", rule("a"), rule("b")), program("refused", "c", "b"))).toEqual({ is: "same" });
    expect(compared(shell("asked", rule("a")), program("asked", "a"))).toEqual({ is: "same" });
    // Another rule, a looser answer and a stricter one.
    expect(compared(shell("refused", rule("a")), program("refused", "b"))).toEqual({ is: "failing", what: "refused by a -> refused by b" });
    expect(compared(shell("refused", rule("a")), program("asked", "a"))).toEqual({ is: "failing", what: "refused by a -> asked by a" });
    expect(compared(shell("asked", rule("a")), program("none"))).toEqual({ is: "failing", what: "asked by a -> none" });
    expect(compared(shell("none"), program("refused", "a"))).toEqual({ is: "failing", what: "none -> refused by a" });
    expect(compared(shell("none"), program("allowed"))).toEqual({ is: "failing", what: "none -> allowed" });
    // A sentence the lists give to a difference has no rule in the new program.
    expect(compared(shell("refused", difference(12)), program("none"))).toEqual({ is: "difference", numbers: [12], what: "refused by difference 12 -> none" });
    expect(compared(shell("refused", { by: "no-rule", reason: "words only" }), program("none"))).toEqual({ is: "failing", what: "refused -> none" });
    // An answer that came from no rule is no answer, whatever the shell's was and whatever is known of it.
    const broken: Now = { decision: "refused", rules: [], fault: "the core cannot run" };
    expect(compared(shell("refused", difference(12)), broken)).toEqual({ is: "failing", what: "refused -> refused by no rule: the core cannot run" });
    expect(compared(shell("none"), { ...broken, decision: "none" })).toEqual({ is: "failing", what: "none -> none by no rule: the core cannot run" });
  });

  test("a difference excuses an answer only where no rule that refuses or asks carries the shell's too", () => {
    expect(compared(shell("refused", rule("no-forced-push"), difference(12)), program("none"))).toEqual({ is: "failing", what: "refused by no-forced-push -> none" });
    expect(compared(shell("asked", difference(6), rule("actions-asked")), program("asked", "b"))).toEqual({ is: "failing", what: "asked by actions-asked -> asked by b" });
    expect(compared(shell("refused", rule("a rule nobody declares"), difference(12)), program("none")).is).toBe("failing");
    // A rule that only tells refuses nothing, by its own declaration.
    expect(compared(shell("refused", difference(12), rule("override-is-offered")), program("none"))).toEqual({ is: "difference", numbers: [12], what: "refused by difference 12, override-is-offered -> none" });
    const beside: Before = { ...shell("refused", difference(12)), beside: ["a"] };
    expect(compared(beside, program("refused", "b"))).toEqual({ is: "difference", numbers: [12], what: "refused by difference 12, beside a -> refused by b" });
  });

  test("a stricter answer is excused only for a call that is listed with a difference, and only by the rule that difference names", () => {
    expect(compared(shell("none"), program("asked", "directing-call-asks"), 21)).toEqual({ is: "difference", numbers: [21], what: "none -> asked by directing-call-asks, difference 21" });
    expect(compared(shell("allowed"), program("asked", "directing-call-asks"), 21).is).toBe("difference");
    expect(compared(shell("allowed"), program("refused", "commit-is-judged-by-a-sound-plan"), 12)).toEqual({ is: "difference", numbers: [12], what: "allowed -> refused by commit-is-judged-by-a-sound-plan, difference 12" });
    expect(compared(shell("asked", rule("a")), program("refused", "commit-is-judged-by-a-sound-plan"), 12)).toEqual({ is: "difference", numbers: [12], what: "asked by a -> refused by commit-is-judged-by-a-sound-plan, difference 12" });
    // Not listed, listed with the difference of another rule, answered by a rule no difference names, and by one beside the one it names.
    expect(compared(shell("none"), program("asked", "directing-call-asks"))).toEqual({ is: "failing", what: "none -> asked by directing-call-asks" });
    expect(compared(shell("none"), program("asked", "directing-call-asks"), 12).is).toBe("failing");
    expect(compared(shell("none"), program("refused", "no-forced-push"), 21)).toEqual({ is: "failing", what: "none -> refused by no-forced-push" });
    expect(compared(shell("none"), program("asked", "directing-call-asks", "actions-asked"), 21).is).toBe("failing");
    expect(compared(shell("none"), { ...program("asked", "directing-call-asks"), fault: "broken" }, 21).is).toBe("failing");
    expect(compared(shell("none"), program("refused"), 21).is).toBe("failing");
  });

  test("a looser answer, or one as strict that another rule gives, is excused by no difference a call is listed with", () => {
    expect(compared(shell("asked", rule("actions-asked")), program("asked", "directing-call-asks"), 21)).toEqual({ is: "failing", what: "asked by actions-asked -> asked by directing-call-asks" });
    expect(compared(shell("refused", rule("a")), program("asked", "directing-call-asks"), 21)).toEqual({ is: "failing", what: "refused by a -> asked by directing-call-asks" });
    expect(compared(shell("refused", rule("a")), program("refused", "directing-call-asks"), 21).is).toBe("failing");
    expect(compared(shell("asked", rule("a")), program("none"), 21).is).toBe("failing");
    expect(compared(shell("none"), program("allowed"), 21).is).toBe("failing");
  });

  test("each difference that excuses a stricter answer has its line among the differences, and its rule refuses or asks", () => {
    const differences = readFileSync(join(ROOT, "rules/differences.md"), "utf8");
    const answering = new Set<string>(allRules.filter(({ says }) => says === "refuse" || says === "ask").map(({ name }) => name));
    expect([...STRICTER_BY].map(([name, number]) => [name, answering.has(name), differences.includes(`\n| ${String(number)} | `)])).toEqual([
      ["directing-call-asks", true, true], ["commit-is-judged-by-a-sound-plan", true, true], ["head-has-its-settings", true, true],
    ]);
  });

  test("a call that is listed with a difference is excused while the rule of that difference answers it, and fails where another rule or none does", async () => {
    const typed = command('bash "/p/hooks/session-poker.sh" order lift');
    const plan = `${PROJECT}/.bionic/docs/plans/wave-01-made.plan.md`;
    // The session directs the run it is bound to, and so may call the tool.
    const directing = { ...typed, files: { ...typed.files, [`${STATE}/engaged-${SESSION}.state`]: `plan=${plan}\n`, ".bionic/docs/plans/wave-01-made.plan.md": "---\ncanonical_sdlc_version: 15\n---\n" } };
    const recordings = recordingOf([[directing, "nothing"], [directing, MERGE], [directing, "nothing"], [directing, FORCED], [command("git push --force origin main"), "nothing"]]);
    const excused = [1, 2, 4, 5].map((n) => ["made.test.sh", String(n), "before a shell command", "none -> asked by directing-call-asks, difference 21"]);
    const comes = async (files: Parameters<typeof planted>[0]): Promise<readonly string[]> => shownOf(await replay({ recordings, excused, plugin: planted(files) }));
    expect(await comes({})).toEqual([
      "difference", "failing: asked by actions-asked -> asked by directing-call-asks", "failing: none -> asked by directing-call-asks", "failing: refused by no-forced-push -> asked by directing-call-asks",
      "failing: none -> refused by no-forced-push, no-push-to-protected-branch, push-runs-on-its-own-branch",
    ]);
    const callers = "ts/domain/permissions/callers.ts";
    expect((await comes({ [callers]: instead('(directs && permission === "judged" ?', '(directs && permission !== "judged" ?') }))[0]).toBe("failing: none -> refused by no-yes-at-the-prompt-in-auto-mode");
    expect((await comes({ [callers]: instead("(called.directs ? { does", "(!called.directs ? { does") }))[1]).toBe("failing: asked by actions-asked -> none");
  }, 120_000);

  test("a sentence of the shell is told by its words, and by its heading where the rest was cut short", () => {
    const rules = (text: string): readonly string[] => ofTheShell()(text).carriers.flatMap((one) => (one.by === "rule" ? [one.rule] : []));
    expect(rules(FORCED.refused)).toEqual(["no-forced-push"]);
    expect(rules("bionic: suite-run refused — a backgrounded suite's result is never read (run it in the foreground)\n\nA backgrounded suite\n+1 more")).toEqual(["heavy-command-runs-in-the-foreground"]);
    expect(rules("bionic: commit refused — AC-1.1 has placeholder evidence evidence (record what actually ran)")).toEqual(["criterion-has-its-evidence"]);
    // The further words of this one are also those of what 3.0.0 does otherwise on purpose, which its heading is not about.
    const inAnAgent = "bionic: run refused — this command belongs in a subagent (dispatch it with the Agent tool)\n\nFix: give this Bash call a timeout of 6000 to 9000 ms; under 6000 ms the command could not be stopped, and say why, before the harness's own timeout";
    expect(ofTheShell()(inAnAgent)).toEqual({ carriers: [{ by: "rule", rule: "heavy-command-goes-to-an-agent" }], beside: [] });
    expect(rules("bionic: push refused — nothing bionic ever said (do something else)")).toEqual([]);
  }, 120_000);

  test("what a refusal is headed by decides whether a difference excuses it, and never the words around its heading", async () => {
    const runIsClosed = "evidence-gate: bound plan closed — /p/a.plan.md; this session has no open run";
    const ofOldForm = "bionic: commit refused — this plan declares an unsupported sdlc version (set the supported version)";
    const ofARule = "bionic: push refused — this is a force push (push from your own terminal)";
    const oldWords = "canonical-sdlc evidence-gate: plan declares canonical_sdlc_version: '13'.\nPlan: /p/a.plan.md\nFix: set 'canonical_sdlc_version: 15' — a plan is written at 15.";
    // Each of the words around a heading carries a refusal where nothing heads it.
    expect(ofTheShell()(runIsClosed).carriers).toEqual([rule("call-has-an-open-run")]);
    expect(ofTheShell()(oldWords).carriers).toEqual([difference(12)]);

    expect(ofTheShell()(`${runIsClosed}\n${ofOldForm}`)).toEqual({ carriers: [difference(12)], beside: ["call-has-an-open-run"] });
    expect(ofTheShell()(`${ofARule}\n${oldWords}`)).toEqual({ carriers: [rule("no-forced-push")], beside: [] });
    // The shell prints this heading whole, and the four commands it lets through below it.
    const unloaded = "bionic: load refused — a-wall cannot load the bionic library (run /bionic:doctor)";
    expect(ofTheShell()(`${unloaded}\n\n    claude plugin install bionic@bionic`)).toEqual({ carriers: [difference(5), difference(12)], beside: ["missing-plugin-comes-back-with-bionic"] });
    // Two refusals in one answer: the one a rule heads is not excused by the other.
    expect(ofTheShell()(`${ofOldForm}\n${ofARule}`).carriers).toEqual([rule("no-forced-push"), difference(12)]);
    const answers = [`${runIsClosed}\n${ofOldForm}`, `${ofARule}\n${oldWords}`, `${ofOldForm}\n${ofARule}`];
    const outcomes = await replay({ recordings: recordingOf(answers.map((refused) => [command("ls"), { refused }] as const)) });
    expect(outcomes.map((one) => ("what" in one ? [one.is, one.what] : [one.is]))).toEqual([
      ["difference", "refused by difference 12, beside call-has-an-open-run -> none"], ["failing", "refused by no-forced-push -> none"], ["failing", "refused by no-forced-push -> none"],
    ]);
  }, 120_000);

  test("a recorded call is put to the shipped plugin in its own world, and the two answers are held to each other", async () => {
    const made = recordingOf([
      [command("ls"), "nothing"],
      [command("git push --force origin main"), FORCED],
      [command("gh pr merge 5 --merge --match-head-commit 0123456789abcdef0123456789abcdef01234567"), MERGE],
      [command("git push --force origin main"), "nothing"],
      [command("ls"), FORCED],
      [{ input: { session_id: undefined } }, "nothing"],
      [{ door: "hooks/stop.sh", input: { hook_event_name: "Stop" } }, "nothing"],
    ]);
    const outcomes = await replay({ recordings: made });
    expect(shownOf(outcomes)).toEqual([
      "same", "same", "same", "failing: none -> refused by no-forced-push, no-push-to-protected-branch, push-runs-on-its-own-branch", "failing: refused by no-forced-push -> none", "not-carried: call with no session",
    ]);
    expect(outcomes.map((one) => `${one.test} ${String(one.n)} ${one.event}`)[2]).toBe("made.test.sh 3 before a shell command");
    expect(outcomes.flatMap((one) => ("ms" in one ? [one.ms] : [])).filter((ms) => ms > 0 && ms < 60_000)).toHaveLength(5);
    expect(notReplayed(made)).toEqual(new Map([["before an agent's start", 0], ["a permission request", 0], ["the end of a turn and the stop of an agent", 1]]));
  }, 120_000);

  test("each call of a test file finds the world it was recorded in, and nothing of the call before it", async () => {
    const pushed = command("git push origin HEAD");
    const without = { ...pushed, files: Object.fromEntries(Object.entries(pushed.files ?? {}).filter(([path]) => !path.includes("engaged-"))) };
    const onAnother = { ...pushed, files: { ...pushed.files, ".git/HEAD": "ref: refs/heads/topic\n" } };
    // The first session is active and on the protected branch, the second is not active, and the third is active on another branch.
    const outcomes = await replay({ recordings: recordingOf([[pushed, "nothing"], [without, "nothing"], [onAnother, "nothing"]]) });
    expect(shownOf(outcomes)).toEqual(["failing: none -> refused by no-push-to-protected-branch, push-runs-on-its-own-branch", "same", "same"]);

    // A core that puts the session on another branch, and takes a folder away, has done so for its own call alone.
    const worlds = join(realpathSync(mkdtempSync(join(tmpdir(), "worlds-"))), "each");
    const changes = does(`cd "$CLAUDE_PROJECT_DIR/.git" && echo "ref: refs/heads/topic" > HEAD && mv refs others && mkdir -p closed/in && chmod 0 closed && pwd >> ${worlds}`);
    const changing = planted({ "ts/events/joining.ts": instead('decision: "refused", reasons: refusals', `decision: (${changes}, "refused" as const), reasons: refusals`) });
    const twice = await replay({ recordings: recordingOf([[pushed, "nothing"], [pushed, "nothing"]]), plugin: changing });
    expect(shownOf(twice)).toEqual(Array.from({ length: 2 }, () => "failing: none -> refused by no-push-to-protected-branch, push-runs-on-its-own-branch"));
    // Nothing of a world is left once its calls are answered, what was closed in it neither.
    const stood = readFileSync(worlds, "utf8").trimEnd().split("\n").map((path) => path.slice(0, path.indexOf("/", path.indexOf("/replay-") + 1)));
    expect(stood.map((folder) => [existsSync(dirname(folder)), existsSync(folder)])).toEqual([[true, false], [true, false]]);
  }, 120_000);

  test("a core that is asked about recorded calls has the second of each as its time, and no other core has", () => {
    const folder = realpathSync(mkdtempSync(join(tmpdir(), "second-")));
    writeFileSync(join(folder, SECOND), "1800000000");
    const next = does(`printf 1800000007 > ${join(folder, SECOND)}`);
    const timesIn = (env: Readonly<Record<string, string>>): readonly number[] => {
      const { stdout, stderr } = spawnSync(process.execPath, ["--preload", join(ROOT, "tests/replay/pinned.ts"), "-e", `const first = Date.now(); ${next}; console.log(String(first), String(Date.now()))`], { env: { CLAUDE_PLUGIN_ROOT: SHIPPED, ...env } });
      if (stderr.length > 0) throw new Error(stderr.toString());
      return stdout.toString().split(" ").map(Number);
    };
    expect(timesIn({ [ASKED_IN]: folder })).toEqual([1_800_000_000_000, 1_800_000_007_000]);
    expect(timesIn({}).filter((time) => Math.abs(time - Date.now()) < 60_000)).toHaveLength(2);
  }, 120_000);

  test("what the machine is busy with changes no answer: a heavy command finds the calm machine the shell was recorded on", async () => {
    const typed = command("npm test");
    const byAnAgent = { ...typed, input: { ...(typeof typed.input === "string" ? {} : typed.input), agent_id: "a1", agent_type: "general-purpose" } };
    const full = planted({ "ts/system/load.ts": instead("  const free = process.platform", "  const free = 1 > 0 ? 0 : process.platform") });
    const [found] = await replay({ recordings: recordingOf([[byAnAgent, "nothing"]]), plugin: full });
    expect(found?.is === "same" ? found.ms < 15_000 : found).toBe(true);
  }, 120_000);

  test("calls of one folder, one session and one environment are put to one core, and a core that gave no answer is put no other call", async () => {
    const forced = command("git push --force origin main");
    const elsewhere = { ...forced, env: { ...forced.env, ANOTHER: "1" } };
    const begins = "export async function openProgram(over: AbortSignal): Promise<Program> {\n";
    const starts = noting();
    const counted = planted({ "ts/claude-code/program.ts": instead(begins, `${begins}  ${starts.note};\n`) });
    const made = recordingOf([[forced, FORCED], [elsewhere, FORCED], [forced, FORCED], [command("ls"), "nothing"]]);
    expect(shownOf(await replay({ recordings: made, plugin: counted }))).toEqual(["same", "same", "same", "same"]);
    expect(starts.count()).toBe(2);

    const again = noting();
    const standing = planted({
      "ts/claude-code/program.ts": instead(begins, `${begins}  ${again.note};\n`), "hooks/hooks.json": instead('"timeout": 60', '"timeout": 1'),
      "ts/events/joining.ts": instead('decision: "refused", reasons: refusals', 'decision: (Bun.sleepSync(2000), "refused" as const), reasons: refusals'),
    });
    await replay({ recordings: recordingOf([[forced, FORCED], [command("ls"), "nothing"]]), plugin: standing });
    expect(again.count()).toBe(4);
  }, 120_000);

  test("a call that was answered is never put again, however wrong the answer is and where its handler failed", async () => {
    const made = recordingOf([[command("git push --force origin main"), FORCED]]);
    const handler = "...(await beforeCommand(input, course))";
    const wrongly = (answers: string): readonly (readonly [string, string])[] => [
      [`...(${answers}, { refusals: [], questions: [] })`, "refused by no-forced-push -> none"],
      [`...(${answers}, await Promise.reject<object>(new Error("broken")))`, "refused by no-forced-push -> refused by no rule: Error: broken"],
    ];
    for (const at of [0, 1]) {
      const answers = noting();
      const [answer = "", comes = ""] = wrongly(answers.note)[at] ?? [];
      const [found] = await replay({ recordings: made, plugin: planted({ "ts/events/before-shell-command.ts": instead(handler, answer) }) });
      expect(found?.is === "failing" ? [found.what, found.late] : found).toEqual([comes, 0]);
      expect(answers.count()).toBe(1);
    }
  }, 120_000);

  test("the line that sums up a replay has each class, how often a time ran out, and the calls not replayed", () => {
    const one = (n: number, late: number): Outcome => ({ test: "a", n, event: "before a shell command", is: "same", before: shell("none"), now: program("none"), ms: 1, late });
    const waiting = new Map([["an event", 7]]);
    expect(summed([one(1, 0), one(2, 2), one(3, 1)], waiting)).toBe("replayed: same 3; time ran out 3 times, in 2 calls; not yet replayed: an event 7");
    expect(summed([one(1, 0)], waiting)).toBe("replayed: same 1; time ran out 0 times, in 0 calls; not yet replayed: an event 7");
  });

  test("a refusal that is turned into a question fails the call it was recorded for", async () => {
    const made = recordingOf([[command("git push --force origin main"), FORCED]]);
    const asking = planted({ "ts/events/joining.ts": instead('decision: "refused", reasons: refusals', 'decision: "asked", reasons: refusals') });
    const [found] = await replay({ recordings: made, plugin: asking });
    expect(found?.is === "failing" ? [found.before.decision, found.now.decision] : found).toEqual(["refused", "asked"]);
  }, 120_000);

  test("a call whose time ran out, as on a machine that stood still, is put again, and fails where it runs out each time", async () => {
    const made = recordingOf([[command("git push --force origin main"), FORCED]]);
    const stood = join(realpathSync(mkdtempSync(join(tmpdir(), "stood-"))), "once");
    const standing = (stands: string): string => planted({
      "hooks/hooks.json": instead('"timeout": 60', '"timeout": 2'),
      "ts/events/joining.ts": instead('decision: "refused", reasons: refusals', `decision: (${stands}, "refused" as const), reasons: refusals`),
    });
    const [once] = await replay({ recordings: made, plugin: standing(`${does(`mkdir ${stood}`)}.exitCode === 0 && Bun.sleepSync(4000)`) });
    expect(once?.is === "same" ? once.late : once).toBe(1);
    const [always] = await replay({ recordings: made, plugin: standing("Bun.sleepSync(4000)") });
    expect(always?.is === "failing" ? [always.late, always.what] : always).toEqual([3, "refused by no-forced-push -> refused by no rule: its time ran out"]);
  }, 120_000);

  test("a recording that cannot be read ends the replay", async () => {
    const made = (): string => recordingOf([[command("ls"), "nothing"]]);
    const calls = (at: string): string => join(at, "calls/made.test.sh.jsonl");
    expect(shownOf(await replay({ recordings: made() }))).toEqual(["same"]);

    const halfLine = made();
    appendFileSync(calls(halfLine), '{"test":"made.test.sh"\n');
    await expect(replay({ recordings: halfLine })).rejects.toThrow("cannot be read at made.test.sh.jsonl:2");
    const noAnswer = made();
    writeFileSync(calls(noAnswer), readFileSync(calls(noAnswer), "utf8").replace(/"out":\{[^}]*\},/, ""));
    await expect(replay({ recordings: noAnswer })).rejects.toThrow("cannot be read at made.test.sh.jsonl:1");
    const noContent = made();
    writeFileSync(join(noContent, "objects.idx"), "");
    await expect(replay({ recordings: noContent })).rejects.toThrow("no content");
    const damaged = made();
    writeFileSync(join(damaged, "objects"), Buffer.alloc(readFileSync(join(damaged, "objects")).length, 1));
    await expect(replay({ recordings: damaged })).rejects.toThrow("incorrect header check");
    const nowhere = made();
    writeFileSync(join(nowhere, "made-in"), "/tmp/elsewhere\n");
    await expect(replay({ recordings: nowhere })).rejects.toThrow("no run folder of a recording");
  }, 120_000);

  test("a call that fails or is excused is listed by its own line alone, and a line goes with what it lists", () => {
    const failing = (n: number, what: string): Outcome => ({ test: "a", n, event: "before a shell command", is: "failing", what, before: shell("none"), now: program("none"), ms: 1, late: 0 });
    const line = (n: string, what: string): readonly string[] => ["a", n, "before a shell command", what];
    expect(unlisted([failing(1, "x"), failing(2, "x")], [line("1", "x"), line("2", "x")])).toEqual([]);
    expect(unlisted([failing(1, "x"), failing(2, "x")], [line("1", "x")])).toEqual(["a 2: fails and is not listed: x"]);
    expect(unlisted([failing(1, "x")], [line("1", "y")])).toEqual(["a 1: fails otherwise than it is listed: x"]);
    expect(unlisted([{ test: "a", n: 1, event: "before a shell command", is: "not-carried", why: "" }], [line("1", "x")])).toEqual(["a 1: does not fail, so its line goes"]);
    expect(unlisted([], [line("1", "x")])).toEqual(["a 1: does not fail, so its line goes"]);
    expect(unlisted([failing(1, "x")], [line("1", "x"), line("1", "x")])).toEqual(["a 1: is listed twice"]);

    const excused = (n: number, what: string): Outcome => ({ test: "a", n, event: "before a shell command", is: "difference", numbers: [12], what, before: shell("none"), now: program("none"), ms: 1, late: 0 });
    expect(unlisted([excused(1, "x"), failing(2, "y")], [line("1", "x")], "difference")).toEqual([]);
    expect(unlisted([excused(1, "x"), failing(2, "y")], [line("2", "y")])).toEqual([]);
    expect(unlisted([excused(1, "x")], [], "difference")).toEqual(["a 1: differs and is not listed: x"]);
    expect(unlisted([excused(1, "x")], [line("1", "y")], "difference")).toEqual(["a 1: differs otherwise than it is listed: x"]);
    expect(unlisted([failing(1, "x")], [line("1", "x")], "difference")).toEqual(["a 1: does not differ, so its line goes"]);
  });

  test.skipIf(!isRecorded)(`every recorded call of the two events is in one of four classes, and the calls of the other three are counted${NOT_RUN}`, async () => {
    const outcomes = await recorded();
    const counts = countsOf(outcomes);
    console.log(summed(outcomes, notReplayed()));
    expect([...counts.keys()].sort()).toEqual(["difference", "failing", "not-carried", "same"]);
    expect(counts.get("same") ?? 0).toBeGreaterThan(500);

    const reasons = new Set(listed().map(({ what }) => what));
    expect(outcomes.flatMap((one) => (one.is === "not-carried" && !reasons.has(one.why) ? [`${one.test} ${String(one.n)}`] : []))).toEqual([]);
    expect([...notReplayed().keys()]).toEqual([...NOT_YET.values()]);
    expect([...notReplayed().values()].every((count) => count > 0)).toBe(true);
    expect(unlisted(outcomes, OWED)).toEqual([]);
    expect(unlisted(outcomes, EXCUSED, "difference")).toEqual([]);
  }, 1_800_000);
});
