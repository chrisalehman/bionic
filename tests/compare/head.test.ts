// A document people write is read as the shell reads it: each setting of its head, which words of it are a fault, its headings, its
// tables and the text under a task's heading.
import "../preload.ts";
import { describe } from "bun:test";
import { succeeded } from "../../payload/ts/core/result.ts";
import { headSettings } from "../../payload/ts/formats/documents/head.ts";
import { readWrittenDocument, sectionOf, sectionsNamed, tableIn, type WrittenDocument } from "../../payload/ts/formats/documents/written-document.ts";
import { FINAL_BUILD } from "../../tools/ts/recorded.ts";
import { documents } from "../formats/documents/inputs.ts";
import { bytesOf } from "../formats/samples.ts";
import { comparison } from "./tool.ts";

function documentOf(text: string): WrittenDocument {
  const reading = readWrittenDocument(succeeded(bytesOf(text)));
  if (!reading.ok || !reading.value.found) throw new Error("the document was not read");
  return reading.value.value;
}
const printed = (lines: readonly string[]): string => lines.map((line) => `${line}\n`).join("");
const LIBRARIES = ["payload/scripts/lib/run.sh", "payload/scripts/lib/plan-read.sh", "payload/scripts/lib/write-gate.sh"];
const given = (text: string) => ({ files: { "a.plan.md": text } });

/** A document that states each setting again, before or after the others, in the other order of them. */
const turned = (text: string): string => {
  const lines = text.split("\n");
  const end = lines.indexOf("---", 1);
  return end === -1 ? text : [...lines.slice(0, 1), ...lines.slice(1, end).toReversed(), ...lines.slice(end)].join("\n");
};

describe("HEAD", () => {
  const settings = ({ head: { stated }, faults }: WrittenDocument, first: (key: string) => string | undefined): string => {
    const found = stated.length > 0 ? 0 : 1;
    const keys = [...new Set(stated.map(({ key }) => key))];
    return printed([...stated.map(({ key, words }) => `${key}=${words}`), `all ${found}`, ...keys.map((key) => `${key}=${first(key) ?? ""}`), `first ${found}`, `headed ${faults.some(({ how }) => how === "no-head") ? 1 : 0}`]);
  };
  const wordsOf = ({ head }: WrittenDocument) => (key: string): string | undefined => head.stated.find((one) => one.key === key)?.words;
  comparison<string, string>({
    commit: FINAL_BUILD, load: LIBRARIES, inputs: documents, given,
    ask: `plan_read_header a.plan.md "" all; echo "all $?"; plan_read_header a.plan.md; echo "first $?"; plan_read_headed a.plan.md; echo "headed $?"`,
    read: ({ out }) => out,
    ours: (text) => settings(documentOf(text), wordsOf(documentOf(text))),
    // Of two lines of one key it takes the last.
    fault: (text) => settings(documentOf(text), (key) => documentOf(text).head.stated.findLast((one) => one.key === key)?.words),
  });
});

