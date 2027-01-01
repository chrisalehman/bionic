// The record of differences: each place the program is meant to differ from the shell, and why.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { ROOT } from "../../tools/ts/sandbox.ts";

/** A file a section reads must be there: one that is missing ends the test, and never reads as an empty one. */
const textOf = (path: string): string => readFileSync(join(ROOT, path), "utf8");

const RECORD = "payload/ts/DIFFERENCES.md";
const CHANGED = "Changed lines of a page or a registration";

/** The rows of the table under a heading of the record, without the line of column names and the line of dashes. */
function table(record: string, heading: string): readonly (readonly string[])[] {
  const lines = record.split("\n");
  const from = lines.indexOf(`## ${heading}`);
  if (from < 0) throw new Error(`the record has no part '${heading}'`);
  const rest = lines.slice(from + 1);
  const end = rest.findIndex((line) => line.startsWith("## "));
  return rest.slice(0, end < 0 ? rest.length : end).filter((line) => line.startsWith("|")).slice(2)
    .map((line) => line.slice(1, -1).split(/(?<!\\)\|/).map((cell) => cell.trim().replaceAll("\\|", "|")));
}

const REGISTRATIONS: readonly string[] = ["hooks/hooks.json", "payload/monitors/monitors.json"];
const PAGE_FOLDERS = ["skills", "agents", "payload/commands", "payload/context"];
const isPage = (path: string): boolean => path.endsWith(".md") && PAGE_FOLDERS.some((folder) => path.startsWith(`${folder}/`));

describe("DIFFERENCES", () => {
  /** What is wrong with the record. */
  function recordFaults(record: string): readonly string[] {
    const found: string[] = [];
    const rows = table(record, "Differences");
    if (!new RegExp(`^Differences: ${rows.length}$`, "m").test(record)) found.push(`it does not state Differences: ${rows.length}`);
    const what = new Map(rows.map(([name = "", text = ""]) => [name, text]));
    if (what.size !== rows.length) found.push("a name stands twice");
    for (const [name = "", text = "", reason = ""] of rows) {
      if (text === "") found.push(`${name}: says not what differs`);
      // One difference has another reason than the language: the refusal that keeps a removal inside its owner.
      if (!(name === "folder-removal" ? /^REQ-20: \S/ : /^language: \S/).test(reason)) found.push(`${name}: its reason cannot be this: ${reason}`);
    }
    for (const needed of ["folder-removal", "judge-clock"]) if (!what.has(needed)) found.push(`${needed}: not listed`);
    if (!(what.get("judge-clock") ?? "").includes("BIONIC_CLOCK_EPOCH")) found.push("judge-clock: does not name the variable");

    for (const [file = "", , , reason = ""] of table(record, CHANGED)) {
      if (!isPage(file) && !REGISTRATIONS.includes(file)) found.push(`${file}: is no page and no registration`);
      if (!/^language: \S/.test(reason)) found.push(`${file}: a changed line has no reason of the language`);
    }
    return found;
  }

  test("the record states its count, and gives each difference a reason it may have", () => {
    expect(textOf("payload/ts/kit/clock.ts")).toContain("BIONIC_CLOCK_EPOCH");
    expect(recordFaults(textOf(RECORD))).toEqual([]);
  });

  test("it finds a difference that the record does not list and a reason it may not have", () => {
    const record = textOf(RECORD);
    const rows = table(record, "Differences").length;
    const planted = (from: string | RegExp, to: string): readonly string[] => recordFaults(record.replace(from, to));
    expect(planted(/\n\| folder-removal \|[^\n]*/, "")).toEqual([`it does not state Differences: ${rows - 1}`, "folder-removal: not listed"]);
    expect(planted(/(\| folder-removal \|.*\| )REQ-20: /, "$1language: ")[0]).toStartWith("folder-removal: its reason cannot be this: language: ");
    expect(planted(/(\| judge-clock \|.*\| )language: /, "$1REQ-20: ")[0]).toStartWith("judge-clock: its reason cannot be this: REQ-20: ");
    expect(planted("BIONIC_CLOCK_EPOCH", "a variable")).toEqual(["judge-clock: does not name the variable"]);
    expect(planted(`## ${CHANGED}\n`, `## ${CHANGED}\n\n| file | was | is | reason |\n|---|---|---|---|\n| agents/critic.md | \`"a"\` | \`"b"\` | it reads better |\n`)).toEqual(["agents/critic.md: a changed line has no reason of the language"]);
  });

  test("a source or a part of the record that is not there fails the section, and is not read as empty", () => {
    expect(() => textOf("payload/ts/kit/another-clock.ts")).toThrow("ENOENT");
    expect(() => table(textOf(RECORD).replace(`## ${CHANGED}`, "## Another part"), CHANGED)).toThrow(`the record has no part '${CHANGED}'`);
  });
});
