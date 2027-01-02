// What a brief says, read from its lines by the label each begins with.
import type { RawText } from "../../core/calls.ts";
import { parseId } from "../../core/ids.ts";
import { isBlank, trimmed } from "../../core/text/blanks.ts";
import { withoutMark } from "../../core/text/marks.ts";
import { parseSpan } from "../../core/text/span.ts";
import { secondsIn } from "../../core/time.ts";
import { listed } from "../../formats/documents/settings.ts";
import { REVIEW_QUESTIONS } from "../../formats/documents/tasks-table.ts";
import { type BodyLine, bodyOf } from "../../formats/documents/written-document.ts";
import { isPath, isPlaceholder, labelledLine } from "../../formats/documents/written-words.ts";
import type { Brief } from "./types.ts";

type Says = "artifact" | "minutes" | "progress" | "minutesBetweenReports" | "doneMarker" | "process" | "files" | "questions" | "task" | "landing" | "failing" | "failuresShownIn" | "noArtifact" | "kind" | "worktree" | "reuse";
interface Label {
  readonly says: Says;
  /** Bionic writes the line from the plan. A person who writes it in a task's section would say the same thing a second time. */
  readonly written: boolean;
}
/** Every label a brief may have, in small letters. */
const LABELS: ReadonlyMap<string, Label> = new Map([
  ["expected duration", { says: "minutes", written: true }],
  ["expected artifact", { says: "artifact", written: true }],
  ["expected artifacts", { says: "artifact", written: false }],
  ["progress artifact", { says: "progress", written: true }],
  ["cadence", { says: "minutesBetweenReports", written: true }],
  ["done marker", { says: "doneMarker", written: true }],
  ["subprocess claim", { says: "process", written: true }],
  ["files", { says: "files", written: true }],
  ["questions", { says: "questions", written: true }],
  ["row", { says: "task", written: true }],
  ["lands-by", { says: "landing", written: true }],
  ["lands-red", { says: "failing", written: true }],
  ["red-evidence", { says: "failuresShownIn", written: true }],
  ["deliverable-waiver", { says: "noArtifact", written: true }],
  ["kind", { says: "kind", written: false }],
  ["throwaway tree", { says: "worktree", written: false }],
  ["reuse", { says: "reuse", written: false }],
]);

// ---- what stands after a label

/** A file that a test the brief names reads, on a line of its own under the files. */
const PINNED = "# (pinned by ";

/** A `#` that begins a word begins a note. */
const withoutNote = (words: string): string => trimmed(words.replace(/(?:^|[ \t])#.*$/s, ""));
const bare = (words: string): string => words.replace(/^[`"([]+|[`")\],;:]+$/g, "").replace(/\.$/, "");
const isNone = (words: string): boolean => words === "-" || words.toLowerCase() === "none";

/** The first word. A placeholder nobody filled in is no word. */
function wordIn(words: string): string | null {
  const word = bare(withoutNote(words).split(/[ \t]+/)[0] ?? "");
  return word === "" || isPlaceholder(word) ? null : word;
}
function pathIn(words: string): string | null {
  const word = wordIn(words);
  return word !== null && (word.includes("/") || /\.[A-Za-z][A-Za-z0-9]*$/.test(word)) ? word : null;
}
/** Up to the first full stop, comma, semicolon or bracket. */
const clauseIn = (words: string): string => trimmed(withoutNote(words).replace(/\.(?:[ \t].*)?$/s, "").replace(/[ \t]*[(;,].*$/s, ""));
function minutesIn(words: string): number | null {
  const seconds = parseSpan(clauseIn(words));
  return seconds.ok ? Math.ceil(seconds.value / secondsIn(0, 1, 0)) : null;
}
/** All of it, whatever it says, without the one pair of marks a command stands in. */
function sentenceIn(words: string): string | null {
  const sentence = words.replace(/[ \t]+/g, " ").replace(/^`([^`]*)`$/, "$1");
  return sentence === "" || isPlaceholder(sentence) ? null : sentence;
}
/** The words between two marks of code, else those before a note, a comma or an arrow. */
function processIn(words: string): string | null {
  const [, quoted] = /^[^`]*`([^`]+)`/.exec(words) ?? [];
  const process = quoted ?? trimmed(withoutNote(words).replace(/(?:,|->|→).*$/s, ""));
  return process === "" || isPlaceholder(process) ? null : process;
}

/** What a list of files names, and what in it is no path: words with a blank among them, or a placeholder. */
export interface FileList {
  readonly paths: readonly string[];
  readonly notPaths: readonly string[];
}
export function filesIn(entries: readonly string[]): FileList {
  const read = entries.map((entry) => ({ entry: trimmed(entry), path: trimmed(bare(trimmed(entry))) })).filter(({ path }) => path !== "" && !isNone(path));
  return { paths: [...new Set(read.filter(({ path }) => isPath(path)).map(({ path }) => path))], notPaths: read.filter(({ path }) => !isPath(path)).map(({ entry }) => entry) };
}

// ---- which brief a call names

/** How the path of a brief ends: as bionic keeps the one it made, in the folder of its run and its agent, or as 2.x kept one. */
const OF_A_BRIEF = /(?:^|\/)(?:runs\/[^/]+\/[^/]+\/document|briefs\/.+)\.md$/s;
/** The path of the brief an agent is started with, which the first line of the call's text that holds anything names and nothing else. */
export function briefNamedIn({ raw }: RawText): string | null {
  const first = trimmed(raw.split("\n").find((line) => !isBlank(line)) ?? "");
  const path = trimmed(first.replace(/^brief(?: file)?:/i, "")).replace(/^`(.*)`$/s, "$1");
  return !/[\s`]/.test(path) && OF_A_BRIEF.test(path) ? path : null;
}

