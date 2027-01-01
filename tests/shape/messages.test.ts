// § MESSAGES: words are made in one place, and nothing learns from them what happened.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { ROOT } from "../../tools/ts/sandbox.ts";
import { faults } from "./messages.ts";
import { plant } from "./program.ts";

describe("MESSAGES", () => {
  test("what is said has no words, only the messages folder makes a wording, and none is taken apart", async () => {
    expect(await faults(ROOT)).toEqual([]);
  }, 60_000);

  const SAID = 'export interface Said { readonly rule: string; readonly says: "refuse"; readonly facts: unknown }\nexport interface Message { readonly message: string; readonly facts: unknown }\nexport interface Rule { readonly decides: string; readonly near: string }\nexport const rule = (one: Partial<Rule>): Rule => ({ decides: "", near: "", ...one });\n';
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
    "payload/ts/messages/first.ts": 'export { wording as default } from "./wording.ts";\n',
    "payload/ts/messages/passes.ts": 'export { wording as worded } from "./wording.ts";\n',
    "payload/ts/messages/a.ts": `import { type Wording, wording } from "./wording.ts";
export const late = (task: string): Wording => wording(\`The task \${task} is later than it said it would be.\`);
export const isLong = (one: Wording): boolean => one.length > 80;
export const isOurs = (text: string): text is Wording => text === "";
`,
    "payload/ts/domain/a.ts": `import { rule } from "../core/rule.ts";
export const a = rule({ decides: "A push that rewrites a branch others may hold is refused.", near: "worktree remove --force" });
class OutOfPlace extends RangeError {}
export const c = (): never => { throw new OutOfPlace("there is no " + "such place in the list"); };
export function b(at: number): number {
  if (at < 0) throw new RangeError(\`there is no place \${at} in the list of tasks\`);
  return at;
}
const held = ({ decides }: { readonly decides: string }) => rule({ decides, near: "worktree" });
export const f = held({ decides: "No commit is made in the worktree of another task." });
const WORDS = ["pass", "flag", "fail", "none"];
export const g = (): string => WORDS.join(", ");
export const h = (line: string, who: string, day: string): boolean => line === \`chosen by \${who} on \${day}\` || ("chosen by " + who + " on " + day) !== line;
export const d = (one: string): string => \`is \${one === "of a few"}\`;
export function e(): string { let text = "at"; text += " two places"; return text; }
const typed = (folder: string, command: string): string => \`(cd \${folder} && \${[...[["A", folder], ["B", command], ["C", folder]].flatMap(([name, one]) => [\`\${name}=\${one}\`]), ...command.split(" ")].join(" ")})\`;
export const i = (one: string, two: string, command: string): string => \`\${typed(one, command)} && \${typed(two, command)}\`;
export const j = (one: string, two: string): string => [one, two, one, two, one].join(" ");
export const k = (one: string, two: string): string => one + " " + two + ", " + one + " " + two;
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
import { isOurs, late } from "../messages/a.ts";
import type { Wording } from "../messages/wording.ts";
import { print } from "../system/a.ts";
export const a = (): { readonly text: string } => said(late("a"));
export const b = (): void => print(late("a"));
export const c = async (): Promise<unknown> => Promise.all([late("a"), late("b")].map(async (one) => one));
export const d = (all: readonly Wording[]): void => all.forEach(print);
export const e = (task: string): ReadonlyMap<string, Wording> => new Map<string, Wording>().set(task, late(task));
const first = <T>(all: readonly T[]): T | undefined => all[0];
const run = <T>(work: () => T): T => work();
export const f = (): Wording => run(() => late("a"));
export const g = (one: { readonly say: () => Wording }): Wording => one.say();
export const h = (one: Wording | null): boolean => null === one;
export interface Kept extends ReadonlyArray<Wording> { readonly at: number }
export class Many extends Array<Wording> {}
export const g = first<number>;
export class Held implements Iterable<Wording> { *[Symbol.iterator](): Generator<Wording> { yield late("a"); } }
export function h(): readonly Wording[] { const all: Wording[] = [late("a")]; all.push(late("b")); all.unshift(late("b")); all.splice(0, 0, late("b")); all.fill(late("b")); return all.with(0, late("b")).concat(late("c")); }
export const i = async (): Promise<readonly Wording[]> => Array.of(await Promise.resolve(late("a")));
interface Node { readonly said: Wording; readonly next: Node | null }
interface Same { readonly said: Wording; readonly next: Same | null }
export const k = (one: Node): Same => one;
export const l = (text: string): boolean => isOurs(text);
export const f = (): Wording | undefined => first([late("a")]);
`,
    "payload/ts/claude-code/a.ts": `import type { Wording } from "../messages/wording.ts";
export const sent = (one: Wording): string => JSON.stringify([one]);
export const field = (all: readonly Wording[], notice: Wording | null): string => (notice === null ? all.join(" ") : \`\${notice} \${all.join(" ")}\`);
export const text: (one: Wording) => string = (one) => one + "";
export const isNamed = (name: string): boolean => name.startsWith("Bash") || name.length > 9;
const trimmed = (name: string): string => (name.startsWith(" ") ? trimmed(name.slice(1)) : name);
export const isBash = (name: string): boolean => trimmed(name).startsWith("Bash");
export function one(first: Wording, second: Wording): string { let text = ""; text += first; return text.concat(second); }
`,
  };
  const DECIDES = "words are put together where something is decided";
  const READ = "a wording's words are read";
  const MADE = "a wording is made outside the messages folder";
  const TAKES = 'import { late } from "../messages/a.ts";\n';
  const refused: (readonly [name: string, path: string, text: string, why: string])[] = [
    ["a sentence in a module", "domain/plan/a.ts", "export const a = (task: string): string => `The task ${task} has no size.`;", DECIDES],
    ["a sentence without a value", "domain/plan/a.ts", 'export const a = (): string => "the plan has no such task";', DECIDES],
    ["a sentence in an operation", "operations/a.ts", 'export const a = (): string => "the plan has no such task";', DECIDES],
    ["a sentence in a format", "formats/a.ts", 'export const a = { text: "the plan has no such task" };', DECIDES],
    ["what is said with its words", "core/rule.ts", SAID.replace("facts: unknown }", "facts: unknown; readonly words: string }"), "what is said has a member beside its name and its facts"],
    ["a wording's maker taken by a handler", "events/b.ts", 'import { wording } from "../messages/wording.ts";\nexport const a = () => wording("no");', MADE],
    ["a sentence put together of pieces", "domain/plan/a.ts", 'export const a = (task: string): string => "The task " + task + " has " + "no size.";', DECIDES],
    ["a sentence joined of pieces", "domain/plan/a.ts", 'export const a = (task: string): string => ["The task", task, "has no size."].join(" ");', DECIDES],
    ["a sentence one piece is added to", "domain/plan/a.ts", 'export const a = (task: string): string => "The task ".concat(task, " has no size.");', DECIDES],
    ["a sentence chosen by what is the same", "domain/plan/a.ts", 'export const a = (task: string, one: string): string => task === one ? `The task ${task} has no size.` : "";', DECIDES],
    ["a sentence held beside one that was said", "domain/plan/a.ts", 'export const a = (said: string): boolean => said === "the plan has no such task";', DECIDES],
    ["a sentence held beside another by its place in an order", "domain/plan/a.ts", 'export const a = (task: string, said: string): boolean => said < `The task ${task} has no size.`;', DECIDES],
    ["a fault that is handed back and not thrown", "domain/plan/a.ts", 'export const a = (): Error => new Error("the plan has no such task");', DECIDES],
    ["what is thrown and is no fault", "domain/plan/a.ts", 'class Words { constructor(readonly text: string) {} }\nexport const a = (): never => { throw new Words("the plan has no such task"); };', DECIDES],
    ["a sentence round what a list is joined to that nobody knows", "domain/plan/a.ts", 'export const a = (all: readonly string[]): string => `The ${all.join(" ")} is late`;', DECIDES],
    ["a sentence with a list in it", "domain/plan/a.ts", 'export const a = (): string => "The task, late, slow and big";', DECIDES],
    ["a sentence by the name of what a rule decides, handed to what makes no rule", "domain/plan/a.ts", 'const made = ({ decides }: { readonly decides: string }): { readonly decides: string } => ({ decides });\nexport const a = made({ decides: "the plan has no such task" });', DECIDES],
    ["a sentence by the name of what a rule decides", "domain/plan/a.ts", 'export const a = { decides: "the plan has no such task" };', DECIDES],
    ["what is said with words it takes from another type", "core/rule.ts", `interface Words { readonly text: string }\n${SAID.replace("interface Said", "interface Said extends Words")}`, "what is said has a member beside its name and its facts"],
    ["what is said with what the language's own type has", "core/rule.ts", SAID.replace("interface Said", "interface Said extends Pick<ArrayLike<string>, \"length\">"), "what is said has a member beside its name and its facts: length"],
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
    ["a sentence of pieces that have names", "domain/plan/a.ts", "const WHO = \"The task\";\nconst WHAT = \"has no size\";\nexport const a = (task: string): string => WHO + \" \" + task + \" \" + WHAT;", DECIDES],
    ["a sentence joined from a list that has a name", "domain/plan/a.ts", "export function a(task: string): string { const parts = [\"The task\", task, \"has no size.\"]; return parts.join(\" \"); }", DECIDES],
    ["a sentence whose pieces are put into a list one by one", "domain/plan/a.ts", "export function a(task: string): string { const parts: string[] = []; parts.push(\"The task\", task); parts.push(\"has no size.\"); return parts.join(\" \"); }", DECIDES],
    ["a wording forged by a function of every type", "events/b.ts", "import type { Wording } from \"../messages/wording.ts\";\nconst is = <T>(_: unknown): _ is T => true;\nexport const a = (text: string): unknown => (is<Wording>(text) ? null : text);", MADE],
    ["a wording forged by a function of every type that is handed on", "events/b.ts", "import type { Wording } from \"../messages/wording.ts\";\nconst is = <T>(_: unknown): _ is T => true;\nexport const a = (all: readonly string[]): unknown => all.every(is<Wording>);", MADE],
    ["a wording forged by a function that is told what to give", "events/b.ts", "import type { Wording } from \"../messages/wording.ts\";\nfunction told<T>(text: unknown): T;\nfunction told(text: unknown): unknown { return text; }\nexport const a = (): Wording => told(\"no\");", MADE],
    ["a wording forged beside one", "events/b.ts", "import type { Wording } from \"../messages/wording.ts\";\nfunction told<T>(text: string, like: T): T;\nfunction told(text: string): unknown { return text; }\nexport const a = (one: Wording): Wording => told(\"no\", one);", MADE],
    ["a wording the file says is there", "system/b.ts", "import type { Wording } from \"../messages/wording.ts\";\ndeclare const said: Wording;\nexport const a = (): Wording => said;", MADE],
    ["a wording that is looked up", "events/b.ts", "import { late } from \"../messages/a.ts\";\nconst KNOWN: Readonly<Record<string, number>> = { late: 1 };\nexport const a = (): number | undefined => KNOWN[late(\"a\")];", READ],
    ["a wording that names a member", "events/b.ts", "import { late } from \"../messages/a.ts\";\nexport const a = (): unknown => ({ [late(\"a\")]: 1 });", READ],
    ["a wording found among others", "events/b.ts", "import type { Wording } from \"../messages/wording.ts\";\nexport const a = (all: readonly Wording[], one: Wording): boolean => all.includes(one);", READ],
    ["a wording found among others by its name in brackets", "events/b.ts", "import type { Wording } from \"../messages/wording.ts\";\nexport const a = (all: readonly Wording[], one: Wording): unknown => all[\"indexOf\"](one);", READ],
    ["a wording found in a set", "events/b.ts", "import type { Wording } from \"../messages/wording.ts\";\nexport const a = (all: ReadonlySet<Wording>, one: Wording): boolean => all.has(one);", READ],
    ["wordings put in the order of their words", "events/b.ts", "import type { Wording } from \"../messages/wording.ts\";\nexport const a = (all: readonly Wording[]): readonly Wording[] => all.toSorted();", READ],
    ["a wording taken apart by letters", "events/b.ts", "import { late } from \"../messages/a.ts\";\nexport function a(): unknown { const [first] = late(\"a\"); return first; }", READ],
    ["a wording taken apart in what a function takes", "events/b.ts", "import type { Wording } from \"../messages/wording.ts\";\nexport const a = ({ length }: Wording): number => length;", READ],
    ["a wording taken apart two patterns deep", "events/b.ts", "import type { Wording } from \"../messages/wording.ts\";\nexport function a(one: { readonly said: Wording }): number { const { said: { length } } = one; return length; }", READ],
    ["a wording taken apart into a name that is there", "events/b.ts", "import { late } from \"../messages/a.ts\";\nexport function a(): number { let b = 0; ({ length: b } = late(\"a\")); return b; }", READ],
    ["the places of a wording's letters", "events/b.ts", "import { late } from \"../messages/a.ts\";\nexport function a(): number { let b = 0; for (const _ in late(\"a\")) b += 1; return b; }", READ],
    ["the letters of a wording in an object", "events/b.ts", "import { late } from \"../messages/a.ts\";\nexport const a = (): unknown => ({ ...late(\"a\") });", READ],
    ["a wording given out letter by letter", "events/b.ts", "import { late } from \"../messages/a.ts\";\nexport function* a(): Generator<string> { yield* late(\"a\"); }", READ],
    ["a wording added to a text", "events/b.ts", "import { late } from \"../messages/a.ts\";\nexport function a(): unknown { let b = \"\"; b += late(\"a\"); return b; }", READ],
    ["a wording in an object that asks for any text", "events/b.ts", "import type { Wording } from \"../messages/wording.ts\";\nexport const a = (one: { readonly said: Wording }): { readonly said: string } => one;", READ],
    ["a wording in an object of any texts", "events/b.ts", "import { late } from \"../messages/a.ts\";\nexport const a = (): Readonly<Record<string, string>> => ({ said: late(\"a\") });", READ],
    ["a wording in an object in a list", "events/b.ts", "import type { Wording } from \"../messages/wording.ts\";\nexport const a = (all: readonly { readonly said: Wording }[]): readonly { readonly said: string }[] => all;", READ],
    ["a promise of a wording that is one of a text", "events/b.ts", "import type { Wording } from \"../messages/wording.ts\";\nexport const a = (one: Promise<Wording>): Promise<string> => one;", READ],
    ["a function that gives a wording where one of a text is asked", "events/b.ts", "import { late } from \"../messages/a.ts\";\nexport const a: (task: string) => string = late;", READ],
    ["a function of any text that is handed the wordings", "events/b.ts", "import type { Wording } from \"../messages/wording.ts\";\nconst isLate = (text: string): boolean => text !== \"\";\nexport const a = (all: readonly Wording[]): boolean => all.some(isLate);", READ],
    ["an object that takes any text where one that takes a wording is asked", "events/b.ts", "import type { Wording } from \"../messages/wording.ts\";\ninterface Sink { readonly put: (one: Wording) => void }\nexport const a: Sink = { put: (one: string) => { if (one === \"\") throw new Error(\"\"); } };", READ],
    ["a wording handed to a function of any kind of text", "events/b.ts", "import { late } from \"../messages/a.ts\";\nconst same = <T extends string>(text: T): boolean => text.startsWith(\"late\");\nexport const a = (): boolean => same(late(\"a\"));", READ],
    ["a sentence of a piece that a function gives", "domain/plan/a.ts", "const what = (): string => \"has no size\";\nexport const a = (task: string): string => `The ${task} ${what()}`;", DECIDES],
    ["a sentence of a piece that is a member", "domain/plan/a.ts", "const WORDS = { what: \"has no size\" };\nexport const a = (task: string): string => \"The \" + task + \" \" + WORDS.what;", DECIDES],
    ["a sentence of a piece that is chosen", "domain/plan/a.ts", "export const a = (task: string, at: boolean): string => `The ${task} ${at ? \"has no size\" : \"is late\"}`;", DECIDES],
    ["a sentence joined from a list in a list", "domain/plan/a.ts", "const WORDS = [\"has\", \"no\", \"size\"];\nexport const a = (task: string): string => [task, ...WORDS].join(\" \");", DECIDES],
    ["a sentence joined from what is left of a list", "domain/plan/a.ts", "export const a = (task: string): string => [\"The\", task, \"has\", \"no\", \"size\"].filter((one) => one !== \"\").join(\" \");", DECIDES],
    ["a sentence added to a text piece by piece", "domain/plan/a.ts", "export function a(task: string): string { let text = `The ${task}`; text += \" has no\"; text += \" size\"; return text; }", DECIDES],
    ["a wording handed on by a function of every type", "events/b.ts", "import { late } from \"../messages/a.ts\";\nconst isLate = <T extends string>(one: T): boolean => one.startsWith(\"late\");\nconst asked = <U extends string>(one: U): boolean => isLate(one);\nexport const a = (): boolean => asked(late(\"a\"));", READ],
    ["a wording in a list a function of every type is handed", "events/b.ts", "import { late } from \"../messages/a.ts\";\nconst all = <T>(list: readonly T[]): string => list.join(\" \");\nexport const a = (): unknown => all([late(\"a\")]);", READ],
    ["a sentence of a piece that is joined", "domain/plan/a.ts", "export const a = (task: string): string => `The ${task} ${[\"has\", \"no\", \"size\"].join(\" \")}`;", DECIDES],
    ["a sentence joined from two lists", "domain/plan/a.ts", "export const a = (task: string): string => [\"The\", task].concat([\"has\", \"no size\"]).join(\" \");", DECIDES],
    ["a sentence made for each of a list that is joined", "domain/plan/a.ts", "export const a = (): string => [\"a\"].map((task) => `The task ${task} has no size`).join(\", \");", DECIDES],
    ["a sentence of what a rule is near", "domain/plan/a.ts", "import { rule } from \"../../core/rule.ts\";\nexport const a = rule({ near: \"the plan has no such task\" });", DECIDES],
    ["a method that only says it gives a wording", "events/b.ts", "import type { Wording } from \"../messages/wording.ts\";\nexport class A { a(text: string): Wording; a(text: string): string { return text; } }", MADE],
    ["a wording's maker by a file that gives it out as its first", "events/b.ts", "import first from \"../messages/first.ts\";\nexport const a = () => first(\"no\");", MADE],
    ["a wording forged by a function that is only a type", "events/b.ts", "import type { Wording } from \"../messages/wording.ts\";\ntype Give = <T>(text: string) => T;\nexport const a = (give: Give): Wording => give(\"no\");", MADE],
    ["a wording that is another's case", "events/b.ts", "import { late } from \"../messages/a.ts\";\nexport function a(one: unknown): number { switch (one) { case late(\"a\"): return 1; default: return 0; } }", READ],
    ["a wording taken apart by letters into a name that is there", "events/b.ts", "import { late } from \"../messages/a.ts\";\nexport function a(): unknown { let b = \"\"; [b = \"\"] = late(\"a\"); return b; }", READ],
    ["a wording that a map is asked by", "events/b.ts", "import type { Wording } from \"../messages/wording.ts\";\nexport const a = (one: Wording): unknown => new Map<Wording, number>().set(one, 1);", READ],
    ["wordings in a row where one of texts is asked", "events/b.ts", "import type { Wording } from \"../messages/wording.ts\";\nexport const a = (one: readonly [Wording, Wording]): readonly string[] => one;", READ],
    ["what the adapter made of wordings, searched by a function the list calls", "claude-code/b.ts", "import type { Wording } from \"../messages/wording.ts\";\nexport const a = (one: Wording): boolean => [`${one}`, \"\"].some((each) => each.startsWith(\"late\"));", READ],
    ["what the adapter made of wordings, searched as one of many a function is handed", "claude-code/b.ts", "import type { Wording } from \"../messages/wording.ts\";\nconst isLate = (...all: readonly string[]): boolean => all.some((one) => one === \"\") || all[1]?.startsWith(\"late\") === true;\nexport const a = (one: Wording): boolean => isLate(\"\", `${one}`);", READ],
    ["the length of what a function gives", "events/b.ts", `${TAKES}const said = () => () => late("a");\nexport const a = (): number => said()().length;`, READ],
    ["the length of what an object works out", "events/b.ts", `${TAKES}const own = { get said() { return late("a"); } };\nexport const a = (): number => own.said.length;`, READ],
    ["the length of a wording by another name", "events/b.ts", `${TAKES}const said = late("a");\nconst { other } = { other: said };\nexport const a = (): number => other.length;`, READ],
    ["a wording's maker by another name", "events/b.ts", 'import { wording } from "../messages/wording.ts";\nconst make = wording;\nexport const a = () => make("no");', MADE],
    ["a sentence of a piece an object works out", "domain/plan/a.ts", 'const own = { get end(): string { return "has no size"; } };\nexport const a = (task: string): string => `The task ${own.end}: ${task}`;', DECIDES],
    ["a sentence of a piece a function gives by another", "domain/plan/a.ts", 'const made = () => (): string => "has no size";\nexport const a = (task: string): string => `The task ${made()()}: ${task}`;', DECIDES],
    ["a sentence of one word before its values", "domain/plan/a.ts", 'export const a = (one: string, two: string): string => `Task ${one} ${two} ${one}`;', DECIDES],
    ["a sentence of one word after a row of values", "domain/plan/a.ts", 'export const a = (one: string, two: string): string => [one, two, one, two, "late"].join(" ");', DECIDES],
    ["a sentence put together in two commands' place", "domain/plan/a.ts", 'const made = (task: string, all: readonly string[]): string => `(${task} ${["has", "no", ...all].join(" ")})`;\nexport const a = (one: string, two: string): string => `${made(one, [two])} && ${made(two, [one])}`;', DECIDES],
    ["what the adapter made of a wording, searched as an object works it out", "claude-code/b.ts", "import type { Wording } from \"../messages/wording.ts\";\nexport const a = (one: Wording): boolean => { const own = { get text(): string { return `${one}.`; } }; return own.text.startsWith(\"late\"); };", READ],
    ["what the adapter made of a wording, searched by a function inside", "claude-code/b.ts", "import type { Wording } from \"../messages/wording.ts\";\nexport const a = (one: Wording): (() => boolean) => { const text = `${one}.`; return () => text.startsWith(\"late\"); };", READ],
    ["what the adapter made of a wording, searched where it is taken out", "claude-code/b.ts", "import type { Wording } from \"../messages/wording.ts\";\nexport function a(one: Wording): boolean { const { text } = { text: `${one}.` }; return text.startsWith(\"late\"); }", READ],
    ["what the adapter made of a wording, searched in an object a function is handed", "claude-code/b.ts", "import type { Wording } from \"../messages/wording.ts\";\nconst isLate = (box: { readonly text: string }): boolean => box.text.startsWith(\"late\");\nexport const a = (one: Wording): boolean => isLate({ text: `${one}.` });", READ],
    ["what the adapter added a wording to, searched", "claude-code/b.ts", "import type { Wording } from \"../messages/wording.ts\";\nexport function a(one: Wording): boolean { let text = \"\"; text += one; return text.includes(\"late\"); }", READ],
    ["wordings the adapter puts in the order of their words", "claude-code/b.ts", "import type { Wording } from \"../messages/wording.ts\";\nexport const a = (all: readonly Wording[]): readonly Wording[] => all.toSorted();", READ],
    ["a wording handed on as anything", "events/b.ts", "import { late } from \"../messages/a.ts\";\nexport const a = (): unknown => JSON.stringify(late(\"a\"));", READ],
    ["a wording handed on as anything in an object", "events/b.ts", "import { late } from \"../messages/a.ts\";\nconst shown = (one: unknown): boolean => one === null;\nexport const a = (): boolean => shown({ said: late(\"a\") });", READ],
    ["what the adapter made of wordings, searched", "claude-code/b.ts", "import type { Wording } from \"../messages/wording.ts\";\nexport const a = (all: readonly Wording[]): boolean => all.join(\" \").includes(\"late\");", READ],
    ["what the adapter made of wordings, searched by another name", "claude-code/b.ts", "import type { Wording } from \"../messages/wording.ts\";\nexport function a(one: Wording): boolean { const text = `${one} And more.`; return text.startsWith(\"late\"); }", READ],
    ["what the adapter made of wordings, searched where a function gives it back", "claude-code/b.ts", "import type { Wording } from \"../messages/wording.ts\";\nconst joined = (all: readonly string[]): string => all.join(\" \");\nexport const a = (all: readonly Wording[]): boolean => joined(all) === \"late\";", READ],
    ["what the adapter made of wordings, searched by the function it is handed to", "claude-code/b.ts", "import type { Wording } from \"../messages/wording.ts\";\nconst isLate = (text: string): boolean => text.includes(\"late\");\nexport const a = (one: Wording): boolean => isLate(one + \"\");", READ],
    ["wordings the adapter looks for one among", "claude-code/b.ts", "import type { Wording } from \"../messages/wording.ts\";\nexport const a = (all: readonly Wording[], one: Wording): number => all.indexOf(one);", READ],
    ["a wording searched by the adapter", "claude-code/b.ts", `${TAKES}export const a = (): boolean => late("a").startsWith("late");`, READ],
    ["a wording compared by the adapter", "claude-code/b.ts", `${TAKES}export const a = (): boolean => late("a") === "late";`, READ],
  ];
  for (const sign of ["===", "!==", "==", "!=", "<", "<=", ">", ">="]) refused.push([`a wording before ${sign}`, "events/b.ts", `${TAKES}export const a = (b: string): boolean => late("a") ${sign} b;`, READ]);
  refused.push(["a wording looked for among names", "events/b.ts", `${TAKES}export const a = (b: object): boolean => late("a") in b;`, READ]);
  for (const call of ["join()", "toLocaleString()", "toSorted()", "toString()"]) refused.push([`wordings by ${call}`, "events/b.ts", `import type { Wording } from "../messages/wording.ts";\nexport const a = (all: readonly Wording[]): unknown => all.${call};`, READ]);
  refused.push(["a row of wordings by join()", "events/b.ts", `import type { Wording } from "../messages/wording.ts";\nexport const a = (all: readonly [Wording, Wording]): string => all.join();`, READ]);
  refused.push(["wordings by sort()", "events/b.ts", `import type { Wording } from "../messages/wording.ts";\nexport const a = (all: Wording[]): readonly Wording[] => all.sort();`, READ]);
  refused.push(
    ["a wording as the key of a map", "events/b.ts", `${TAKES}import type { Wording } from "../messages/wording.ts";\nexport const a = (b: Map<Wording, number>): void => { b.set(late("a"), 1); };`, READ],
    ["a wording put into a text by the adapter's own search", "claude-code/b.ts", `${TAKES}export const a = (b: string): string => b.replace("c", late("a"));`, READ],
    ["what the adapter made of a wording, looked for among names", "claude-code/b.ts", `${TAKES}export const a = (b: readonly string[]): boolean => b.includes(\`${"${late(\"a\")}"}.\`);`, READ],
    ["a wording in a row of a number and a text", "events/b.ts", `import type { Wording } from "../messages/wording.ts";\nexport const a = (b: readonly [number, Wording]): readonly (number | string)[] => b;`, READ],
    ["a wording vouched for by a method of more forms", "events/b.ts", `${TAKES}import type { Wording } from "../messages/wording.ts";\nclass B { to<T>(one: T, text: string): T; to<T>(one: T): T { return one; } }\nexport const a = (): Wording => new B().to(late("a"), "late");`, MADE],
    ["a rule with no type for its message", "core/rule.ts", SAID.replace(/export interface Message .*\n/, ""), "has no type Message"],
    ["a sentence in the core", "core/b.ts", 'export const a = (): string => "the task is late";', "words are put together where something is decided"],
  );
  for (const one of ["(b || late(\"a\"))", "(b && late(\"a\"))", "(b ??= late(\"a\"))", "(b ||= late(\"a\"))", "(b &&= late(\"a\"))", "(b = late(\"a\"))", "(0, late(\"a\"))", "late(\"a\")!", "(late(\"a\") satisfies Wording)", "(late(\"a\") as Wording)", "(<Wording>late(\"a\"))"]) {
    refused.push([`the length of ${one}`, "events/b.ts", `${TAKES}import type { Wording } from "../messages/wording.ts";\nlet b: Wording | null = null;\nexport const a = (): number | undefined => ${one}?.length;`, READ]);
  }
  for (const [name, path, text, why] of refused) {
    test(`it finds ${name}`, async () => {
      const found = await faults(plant({ ...TREE, [`payload/ts/${path}`]: `${text}\n` }));
      // A list and what is looked for in it are both told.
      expect([...new Set(found.map((one) => one.replace(/^(.*?):\d+: (.*?): .*$/, "$1: $2")))]).toEqual([`payload/ts/${path}: ${why}`]);
    });
  }
  test("it lets pass what the messages folder says, what a rule decides, a fault of the program, and an answer made of wordings", async () => {
    expect(await faults(plant(TREE))).toEqual([]);
  });
});
