// § MESSAGES: words are made in one place, and nothing learns from them what happened.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { ROOT } from "../../tools/ts/sandbox.ts";
import { faults } from "./messages.ts";
import { plant } from "./program.ts";

describe("MESSAGES", () => {
  test("what is said has no words, only the messages folder makes a wording, and none is taken apart", async () => {
    expect(await faults(ROOT)).toEqual([]);
  });

  const SAID = 'export interface Said { readonly rule: string; readonly says: "refuse"; readonly facts: unknown }\nexport interface Message { readonly message: string; readonly facts: unknown }\nexport const rule = <T>(one: T): T => one;\n';
  const TREE = {
    "payload/ts/core/rule.ts": SAID,
    "payload/ts/messages/wording.ts": `declare const worded: unique symbol;
export type Wording = string & { readonly [worded]: true };
const says = (text: string): text is Wording => text.trim() !== "";
export function wording(text: string): Wording {
  if (!says(text)) throw new Error("a wording says nothing");
  return text;
}
`,
    "payload/ts/messages/passes.ts": 'export { wording as worded } from "./wording.ts";\n',
    "payload/ts/messages/a.ts": `import { type Wording, wording } from "./wording.ts";
export const late = (task: string): Wording => wording(\`The task \${task} is later than it said it would be.\`);
export const isLong = (one: Wording): boolean => one.length > 80;
`,
    "payload/ts/domain/a.ts": `import { rule } from "../core/rule.ts";
export const a = rule({ decides: "A push that rewrites a branch others may hold is refused.", near: "worktree remove --force" });
class OutOfPlace extends RangeError {}
export const c = (): never => { throw new OutOfPlace("there is no " + "such place in the list"); };
export function b(at: number): number {
  if (at < 0) throw new RangeError(\`there is no place \${at} in the list of tasks\`);
  return at;
}
`,
    "payload/ts/events/a.ts": `import { late } from "../messages/a.ts";
import type { Wording } from "../messages/wording.ts";
import { print } from "../system/a.ts";
export const answer = (): { readonly reasons: readonly Wording[]; readonly notice: Wording | null } => ({ reasons: [late("a")], notice: null });
export const isSilent = (): boolean => answer().notice === null && answer().reasons.length === 0;
export const first = (): Wording | null => answer().reasons[0] ?? answer().notice;
export const shown = (): void => { for (const one of answer().reasons) show(one); };
const show = (one: Wording): void => print(one);
`,
    "payload/ts/system/a.ts": "export const print = (text: string): void => { process.stdout.write(text); };\n",
    "payload/ts/formats/answers.ts": "export const said = (text: string): { readonly text: string } => ({ text });\n",
    "payload/ts/tool-calls/a.ts": `import { said } from "../formats/answers.ts";
import { late } from "../messages/a.ts";
import { print } from "../system/a.ts";
export const a = (): { readonly text: string } => said(late("a"));
export const b = (): void => print(late("a"));
`,
    "payload/ts/claude-code/a.ts": `import type { Wording } from "../messages/wording.ts";
export const field = (all: readonly Wording[], notice: Wording | null): string => (notice === null ? all.join(" ") : \`\${notice} \${all.join(" ")}\`);
export const text: (one: Wording) => string = (one) => one + "";
`,
  };
  const DECIDES = "words are put together where something is decided";
  const READ = "a wording's words are read";
  const MADE = "a wording is made outside the messages folder";
  const TAKES = 'import { late } from "../messages/a.ts";\n';
  const refused: readonly (readonly [name: string, path: string, text: string, why: string])[] = [
    ["a sentence in a module", "domain/plan/a.ts", "export const a = (task: string): string => `The task ${task} has no size.`;", DECIDES],
    ["a sentence without a value", "domain/plan/a.ts", 'export const a = (): string => "the plan has no such task";', DECIDES],
    ["a sentence in an operation", "operations/a.ts", 'export const a = (): string => "the plan has no such task";', DECIDES],
    ["a sentence in a format", "formats/a.ts", 'export const a = { text: "the plan has no such task" };', DECIDES],
    ["what is said with its words", "core/rule.ts", SAID.replace("facts: unknown }", "facts: unknown; readonly words: string }"), "what is said has a member beside its name and its facts"],
    ["a wording's maker taken by a handler", "events/b.ts", 'import { wording } from "../messages/wording.ts";\nexport const a = () => wording("no");', MADE],
    ["a sentence put together of pieces", "domain/plan/a.ts", 'export const a = (task: string): string => "The task " + task + " has " + "no size.";', DECIDES],
    ["a sentence joined of pieces", "domain/plan/a.ts", 'export const a = (task: string): string => ["The task", task, "has no size."].join(" ");', DECIDES],
    ["a sentence one piece is added to", "domain/plan/a.ts", 'export const a = (task: string): string => "The task ".concat(task, " has no size.");', DECIDES],
    ["a fault that is handed back and not thrown", "domain/plan/a.ts", 'export const a = (): Error => new Error("the plan has no such task");', DECIDES],
    ["what is thrown and is no fault", "domain/plan/a.ts", 'class Words { constructor(readonly text: string) {} }\nexport const a = (): never => { throw new Words("the plan has no such task"); };', DECIDES],
    ["a sentence by the name of what a rule decides", "domain/plan/a.ts", 'export const a = { decides: "the plan has no such task" };', DECIDES],
    ["what is said with words it takes from another type", "core/rule.ts", `interface Words { readonly text: string }\n${SAID.replace("interface Said", "interface Said extends Words")}`, "what is said has a member beside its name and its facts"],
    ["a message with words in one of its forms", "core/rule.ts", SAID.replace(/export interface Message .*/, "export type Message = { readonly message: string; readonly facts: unknown } | { readonly message: string; readonly text: string };"), "what is said has a member beside its name and its facts"],
    ["a wording's maker passed on", "events/b.ts", 'export { wording as worded } from "../messages/wording.ts";', MADE],
    ["a wording's maker in a whole module", "events/b.ts", 'import * as words from "../messages/wording.ts";\nexport const a = () => words.wording("no");', MADE],
    ["a wording's maker imported while running", "events/b.ts", 'export const a = async () => (await import("../messages/wording.ts")).wording("no");', MADE],
    ["a wording's maker by a file that passes it on", "events/b.ts", 'import { worded } from "../messages/passes.ts";\nexport const a = () => worded("no");', MADE],
    ["a wording's type vouched for by another name", "events/b.ts", 'import type { Wording } from "../messages/wording.ts";\ntype Words = Wording;\nexport const a = (text: string): text is Words => text !== "";', MADE],
    ["a wording's type asserted", "events/b.ts", 'import type { Wording } from "../messages/wording.ts";\nexport function a(text: string): asserts text is Wording { if (text === "") throw new Error(""); }', MADE],
    ["a function that only says it gives a wording", "events/b.ts", 'import type { Wording } from "../messages/wording.ts";\nexport function a(text: string): Wording;\nexport function a(text: string): string { return text; }', MADE],
    ["a wording's type vouched for elsewhere", "events/b.ts", 'import type { Wording } from "../messages/wording.ts";\nexport const a = (text: string): text is Wording => text !== "";', MADE],
    ["a wording searched for a word", "events/b.ts", `${TAKES}export const a = (): boolean => late("a").includes("later");`, READ],
    ["a wording compared", "events/b.ts", `${TAKES}export const a = (): boolean => late("a") === "late";`, READ],
    ["a pattern tried on a wording", "operations/a.ts", `${TAKES}export const a = (): boolean => /later/.test(late("a"));`, READ],
    ["a letter of a wording", "events/b.ts", `${TAKES}export const a = (): string | undefined => late("a")[0];`, READ],
    ["a choice by a wording", "events/b.ts", `${TAKES}export function a(): number { switch (late("a")) { case "late": return 1; default: return 0; } }`, READ],
    ["a wording's length", "events/b.ts", `${TAKES}export const a = (): number => late("a").length;`, READ],
    ["the length of one of two wordings", "events/b.ts", `${TAKES}export const a = (at: boolean): number => (at ? late("a") : late("b")).length;`, READ],
    ["a wording's length, taken out of it", "events/b.ts", `${TAKES}export const a = (): number => { const { length } = late("a"); return length; };`, READ],
    ["the letters of a wording", "events/b.ts", `${TAKES}export const a = (): readonly string[] => [...late("a")];`, READ],
    ["the letters of a wording, one by one", "events/b.ts", `${TAKES}export function a(): number { let b = 0; for (const _ of late("a")) b += 1; return b; }`, READ],
    ["a wording put into another text", "events/b.ts", `${TAKES}export const a = (): unknown => \`\${late("a")} And more.\`;`, READ],
    ["a wording with a text added", "events/b.ts", `${TAKES}export const a = (): unknown => late("a") + "";`, READ],
    ["wordings joined into one text", "events/b.ts", `${TAKES}export const a = (): unknown => [late("a")].join("");`, READ],
    ["a wording that is a text from there on", "events/b.ts", `${TAKES}const text: string = late("a");\nexport const a = (): boolean => text === "";`, READ],
    ["a wording given back as a text", "events/b.ts", `${TAKES}export const a = (): string => late("a");`, READ],
    ["wordings given back as texts", "events/b.ts", 'import type { Wording } from "../messages/wording.ts";\nexport const a = (all: readonly Wording[]): readonly string[] => all;', READ],
    ["a wording handed to what takes any text", "operations/b.ts", `${TAKES}const isLate = (text: string): boolean => text !== "";\nexport const a = (): boolean => isLate(late("a"));`, READ],
    ["a wording searched by the adapter", "claude-code/b.ts", `${TAKES}export const a = (): boolean => late("a").startsWith("late");`, READ],
    ["a wording compared by the adapter", "claude-code/b.ts", `${TAKES}export const a = (): boolean => late("a") === "late";`, READ],
  ];
  for (const [name, path, text, why] of refused) {
    test(`it finds ${name}`, async () => {
      const found = await faults(plant({ ...TREE, [`payload/ts/${path}`]: `${text}\n` }));
      expect(found.map((one) => one.replace(/^(.*?):\d+: (.*?): .*$/, "$1: $2"))).toEqual([`payload/ts/${path}: ${why}`]);
    });
  }
  test("it lets pass what the messages folder says, what a rule decides, a fault of the program, and an answer made of wordings", async () => {
    expect(await faults(plant(TREE))).toEqual([]);
  });
});