// ---- the whole brief

/** What stands after each label. Of two lines with one label the first counts, and a line in a block of code is none of the brief's. */
function labelled(text: string): ReadonlyMap<Says, readonly string[]> {
  const found = new Map<Says, readonly string[]>();
  let inFiles = false;
  for (const { text: typed } of bodyOf(text).lines.filter(({ is }) => is === "prose")) {
    const line = withoutMark(typed);
    const stated = labelledLine(typed);
    if (inFiles && stated === null && line.includes(PINNED)) {
      found.set("files", [...(found.get("files") ?? []), withoutNote(line)]);
      continue;
    }
    inFiles = false;
    const label = stated === null ? undefined : LABELS.get(stated.label);
    if (stated === null || label === undefined || found.has(label.says)) continue;
    inFiles = label.says === "files";
    found.set(label.says, inFiles ? listed(withoutNote(stated.words)) : [stated.words]);
  }
  return found;
}

export function readBrief(text: string): Brief {
  const lines = labelled(text);
  const read = <T>(says: Says, as: (words: string) => T | null): T | null => {
    const [words] = lines.get(says) ?? [];
    return words === undefined ? null : as(words);
  };
  const artifact = read("artifact", pathIn);
  const none = read("noArtifact", sentenceIn);
  const word = read("task", wordIn);
  const task = word === null ? null : parseId("task", word);
  const minutes = read("minutes", minutesIn);
  const files = lines.get("files");
  const list = filesIn(files ?? []);
  // A line that says there are none is no empty line.
  const saysNone = (files ?? []).some((entry) => isNone(trimmed(bare(trimmed(entry)))));
  const failing = read("failing", (words) => sentenceIn(withoutNote(words)));
  const shownIn = read("failuresShownIn", wordIn);
  const asked = read("questions", (words) => listed(words.toLowerCase(), /[ \t,]/)) ?? [];
  return {
    task: task?.ok === true ? task.value : null,
    minutes,
    minutesBetweenReports: read("minutesBetweenReports", minutesIn),
    artifact: artifact !== null ? { path: artifact } : none !== null && !isNone(bare(none)) ? { none } : null,
    progress: read("progress", pathIn),
    doneMarker: read("doneMarker", pathIn),
    process: read("process", processIn),
    files: list.paths,
    questions: REVIEW_QUESTIONS.filter((question) => asked.includes(question)),
    failingTests: failing === null || shownIn === null ? null : { names: listed(failing), shownIn },
    reuse: read("reuse", (words) => words),
    isPrototype: read("kind", wordIn)?.toLowerCase() === "prototype",
    worktree: read("worktree", (words) => sentenceIn(withoutNote(words))),
    notUnderstood: {
      task: task?.ok === false ? word : null,
      minutes: minutes === null ? read("minutes", withoutNote) : null,
      files: files === undefined || (list.notPaths.length === 0 && (list.paths.length > 0 || saysNone)) ? null : list.notPaths,
    },
  };
}

/** The labels of a section of the plan that bionic writes itself, as they are typed. A known fault: one in a list is not found, though a brief with it there has it. */
export const labelsTyped = (section: readonly BodyLine[]): readonly string[] => section.flatMap(({ text }) => {
  const [, name = ""] = /^[ \t]*([^:]+):/.exec(text) ?? [];
  return LABELS.get(name.toLowerCase())?.written === true ? [name] : [];
});
