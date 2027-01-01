// § REASONS: what makes bionic heavier stands on one list with its reason.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { join } from "node:path";
import { formats } from "../../payload/ts/formats/table.ts";
import { rowsOf } from "../../tools/ts/record.ts";
import { ROOT } from "../../tools/ts/sandbox.ts";
import { plant, reading } from "./program.ts";
import { faults, thingsOf } from "./reasons.ts";

const LIST = "rules/reasons.tsv";
const namesOf = (kind: string): readonly string[] => rowsOf(join(ROOT, LIST)).filter(([of]) => of === kind).map(([, name = ""]) => name).sort();

/** A tree with one thing of each kind, and a list with a reason for each. */
const WHOLE: Readonly<Record<string, string>> = {
  "payload/.claude-plugin/plugin.json": JSON.stringify({ mcpServers: { core: { command: "bun" } }, dependencies: [{ name: "others" }] }),
  "payload/commands/setup.md": "Say that Bun of the stated version must be installed, and that `/reload-plugins` is typed behind it.\n",
  "payload/ts/system/start.ts": "export interface GhProgram { readonly gh: string }\nexport type Program = \"git\" | \"ps\" | GhProgram;\n",
  "payload/ts/core/version.ts": "export const OLDEST_CLAUDE_CODE = \"2.1.328\";\n",
  "payload/ts/domain/install/dependencies.ts": "export const DEPENDENCIES = { inner: { class: \"core\" }, offered: { class: \"basic\", beside: \"core\" } } as const;\n",
  "payload/ts/formats/kept.ts": "export const kept = { form: \"record\", name: \"kept\" } as const;\n",
  [LIST]: [
    ...["bun", "others", "git", "ps", "gh", "claude-code", "inner"].map((name) => `dependency\t${name}`), "process\tcore", "file\tkept", "step\tinstall bun", "step\t/reload-plugins",
  ].map((line) => `${line}\tIt is needed.\n`).join(""),
};
const without = (line: string): string => (WHOLE[LIST] ?? "").replace(`${line}\tIt is needed.\n`, "");

describe("REASONS", () => {
  test("each dependency, kept process, kind of kept file and step of the principal's has one line with its reason", async () => {
    expect(await faults(ROOT)).toEqual([]);
  }, 60_000);

  test("what is found is what there is: the formats of the table, the one process, the programs that are started and Bun", async () => {
    const found = await reading(ROOT, thingsOf);
    const of = (kind: string): readonly string[] => found.filter(([one]) => one === kind).map(([, name]) => name).sort();
    expect(of("file")).toEqual(formats.map(({ name }) => name).sort());
    expect(of("process")).toEqual(["core"]);
    for (const name of ["bun", "gh", "git", "ps", "superpowers"]) expect(of("dependency")).toContain(name);
    for (const kind of ["dependency", "process", "file", "step"]) expect(of(kind)).toEqual(namesOf(kind));
  }, 60_000);

  const lines = (WHOLE[LIST] ?? "").split("\n").filter((line) => line !== "").map((line) => line.split("\t").slice(0, 2).join("\t"));
  test("a thing of each kind that is left out is found, and none where the list is whole", async () => {
    expect(await faults(plant(WHOLE))).toEqual([]);
    for (const line of lines) expect(await faults(plant({ ...WHOLE, [LIST]: without(line) }))).toEqual([`${LIST}: a ${line.replace("\t", " with no reason: ")}`]);
    const { [LIST]: _, ...none } = WHOLE;
    expect(await faults(plant(none))).toHaveLength(lines.length);
  }, 60_000);

  const planted: readonly (readonly [name: string, files: Readonly<Record<string, string>>, fault: string])[] = [
    ["a program that is started", { "payload/ts/system/start.ts": "export interface GhProgram { readonly gh: string }\nexport type Program = \"git\" | \"ps\" | \"jq\" | GhProgram;\n" }, "a dependency with no reason: jq"],
    ["a second process", { "payload/.claude-plugin/plugin.json": JSON.stringify({ mcpServers: { core: { command: "bun" }, second: { command: "bun" } }, dependencies: [{ name: "others" }] }) }, "a process with no reason: second"],
    ["a kind of file", { "payload/ts/formats/more/other.ts": "export const other = { form: \"value\", name: \"other\" } as const;\n" }, "a file with no reason: other"],
    ["a program to install", { "payload/commands/setup.md": "First install Node.\nBun must be installed. Then `/reload-plugins`.\n" }, "a step with no reason: install node"],
    ["a command to type", { "payload/commands/setup.md": "Type /login, then /bionic:setup.\n`/reload-plugins`\n" }, "a step with no reason: /login"],
    ["a line of a thing that is gone", { [LIST]: `${WHOLE[LIST]}file\tgone\tIt is needed.\n` }, "a reason for what is not there: file gone"],
    ["a line of no kind", { [LIST]: `${WHOLE[LIST]}wish\tbun\tIt is needed.\n` }, "a line of no kind that needs a reason: wish bun"],
    ["a line of one kind for a thing of another", { "payload/ts/formats/more/other.ts": "export const other = { form: \"value\", name: \"git\" } as const;\n" }, "a file with no reason: git"],
    ["a line of one kind by the name of another", { [LIST]: `${WHOLE[LIST]}file\tgit\tIt is needed.\n` }, "a reason for what is not there: file git"],
    ["a second line", { [LIST]: `${WHOLE[LIST]}file\tkept\tIt is needed.\n` }, "a second line: file kept"],
    ["no reason behind the name", { [LIST]: `${without("file\tkept")}file\tkept\n` }, "a reason that is not one sentence or more in its one column: file kept"],
    ["words that are no sentence", { [LIST]: `${without("file\tkept")}file\tkept\tspeed\n` }, "a reason that is not one sentence or more in its one column: file kept"],
    ["a further column", { [LIST]: `${without("file\tkept")}file\tkept\tIt is needed.\tToday.\n` }, "a reason that is not one sentence or more in its one column: file kept"],
  ];
  for (const [name, files, fault] of planted) {
    test(`${name} is found`, async () => {
      expect(await faults(plant({ ...WHOLE, ...files }))).toEqual([`${LIST}: ${fault}`]);
    }, 60_000);
  }
});
