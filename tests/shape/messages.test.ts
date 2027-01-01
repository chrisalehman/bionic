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

  const SAID = 'export interface Said { readonly rule: string; readonly says: "refuse"; readonly facts: unknown }\nexport interface Message { readonly message: string; readonly facts: unknown }\n';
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
    "payload/ts/messages/a.ts": `import { type Wording, wording } from "./wording.ts";
export const late = (task: string): Wording => wording(\`The task \${task} is later than it said it would be.\`);
export const isLong = (one: Wording): boolean => one.length > 80;
`,
    "payload/ts/domain/a.ts": `export const a = { decides: "A push that rewrites a branch others may hold is refused.", near: "worktree remove --force" };
export function b(at: number): number {
  if (at < 0) throw new RangeError(\`there is no place \${at} in the list of tasks\`);
  return at;
}
`,
    "payload/ts/events/a.ts": `import { late } from "../messages/a.ts";
import type { Wording } from "../messages/wording.ts";
export const answer = (): { readonly reasons: readonly Wording[]; readonly notice: Wording | null } => ({ reasons: [late("a")], notice: null });
export const written = (): string => (answer().notice === null && answer().reasons.length > 0 ? answer().reasons.join(" ") : "");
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
    ["a wording's maker taken by a handler", "events/b.ts", 'import { wording } from "../messages/wording.ts";\nexport const a = (): string => wording("no");', MADE],
    ["a wording's type vouched for elsewhere", "events/b.ts", 'import type { Wording } from "../messages/wording.ts";\nexport const a = (text: string): text is Wording => text !== "";', MADE],
    ["a wording searched for a word", "events/b.ts", `${TAKES}export const a = (): boolean => late("a").includes("later");`, READ],
    ["a wording compared", "events/b.ts", `${TAKES}export const a = (): boolean => late("a") === "late";`, READ],
    ["a pattern tried on a wording", "operations/a.ts", `${TAKES}export const a = (): boolean => /later/.test(late("a"));`, READ],
    ["a letter of a wording", "events/b.ts", `${TAKES}export const a = (): string | undefined => late("a")[0];`, READ],
    ["a choice by a wording", "events/b.ts", `${TAKES}export function a(): number { switch (late("a")) { case "late": return 1; default: return 0; } }`, READ],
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