describe("WORDS", () => {
  /** The faults of a head in the order the shell finds them, each by its key. */
  const faultsOf = (text: string): string => {
    const { head: { values }, faults } = documentOf(text);
    const wrong = (key: keyof typeof headSettings, name: string, ...hows: readonly string[]): readonly string[] => (faults.some((one) => "key" in one && one.key === key && ["not-a-value", ...hows].includes(one.how)) ? [name] : []);
    const none = (key: "intent" | "rigor" | "scale"): readonly string[] => (values[key] === null && wrong(key, key).length === 0 ? [`no-${key}`] : []);
    return printed([
      ...(values.mode === null ? [] : ["mode"]), ...none("intent"), ...none("rigor"), ...none("scale"), ...wrong("intent", "bad-intent"), ...wrong("rigor", "bad-rigor"), ...wrong("scale", "bad-scale"),
      ...wrong("review-cadence", "bad-cadence", "no-value"), ...wrong("walk", "bad-owed walk"), ...wrong("architecture", "bad-owed architecture"), ...wrong("regression", "bad-regression"),
    ]);
  };
  comparison<string, string>({
    commit: FINAL_BUILD, load: LIBRARIES, inputs: documents, given,
    ask: `
      head="$(plan_read_header a.plan.md)"
      of() { plan_header_value "$head" "$1"; }
      say() { case "$WG_FAULT" in bad-owed) echo "$WG_FAULT \${WG_FAULT[1]}" ;; *) echo "$WG_FAULT" ;; esac; }
      has=0; of review-cadence >/dev/null && has=1
      WG_EACH=say write_gate_header_fault "$(of mode)" "$(of intent)" "$(of rigor)" "$(of scale)" "$(of walk)" "$has" "$(of review-cadence)" "$(of regression)" "$(of architecture)"
      :`,
    read: ({ out }) => out,
    ours: faultsOf,
    fault: (text) => faultsOf(turned(text)),
  });
});

describe("BODY", () => {
  /** One shell function ends a line at a line feed alone, so it is not asked where a carriage return stands by itself. */
  const bothEndAlike = (text: string): boolean => !/\r(?!\n)/.test(text);
  const bodyOf = (text: string): string => {
    const written = documentOf(text);
    const headings = sectionsNamed(written, "Tasks", "Test design", "Goal");
    const tables = [["Tasks", "id"], ["Test design", "criterion"]] as const;
    const section = sectionOf(written, "T1");
    const under = section?.lines.map((one) => one.text) ?? [];
    const [from, to] = [under.findIndex((one) => /[^ \t]/.test(one)), under.findLastIndex((one) => /[^ \t]/.test(one))];
    return printed([
      ...headings.map(({ line, title }) => {
        const name = ["Tasks", "Test design", "Goal"].find((one) => one.slice(1) === title.slice(1, one.length)) ?? "";
        return `${line}\t${name}\t${title.slice(name.length).trimStart()}`;
      }),
      ...tables.flatMap(([name, key]) => {
        const [named] = sectionsNamed(written, name);
        const table = named === undefined ? null : tableIn(named, key);
        if (table === null) return ["table 1"];
        const wide = new Set(table.faults.filter(({ how }) => how === "too-many-cells").map(({ line }) => line));
        const at = table.columns.indexOf(key);
        return [`#\thead\t${table.columns.join("\t")}`, ...table.rows.flatMap(({ line, cells }) =>
          [cells.map((cell, n) => `${table.columns[n] ?? ""}=${cell.replaceAll("\t", " ")}`).join("\t"), ...(wide.has(line) ? [`#\tover\t${cells[at] ?? ""}`] : [])]), "table 0"];
      }),
      ...(bothEndAlike(text) ? [...(from === -1 ? [] : under.slice(from, to + 1).map((one) => (/[^ \t]/.test(one) ? one : ""))), `section ${section === null ? 1 : 0}`] : []),
    ]);
  };
  comparison<string, string>({
    commit: FINAL_BUILD, load: LIBRARIES, inputs: documents,
    given: (text) => ({ ...given(text), args: [bothEndAlike(text) ? "section" : "-"] }),
    ask: `
      plan_read_heading a.plan.md 'Tasks|Test design|Goal'
      plan_read_table a.plan.md Tasks id; echo "table $?"
      plan_read_table a.plan.md 'Test design' criterion; echo "table $?"
      [ "$1" = section ] || return 0
      plan_read_section a.plan.md T1; echo "section $?"`,
    // How many cells a row that is too wide has is said to nobody.
    read: ({ out }) => out.replace(/^(#\tover\t.*)\t\d+$/gm, "$1"),
    ours: bodyOf,
    // The lines of a block of code are read as any others.
    fault: (text) => bodyOf(text.replaceAll("```", "~~~")),
  });
});
