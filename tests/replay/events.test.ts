// The recorded calls of the events before a shell command and before a file write, put to the new program. Each gives the shell's
// decision and, where it refused or asked, the shell's rule; or the record of differences names why not; or the converter could not
// carry it, and says why; or it stands by its name in failing.tsv, where it is owed. No call is in none of the four.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { spawnSync } from "node:child_process";
import { appendFileSync, mkdtempSync, readFileSync, realpathSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { ROOT } from "../../tools/ts/sandbox.ts";
import { instead, planted, SHIPPED } from "../start/planted.ts";
import { listed } from "./convert.ts";
import { command, FORCED, MERGE, recordingOf } from "./made.ts";
import { ASKED_IN, SECOND } from "./pinned.ts";
import { type Before, compared, countsOf, isRecorded, NOT_RUN, NOT_YET, type Now, notReplayed, type Outcome, OWED, recorded, replay, ofTheShell, summed, unlisted } from "./run.ts";

const rule = (name: string): Before["carriers"][number] => ({ by: "rule", rule: name });
const shell = (decision: Before["decision"], ...carriers: Before["carriers"]): Before => ({ decision, carriers });
const program = (decision: Now["decision"], ...rules: readonly string[]): Now => ({ decision, rules, fault: null });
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
    expect(compared(shell("refused", { by: "difference", number: 12 }), program("none"))).toEqual({ is: "difference", numbers: [12] });
    expect(compared(shell("refused", { by: "no-rule", reason: "words only" }), program("none"))).toEqual({ is: "failing", what: "refused -> none" });
    // An answer that came from no rule is no answer, whatever the shell's was and whatever is known of it.
    const broken: Now = { decision: "refused", rules: [], fault: "the core cannot run" };
    expect(compared(shell("refused", { by: "difference", number: 12 }), broken)).toEqual({ is: "failing", what: "refused -> refused by no rule: the core cannot run" });
    expect(compared(shell("none"), { ...broken, decision: "none" })).toEqual({ is: "failing", what: "none -> none by no rule: the core cannot run" });
  });

  test("a sentence of the shell is told by its words, and by its heading where the rest was cut short", () => {
    const rules = (text: string): readonly string[] => ofTheShell()(text).flatMap((one) => (one.by === "rule" ? [one.rule] : []));
    expect(rules(FORCED.refused)).toEqual(["no-forced-push"]);
    expect(rules("bionic: suite-run refused — a backgrounded suite's result is never read (run it in the foreground)\n\nA backgrounded suite\n+1 more")).toEqual(["heavy-command-runs-in-the-foreground"]);
    expect(rules("bionic: commit refused — AC-1.1 has placeholder evidence evidence (record what actually ran)")).toEqual(["criterion-has-its-evidence"]);
    // The further words of this one are also those of what 3.0.0 does otherwise on purpose, which its heading is not about.
    const inAnAgent = "bionic: run refused — this command belongs in a subagent (dispatch it with the Agent tool)\n\nFix: give this Bash call a timeout of 6000 to 9000 ms; under 6000 ms the command could not be stopped, and say why, before the harness's own timeout";
    expect(ofTheShell()(inAnAgent)).toEqual([{ by: "rule", rule: "heavy-command-goes-to-an-agent" }]);
    expect(rules("bionic: push refused — nothing bionic ever said (do something else)")).toEqual([]);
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
    const changes = does('cd "$CLAUDE_PROJECT_DIR/.git" && echo "ref: refs/heads/topic" > HEAD && mv refs others');
    const changing = planted({ "ts/events/joining.ts": instead('decision: "refused", reasons: refusals', `decision: (${changes}, "refused" as const), reasons: refusals`) });
    const twice = await replay({ recordings: recordingOf([[pushed, "nothing"], [pushed, "nothing"]]), plugin: changing });
    expect(shownOf(twice)).toEqual(Array.from({ length: 2 }, () => "failing: none -> refused by no-push-to-protected-branch, push-runs-on-its-own-branch"));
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

  test("a failing call is excepted by its own line alone, and a line goes with its failure", () => {
    const failing = (n: number, what: string): Outcome => ({ test: "a", n, event: "before a shell command", is: "failing", what, before: shell("none"), now: program("none"), ms: 1, late: 0 });
    const line = (n: string, what: string): readonly string[] => ["a", n, "before a shell command", what];
    expect(unlisted([failing(1, "x"), failing(2, "x")], [line("1", "x"), line("2", "x")])).toEqual([]);
    expect(unlisted([failing(1, "x"), failing(2, "x")], [line("1", "x")])).toEqual(["a 2: fails and is not listed: x"]);
    expect(unlisted([failing(1, "x")], [line("1", "y")])).toEqual(["a 1: fails otherwise than it is listed: x"]);
    expect(unlisted([{ test: "a", n: 1, event: "before a shell command", is: "not-carried", why: "" }], [line("1", "x")])).toEqual(["a 1: does not fail, so its line goes"]);
    expect(unlisted([], [line("1", "x")])).toEqual(["a 1: does not fail, so its line goes"]);
    expect(unlisted([failing(1, "x")], [line("1", "x"), line("1", "x")])).toEqual(["a 1: is listed twice"]);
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
  }, 1_800_000);
});
