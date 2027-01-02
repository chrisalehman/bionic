// What the principal reads of a change to a text they approved: its lines as `diff -u` shows them, held to that program on the changes an
// amendment of a plan or a page is made of.
import "./preload.ts";
import { describe, expect, test } from "bun:test";
import { spawnSync } from "node:child_process";
import { mkdtempSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { changedLines } from "../payload/ts/core/text/changed-lines.ts";
import { seeded } from "./support/seeded.ts";

/** The most changes the shortest way is looked for. */
const MOST_CHANGES = 2000;

/** What the program says, without the two lines that name the files, and with the shorter words for a line that has no end. */
function program(was: string, is: string, ...options: readonly string[]): string {
  const folder = mkdtempSync(join(tmpdir(), "changed-"));
  for (const [name, text] of [["was", was], ["is", is]] as const) writeFileSync(join(folder, name), text);
  const { status, stdout } = spawnSync("diff", ["-u", ...options, "was", "is"], { cwd: folder, encoding: "utf8" });
  if (status !== 0 && status !== 1) throw new Error("the two texts were not compared");
  return stdout.split("\n").slice(2).join("\n").replaceAll("\\ No newline at end of file", "\\ No newline here");
}

const task = (id: string, does: string, files: string): string => `| ${id} | ${does} | build | 20 | ${files} |\n`;
const PLAN = [
  "---\nscale: wave\nrigor: double\nbudget: 400\n---\n\n# The pond\n\n**Goal.** The garden has a pond.\n\n## Tasks\n\n| Task | Does | Kind | Minutes | Files |\n| --- | --- | --- | --- | --- |\n",
  task("T1", "digs it", "src/dig.ts"), task("T2", "lines it", "src/line.ts"), task("T3", "fills it", "src/fill.ts"), task("T4", "plants it", "src/plant.ts"),
  "\n## Forecast\n\nIt takes two days.\n\nThe frogs come by themselves.\n\n## Notes\n\nNone.\n",
].join("");
const on = (from: string, to: string) => (text: string): string => {
  if (!text.includes(from)) throw new Error(`the plan has no ${from}`);
  return text.replace(from, () => to);
};
const [T2, T4] = [task("T2", "lines it", "src/line.ts"), task("T4", "plants it", "src/plant.ts")];
const CHANGES: readonly (readonly [string, (text: string) => string])[] = [
  ["a task is added after the last", on(T4, `${T4}${task("T5", "stocks it", "src/stock.ts")}`)],
  ["a task is added before another that looks like it", on(T2, `${T2}${T2}`)],
  ["a task is dropped", on(T2, "")],
  ["what a task does is changed", on("digs it", "digs it by hand")],
  ["two tasks that follow each other are changed", (text) => on("fills it", "fills it slowly")(on("lines it", "lines it with clay")(text))],
  ["a setting and the last line are changed, far from each other", (text) => on("None.\n", "One.\n")(on("budget: 400", "budget: 600")(text))],
  ["a paragraph is added at the end", (text) => `${text}\nThe herons come too.\n`],
  ["a paragraph is added at the head", (text) => `A note.\n\n${text}`],
  ["the line feed at the end is taken away", (text) => text.slice(0, -1)],
  ["the line feed at the end is taken away and a line before it changed", on("None.\n", "One.")],
  ["all of it is another text", () => "# The shed\nIt is red.\n"],
  ["nothing is left of it", () => ""],
];

describe("the lines a change is made of", () => {
  test.each(CHANGES)("they are those `diff -u` shows where %s, and the other way about", (_, change) => {
    const is = change(PLAN);
    for (const [one, other] of [[PLAN, is], [is, PLAN]] as const) {
      expect(program(one, other)).toContain("@@");
      expect(changedLines(one, other)).toBe(program(one, other));
    }
  });

  test("a text has no changed lines to itself, whether or not it holds anything", () => {
    for (const text of [PLAN, "", "one"]) expect(changedLines(text, text)).toBe("");
  });

  test("of any two short texts it holds both, and changes as few lines as the program's shortest way", () => {
    const { below, pick } = seeded(7);
    const text = (): string => Array.from({ length: 1 + below(6) }, () => pick(["a\n", "b\n", "c\n"])).join("");
    const linesIn = (shown: string): readonly string[] => shown.split("\n").filter((line) => !line.startsWith("@@") && line !== "");
    const side = (shown: string, mark: string): string => linesIn(shown).filter((line) => line.startsWith(" ") || line.startsWith(mark)).map((line) => `${line.slice(1)}\n`).join("");
    const changes = (shown: string): number => linesIn(shown).filter((line) => !line.startsWith(" ")).length;
    for (let at = 0; at < 300; at += 1) {
      const [was, is] = [text(), text()];
      const shown = changedLines(was, is);
      // The lines about a change may leave out the far end of a text, so each side is a part of it.
      expect([was.includes(side(shown, "-")), is.includes(side(shown, "+")), shown === ""]).toEqual([true, true, was === is]);
      if (at < 60 && was !== is) expect([was, is, changes(shown)]).toEqual([was, is, changes(program(was, is, "-d"))]);
    }
  });

  test("past the most changes it looks for, all from the first changed line to the last is shown as taken out and put in", () => {
    const lines = (word: string): string => Array.from({ length: MOST_CHANGES }, (_, at) => `${word} ${at}\n${at % 2 === 0 ? "the same\n" : ""}`).join("");
    const started = performance.now();
    const shown = changedLines(`# Top\n${lines("was")}# End\n`, `# Top\n${lines("is")}# End\n`).split("\n");
    expect(performance.now() - started).toBeLessThan(2000);
    const count = (mark: string): number => shown.filter((line) => line.startsWith(mark)).length;
    expect([count("@@"), count("-"), count("+"), count(" ")]).toEqual([1, MOST_CHANGES * 1.5, MOST_CHANGES * 1.5, 2]);
    expect(shown.filter((line) => line === "-the same").length).toBe(MOST_CHANGES / 2);
  });
});
