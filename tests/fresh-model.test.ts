// A question put to a fresh model, from the program that is started for it to the answer that is read. The program is a stand-in of its
// name, first on the path: nothing here starts the real one, and every value of the environment is made up.
import "./preload.ts";
import { afterEach, describe, expect, test } from "bun:test";
import { existsSync, readdirSync, readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { FRESH_MODEL } from "../payload/ts/claude-code/fresh-model.ts";
import type { OpinionAnswer, OpinionQuestion } from "../payload/ts/domain/steps/opinions.ts";
import { questionInWords } from "../payload/ts/messages/second-opinion.ts";
import { ANSWER_SECONDS, askerWith } from "../payload/ts/operations/fresh-model.ts";
import { idOf } from "./formats/samples.ts";
import { WITH_BUN, type World } from "./start/planted.ts";
import { git } from "./support/host.ts";
import { AGREES, type Answers, modelStandIn, type ModelStandIn, objecting, printed } from "./support/model-stand-in.ts";
import { SESSION } from "./support/recorded-session.ts";
import { committed, put, repositoryWorld } from "./support/run-on-disk.ts";

const LIMIT = 60_000;
const CALL: OpinionQuestion = { of: "call", cause: "the clay leaks", decided: "a pond of stone", belongs: "src/pond.ts" };
const PATH = process.env["PATH"];
const made: string[] = [];
afterEach(() => {
  process.env["PATH"] = PATH;
  for (const name of made.splice(0)) delete process.env[name];
});
/** Puts a made-up value under a name that the environment of this test does not hold. */
function named(name: string): void {
  if (Object.hasOwn(process.env, name)) return;
  made.push(name);
  process.env[name] = `/made-up-${name}`;
}
const isRunning = (id: number): boolean => {
  try {
    return process.kill(id, 0);
  } catch {
    return false;
  }
};

/** What came of one question, with the stand-in that was asked. */
async function asked(question: OpinionQuestion, answers: Answers, { seconds = ANSWER_SECONDS, over = new AbortController().signal }: { readonly seconds?: typeof ANSWER_SECONDS; readonly over?: AbortSignal } = {}): Promise<{ readonly said: OpinionAnswer; readonly model: ModelStandIn }> {
  const model = modelStandIn(answers);
  process.env["PATH"] = `${model.bin}:${WITH_BUN}`;
  const ask = askerWith(FRESH_MODEL, { call: idOf("tool-call", "toolu_asks"), caller: { session: idOf("session", SESSION), agent: null, run: null }, over }, seconds);
  return { said: await ask(question), model };
}
/** The only call there was. */
function only({ asked: calls }: ModelStandIn) {
  const [one, ...more] = calls();
  if (one === undefined || more.length > 0) throw new Error(`the model was asked ${more.length + (one === undefined ? 0 : 1)} times`);
  return one;
}

/** A project with two commits, of which the first holds notes of bionic's own where they are said to be under git. */
function project(notes: boolean): { readonly one: World; readonly first: string; readonly last: string } {
  const one = repositoryWorld();
  put(join(one.project, ".bionic/docs/plan.md"), "the notes of the run\n");
  if (notes) git(one.project, "add", "-f", ".bionic/docs/plan.md");
  const first = committed(one.project, { "src/pond.ts": "export const deep = 1;\n" });
  return { one, first, last: committed(one.project, { "src/pond.ts": "export const deep = 2;\n", "docs/a.md": "# A\n" }) };
}
const codeOf = ({ project: at }: World, commit: string) => ({ project: at, commit: idOf("commit", commit) });
const changeOf = (one: World, commit: string, change = "the lines"): OpinionQuestion => ({ of: "change", change: { raw: change }, code: codeOf(one, commit) });
const worktreesOf = (one: World): readonly string[] => git(one.project, "worktree", "list", "--porcelain").split("\n").filter((line) => line.startsWith("worktree "));

describe("what comes back", () => {
  const silent = (reason: string): OpinionAnswer => ({ result: "no-answer", reason, stands: null });
  const answered: readonly (readonly [string, Answers, OpinionAnswer])[] = [
    ["an agreement", AGREES, { result: "agrees", reason: "", stands: null }],
    ["an agreement with words round it", printed('I looked {twice}.\n```json\n{"ok": true, "reason": "fine", "searched": [{"for": "a", "nearest": "a.ts:1", "same": true}]}\n```\nThat is all.'), { result: "agrees", reason: "", stands: null }],
    ["an objection", objecting("It leaks.\n\tStill."), { result: "objects", reason: "It leaks. Still.", stands: null }],
    ["an objection that names code which stands", objecting("It stands.", "src/pond.ts:12 deep", "src/well.ts:3"), { result: "objects", reason: "It stands.", stands: "src/pond.ts:12 deep · src/well.ts:3" }],
    ["an objection that names no line", objecting("It stands.", "src/pond.ts"), { result: "objects", reason: "It stands.", stands: null }],
    ["words that hold no answer", printed("I would rather not judge this one."), silent("what came back holds no answer that can be read.")],
    ["an object without a verdict", printed('{"ok": "yes"}'), silent("what came back holds no answer that can be read.")],
    ["what the program does not print", { prints: "Error: not JSON at all\n" }, silent("what came back holds no answer that can be read.")],
    ["nothing", { prints: "" }, silent("what came back holds no answer that can be read.")],
    ["an answer of a program that failed", { ...AGREES, code: 3 }, silent("claude ended with the code 3.")],
  ];
  test.each(answered)("%s is read", async (_, answers, gives) => {
    const { said, model } = await asked(CALL, answers);
    expect(said).toEqual(gives);
    expect(model.asked()).toHaveLength(1);
  }, LIMIT);

  test("a secret in what the model says is covered", async () => {
    const secret = `ghp_${"a1B2".repeat(9)}`;
    const { said } = await asked(CALL, objecting(`It prints ${secret}.`, `src/a.ts:1 ${secret}`));
    expect([said.result, said.reason.startsWith("It prints "), said.stands?.startsWith("src/a.ts:1 ")]).toEqual(["objects", true, true]);
    expect(JSON.stringify(said)).not.toContain(secret);
  }, LIMIT);

  test("an answer that does not come in its time is none, and the program is ended", async () => {
    const { said, model } = await asked(CALL, "never", { seconds: { ...ANSWER_SECONDS, call: 2 } });
    expect(said).toEqual(silent("no answer came within 2 seconds."));
    expect(model.processes()).toHaveLength(1);
    expect(model.processes().map(isRunning)).toEqual([false]);
  }, LIMIT);
  test("nor is one waited for once the call is called off", async () => {
    const [over, begun] = [new AbortController(), performance.now()];
    const asking = asked(CALL, "never", { over: over.signal });
    setTimeout(() => { over.abort(); }, 1500);
    const { said, model } = await asking;
    expect([said.result, model.processes().map(isRunning)]).toEqual(["no-answer", [false]]);
    // The stand-in ends by itself after 30 seconds.
    expect(performance.now() - begun).toBeLessThan(20_000);
  }, LIMIT);
  test("a design has 200 seconds and every other question 90", () => { expect(ANSWER_SECONDS).toEqual({ call: 90, change: 90, design: 200 }); });

  test("where there is no such program it is said so", async () => {
    process.env["PATH"] = WITH_BUN;
    const ask = askerWith(FRESH_MODEL, { call: idOf("tool-call", "toolu_asks"), caller: { session: idOf("session", SESSION), agent: null, run: null }, over: new AbortController().signal });
    expect(await ask(CALL)).toEqual(silent("no program named claude is on the path."));
  }, LIMIT);
  test("a program of its name that lies in the project is not started", async () => {
    const { one, last } = project(false);
    const bin = join(one.project, "bin");
    put(join(bin, "claude"), "#!/bin/sh\n: > ran\n");
    git(one.project, "add", "bin/claude");
    git(one.project, "update-index", "--chmod=+x", "bin/claude");
    Bun.spawnSync(["chmod", "+x", join(bin, "claude")]);
    process.env["PATH"] = `${bin}:${WITH_BUN}`;
    const ask = askerWith(FRESH_MODEL, { call: idOf("tool-call", "toolu_asks"), caller: { session: idOf("session", SESSION), agent: null, run: null }, over: new AbortController().signal });
    const said = await ask(changeOf(one, last));
    expect(said).toEqual(silent(`claude was not started, because it lies in the project, at ${join(bin, "claude")}.`));
  }, LIMIT);
});

describe("how it is asked", () => {
  const FLAGS = (tools: string): readonly string[] =>
    ["-p", "--model", "claude-opus-5-6", "--setting-sources", "", "--tools", tools, "--no-session-persistence", "--system-prompt", "You answer the question you are given.", "--output-format", "json"];

  test("a decision is put in an empty folder that is gone after, with nothing to look at and the whole question on the standard input", async () => {
    const { model } = await asked(CALL, AGREES);
    const { folder, holds, words, question } = only(model);
    expect({ holds, words, question }).toEqual({ holds: [], words: FLAGS(""), question: questionInWords(CALL, FRESH_MODEL.asReported).raw });
    expect([existsSync(dirname(folder)), existsSync(folder)]).toEqual([true, false]);
  }, LIMIT);

  test.each([["without", false], ["with", true]] as const)("a change is put where the code stands as the change leaves it, in a project %s notes under git, and the agent sees none of them", async (_, notes) => {
    const { one, first, last } = project(notes);
    for (const [commit, holds] of [[last, [".git", ".gitignore", "docs", "src"]], [first, [".git", ".gitignore", "src"]]] as const) {
      const { said, model } = await asked(changeOf(one, commit), AGREES);
      const call = only(model);
      expect({ result: said.result, holds: call.holds.toSorted(), words: call.words, lies: dirname(call.folder) }).toEqual({
        result: "agrees", holds: [...holds], words: [...FLAGS("Read,Grep,Glob"), "--strict-mcp-config"], lies: join(one.project, ".worktrees"),
      });
    }
    expect([worktreesOf(one), readdirSync(join(one.project, ".worktrees"))]).toEqual([[`worktree ${one.project}`], []]);
    expect([readFileSync(join(one.project, ".bionic/docs/plan.md"), "utf8"), git(one.project, "rev-parse", "HEAD"), git(one.project, "status", "--porcelain")]).toEqual(["the notes of the run\n", last, ""]);
  }, LIMIT);
  test("a design too is put where the code stands, and where that cannot be laid out nobody is asked", async () => {
    const { one, last } = project(false);
    const design = { of: "design", design: "a pond", requirements: null, change: null } as const;
    const { said, model } = await asked({ ...design, code: codeOf(one, last) }, objecting("It leaks."));
    expect([said.result, only(model).holds.toSorted()]).toEqual(["objects", [".git", ".gitignore", "docs", "src"]]);
    for (const [code, begins] of [[null, "git did not say"], [codeOf(one, "0".repeat(40)), "the code it was to read could not be laid out: "]] as const) {
      const none = await asked({ ...design, code }, AGREES);
      expect([none.said.result, none.said.reason.startsWith(begins), none.model.asked()]).toEqual(["no-answer", true, []]);
    }
    expect(worktreesOf(one)).toHaveLength(1);
  }, LIMIT);

  test("a change longer than a command line may be is put whole", async () => {
    const { one, last } = project(false);
    const change = "+ a line of the change\n".repeat(60_000);
    const { said, model } = await asked(changeOf(one, last, change), AGREES);
    expect([said.result, change.length > 1_000_000, only(model).question.includes(change)]).toEqual(["agrees", true, true]);
  }, LIMIT);
  test("a program that ends before it has read the question gives no answer, and breaks nothing", async () => {
    const { one, last } = project(false);
    const { said } = await asked(changeOf(one, last, "+ a line of the change\n".repeat(60_000)), "unheard");
    expect(said).toMatchObject({ result: "no-answer", reason: "what came back holds no answer that can be read." });
  }, LIMIT);

  test("the program is handed the names it signs in by and no other of the environment, and no value of them is told", async () => {
    const own = ["CLAUDE_CONFIG_DIR", "USER", "ANTHROPIC_API_KEY", "ANTHROPIC_AUTH_TOKEN", "ANTHROPIC_BASE_URL", "CLAUDE_CODE_OAUTH_TOKEN", "HTTPS_PROXY", "HTTP_PROXY", "NO_PROXY", "NODE_EXTRA_CA_CERTS"];
    const others = ["GH_TOKEN", "GITHUB_TOKEN", "SSH_AUTH_SOCK", "AWS_SECRET_ACCESS_KEY", "CLAUDE_CODE_SESSION_ID", "CLAUDE_PROJECT_DIR"];
    for (const name of [...own, ...others]) named(name);
    const { said, model } = await asked(CALL, { prints: "", code: 4 });
    const call = only(model);
    expect([own.filter((name) => !call.names.includes(name)), others.filter((name) => call.names.includes(name))]).toEqual([[], []]);
    expect(said.reason).toBe("claude ended with the code 4.");
    expect([call.question, ...call.words].some((text) => text.includes("made-up"))).toBe(false);
  }, LIMIT);
});
