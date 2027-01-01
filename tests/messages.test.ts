// The two tables of wordings. What they promise is the compiler's to hold, so each case is the frame of the
// program with rules and messages planted in it, and what is read is what the compiler says and what the program then does.
import "./preload.ts";
import { afterAll, describe, expect, test } from "bun:test";
import { spawnSync } from "node:child_process";
import { cpSync, mkdirSync, mkdtempSync, readdirSync, realpathSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { allRules } from "../payload/ts/domain/declared.ts";
import { wording } from "../payload/ts/messages/wording.ts";
import { ROOT } from "../tools/ts/sandbox.ts";

const PROGRAM = join(ROOT, "payload/ts");
const made: string[] = [];
afterAll(() => {
  for (const path of made) rmSync(path, { recursive: true, force: true });
});

const filesOf = (folder: string): readonly string[] => readdirSync(join(PROGRAM, folder)).filter((name) => name.endsWith(".ts")).map((name) => name.slice(0, -3)).sort();
const MODULES = filesOf("messages/rules");
const GROUPS = filesOf("messages/tell");

/**
 * The core and the two tables as they stand, with every module and every group empty but for the files given. What the program's own
 * modules hold is left out, so that no case rests on it.
 */
function plant(files: Readonly<Record<string, string>>): string {
  const root = realpathSync(mkdtempSync(join(tmpdir(), "messages-")));
  made.push(root);
  for (const path of ["core", "domain/declared.ts", "messages/wording.ts", "messages/rule.ts", "messages/message.ts"]) cpSync(join(PROGRAM, path), join(root, path), { recursive: true });
  const config = { extends: join(PROGRAM, "tsconfig.json"), compilerOptions: { typeRoots: [join(ROOT, "node_modules/@types")] }, include: ["**/*.ts"] };
  const empty = [
    ...MODULES.flatMap((module): [string, string][] => [[`domain/${module}/rules.ts`, rules()], [`messages/rules/${module}.ts`, ruleWordings(module)]]),
    ...GROUPS.map((group): [string, string] => [`messages/tell/${group}.ts`, messages([], [])]),
  ];
  for (const [path, text] of Object.entries({ "package.json": "{ \"type\": \"module\" }", "tsconfig.json": JSON.stringify(config), ...Object.fromEntries(empty), ...files })) {
    mkdirSync(dirname(join(root, path)), { recursive: true });
    writeFileSync(join(root, path), text);
  }
  return root;
}

/** What the compiler says of a planted program: for each fault its file, its number and its first line. */
function faultsOf(root: string): readonly string[] {
  const run = spawnSync(process.execPath, [join(ROOT, "node_modules/typescript/bin/tsc"), "-p", root, "--pretty", "false"], { cwd: root, encoding: "utf8" });
  const faults = run.stdout.split("\n").filter((line) => /^\S/.test(line)).map((line) => line.replace(/\(\d+,\d+\): error/, ""));
  // A compiler that did not run has said nothing either.
  if (run.error !== undefined || run.stderr !== "" || (run.status === 0) !== (faults.length === 0)) throw new Error(`the compiler did not run: ${run.status} ${run.stderr}${run.stdout}`);
  return faults;
}

// ---- planted rules and messages

const rule = (name: string, facts = "{ readonly path: string; readonly lines: number }", maker = "refuses"): string => `  ${maker}({
    name: "${name}", decides: "A planted rule.", appliesTo: "file-write",${maker === "refuses" ? " override: \"never\", measuredAfresh: []," : ""}
    decide: (input: ${facts}): ${facts} | null => (input.lines > 0 ? input : null),
  }),`;
const rules = (...all: readonly string[]): string => `import { asks, chooses, refuses, tells } from "../../core/rule.ts";
export const makers = [asks, chooses, refuses, tells];
export const rules = [
${all.join("\n")}
] as const;
`;
const ruleWordings = (module: string, ...all: readonly string[]): string => `import type { FactsIn } from "../../domain/declared.ts";
import type { rules } from "../../domain/${module}/rules.ts";
import type { Wordings } from "../wording.ts";
export const wordings: Wordings<FactsIn<typeof rules>> = {
${all.join("\n")}
};
`;
const messages = (facts: readonly string[], all: readonly string[]): string => `import type { Wordings } from "../wording.ts";
export type Facts = {
${facts.join("\n")}
};
export const wordings: Wordings<Facts> = {
${all.join("\n")}
};
`;
const worded = (name: string): string => `  "${name}": ({ path, lines }) => \`${name}: \${path} has \${lines.toFixed(0)} lines\`,`;
const declares = (name: string): string => `  readonly "${name}": { readonly path: string; readonly lines: number };`;

describe("WORDING", () => {
  test("a wording is text, and one that says nothing is a fault of the program", () => {
    const said: string = wording("said");
    expect(said).toBe("said");
    for (const nothing of ["", " \n"]) expect(() => wording(nothing)).toThrow("a wording says nothing");
  });
});

describe("TABLES", () => {
  test("every rule and every message finds its own wording, at the size the shell's places may bring", () => {
    const EACH = 230;
    const files: Record<string, string> = {};
    const asked: string[] = [];
    for (const module of MODULES) {
      const names = Array.from({ length: EACH }, (_, i) => `${module}-${i}`);
      files[`domain/${module}/rules.ts`] = rules(...names.map((name, i) => rule(name, `{ readonly path: string; readonly lines: number; readonly f${i}: boolean }`, ["refuses", "asks", "tells"][i % 3])));
      files[`messages/rules/${module}.ts`] = ruleWordings(module, ...names.map(worded));
      asked.push(`wordingOfRule({ rule: "${module}-0", facts: { path: "p", lines: 1, f0: true } })`);
    }
    for (const group of GROUPS) {
      const names = Array.from({ length: 20 }, (_, i) => `of-${group}-${i}`);
      files[`messages/tell/${group}.ts`] = messages(names.map(declares), names.map(worded));
      asked.push(`wordingOfMessage({ message: "of-${group}-7", facts: { path: "m", lines: 2 } })`);
    }
    files["ask.ts"] = `import type { ShellCommandCall } from "./core/calls.ts";
import { allRules, type EventAnswer } from "./domain/declared.ts";
import { type DeclaredMessage, wordingOfMessage } from "./messages/message.ts";
import { wordingOfRule } from "./messages/rule.ts";
type Answer = EventAnswer<ShellCommandCall, DeclaredMessage>;
const said = ({ refusals, questions, context, notice }: Answer): readonly string[] =>
  [...refusals.map((one) => wordingOfRule(one)), ...questions.map((one) => wordingOfRule(one)), ...context.map((one) => wordingOfRule(one)), ...(notice === null ? [] : [wordingOfMessage(notice)])];
const answer: Answer = {
  refusals: [{ rule: "run-0", says: "refuse", facts: { path: "a", lines: 1, f0: true } }],
  questions: [{ rule: "run-1", says: "ask", facts: { path: "a", lines: 2, f1: true } }],
  context: [{ rule: "run-2", says: "tell", facts: { path: "a", lines: 3, f2: true } }],
  rewrite: null,
  notice: { message: "of-task-0", facts: { path: "a", lines: 4 } },
};
console.log(JSON.stringify([allRules.map(({ name }) => name).filter((name) => name.endsWith("-0")), said(answer), ${asked.join(", ")}]));
`;
    const root = plant(files);
    expect(faultsOf(root)).toEqual([]);
    const ran = spawnSync(process.execPath, [join(root, "ask.ts")], { cwd: root, encoding: "utf8" });
    expect(ran.stderr).toBe("");
    const [inOrder, answered, ...said] = JSON.parse(ran.stdout) as readonly unknown[];
    expect(said).toEqual([...MODULES.map((module) => `${module}-0: p has 1 lines`), ...GROUPS.map((group) => `of-${group}-7: m has 2 lines`)]);
    expect(answered).toEqual(["run-0: a has 1 lines", "run-1: a has 2 lines", "run-2: a has 3 lines", "of-task-0: a has 4 lines"]);
    // The order of the design's table, in which a module imports only those before it.
    expect(inOrder).toEqual(["shell-command", "plan", "run", "agents", "evidence", "admission", "steps", "landing", "permissions", "install", "report", "monitor", "close-out"].map((module) => `${module}-0`));
  }, 120_000);

  test("no wording for a name, a wording for no name and a fact that is not there each fail the compiler, in the file that has to change", () => {
    const root = plant({
      // Each of these modules has one fault of its own.
      "domain/plan/rules.ts": rules(rule("worded"), rule("unworded")),
      "messages/rules/plan.ts": ruleWordings("plan", worded("worded")),
      "messages/rules/run.ts": ruleWordings("run", "  \"of-no-rule\": () => \"said\","),
      "domain/agents/rules.ts": rules(rule("kept")),
      "messages/rules/agents.ts": ruleWordings("agents", worded("kept"), "  \"of-no-rule\": () => \"said\","),
      "domain/evidence/rules.ts": rules(rule("counted")),
      "messages/rules/evidence.ts": ruleWordings("evidence", "  \"counted\": ({ branch }) => `${branch}`,"),
      // Nothing is wrong here: a rule that only chooses says nothing, so it has no wording.
      "domain/steps/rules.ts": rules(rule("chosen", undefined, "chooses"), rule("asked", undefined, "asks")),
      "messages/rules/steps.ts": ruleWordings("steps", worded("asked")),
      "domain/landing/rules.ts": rules(rule("only-chosen", undefined, "chooses")),
      "messages/rules/landing.ts": ruleWordings("landing", worded("only-chosen")),
      // And each of these groups.
      "messages/tell/task.ts": messages([declares("task-worded"), declares("task-unworded")], [worded("task-worded")]),
      "messages/tell/run-end.ts": messages([], ["  \"of-no-message\": () => \"said\","]),
      "messages/tell/review.ts": messages([declares("reviewed")], ["  \"reviewed\": ({ branch }) => `${branch}`,"]),
      "messages/tell/setup.ts": messages(["  readonly \"secret\": { readonly typed: RawText };"], ["  \"secret\": ({ typed }) => typed.raw,"]).replace("\n", "\nimport type { RawText } from \"../../core/calls.ts\";\n"),
      // A function of the domain may return any message. The compiler holds it where it is worded.
      "domain/run/said.ts": `import type { Message } from "../../core/rule.ts";
export const declared = (path: string): Message<"task-worded", { readonly path: string; readonly lines: number }> => ({ message: "task-worded", facts: { path, lines: 1 } });
export const undeclared = (path: string): Message<"declared-by-no-group", { readonly path: string }> => ({ message: "declared-by-no-group", facts: { path } });
export const otherFacts = (path: string): Message<"task-worded", { readonly path: string }> => ({ message: "task-worded", facts: { path } });
`,
      "use.ts": `import type { EventAnswer } from "./domain/declared.ts";
import { declared, otherFacts, undeclared } from "./domain/run/said.ts";
import { wordingOfMessage } from "./messages/message.ts";
import { wordingOfRule } from "./messages/rule.ts";
import type { Wording } from "./messages/wording.ts";
export const good: readonly Wording[] = [wordingOfMessage(declared("")), wordingOfRule({ rule: "worded", facts: { path: "", lines: 1 } })];
export const silent: EventAnswer<never, never> = { refusals: [], questions: [], context: [], rewrite: null, notice: null };
export const facts = wordingOfMessage(otherFacts(""));
export const name = wordingOfMessage(undeclared(""));
export const only = wordingOfRule({ rule: "chosen", facts: { path: "", lines: 1 } });
export const typed: Wording = "typed by hand";
export const moved: EventAnswer<never, never> = { ...silent, refusals: [{ rule: "asked", says: "ask", facts: { path: "", lines: 1 } }] };
`,
    });
    const faults = faultsOf(root);
    const expected: readonly (readonly [file: string, ...says: readonly string[]])[] = [
      ["messages/rules/plan.ts", "TS2741: Property 'unworded' is missing"],
      ["messages/rules/run.ts", "TS2322: Type '() => string' is not assignable to type 'never'"],
      ["messages/rules/agents.ts", "'\"of-no-rule\"' does not exist"],
      ["messages/rules/evidence.ts", "TS2339: Property 'branch' does not exist"],
      ["messages/rules/landing.ts", "is not assignable to type 'never'", "'path' implicitly", "'lines' implicitly"],
      ["messages/tell/task.ts", "TS2741: Property '\"task-unworded\"' is missing"],
      ["messages/tell/run-end.ts", "TS2322: Type '() => string' is not assignable to type 'never'"],
      ["messages/tell/review.ts", "TS2339: Property 'branch' does not exist"],
      ["messages/tell/setup.ts", "TS2344: Type 'Facts' does not satisfy"],
      // It follows from the group's fault before it.
      ["messages/message.ts", "does not satisfy the constraint 'FactsShape'", "does not satisfy the constraint 'FactsShape'"],
      ["use.ts",
        "Argument of type 'Message<\"task-worded\", { readonly path: string; }>' is not assignable",
        "Argument of type 'Message<\"declared-by-no-group\", { readonly path: string; }>' is not assignable",
        "Type '\"chosen\"' is not assignable",
        "Type 'string' is not assignable to type 'Wording'",
        "Type '\"asked\"' is not assignable",
        "Type '\"ask\"' is not assignable to type '\"refuse\"'"],
    ];
    for (const [file, ...says] of expected) {
      // A fault that is not the one expected is shown whole.
      const found = faults.filter((one) => one.startsWith(`${file} `)).map((one, i) => (one.includes(says[i] ?? one) ? says[i] : one));
      expect({ file, found }).toEqual({ file, found: says });
    }
    expect(faults).toHaveLength(expected.flatMap(([, ...says]) => says).length);
  }, 60_000);
});

describe("NAMES", () => {
  /** The names that more than one thing has. */
  const twice = (names: readonly string[]): readonly string[] => names.filter((name, i) => names.indexOf(name) !== i);

  /** The names a folder of wordings has, file by file, as the program would load them. */
  async function namesIn(folder: string, files: readonly string[]): Promise<readonly string[]> {
    const all: string[] = [];
    for (const file of files) {
      const held: unknown = await import(join(PROGRAM, folder, `${file}.ts`));
      if (typeof held !== "object" || held === null || !("wordings" in held) || typeof held.wordings !== "object" || held.wordings === null) throw new Error(`${folder}/${file}.ts holds no wordings`);
      all.push(...Object.keys(held.wordings));
    }
    return all;
  }

  test("no two rules and no two messages have one name, which the compiler takes for one", async () => {
    expect(twice(["a", "b", "a"])).toEqual(["a"]);
    expect(twice(allRules.map(({ name }) => name))).toEqual([]);
    expect(GROUPS).toContain("session");
    expect(twice(await namesIn("messages/rules", MODULES))).toEqual([]);
    expect(twice(await namesIn("messages/tell", GROUPS))).toEqual([]);
  });
});
