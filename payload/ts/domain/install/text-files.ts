// The two text files of the principal's that setup changes: bionic's text for each, how the one that stands there is held against it,
// and what keeps bionic's hands off a file.
import { type ClearText, linesOf } from "./marked-text.ts";
import type { MarkedText } from "./types.ts";

/** Why a file cannot be read as text. One is no text where it holds a NUL, or bytes that are no UTF-8: they would not come out as they went in. */
export type NoText = "link-to-nothing" | "link-to-a-folder" | "folder" | "no-regular-file" | "no-permission" | "not-text";

/** A text file of the principal's, as it was found. */
export type TextFile =
  | { readonly is: "absent" }
  | { readonly is: "text"; readonly text: MarkedText; readonly writable: boolean }
  | { readonly is: "no-text"; readonly why: NoText };
export interface FileAt {
  readonly path: string;
  readonly file: TextFile;
}

/** A file that is not there is as an empty one: setup makes it. Null where bionic's lines cannot be told from the principal's. */
export function clearText(file: TextFile): ClearText | null {
  if (file.is === "absent") return { found: "none", text: "" };
  return file.is === "text" && file.text.found !== "not-clear" ? file.text : null;
}

// ---- the function in the shell's start file

const FUNCTION_LINES = [
  "unalias claude 2>/dev/null || true",
  "claude() {",
  '  local r; r="$(git rev-parse --show-toplevel 2>/dev/null)" || r=""',
  `  if [ -n "$r" ] && grep -Eqs '"name" *: *"bionic"' "$r/payload/.claude-plugin/plugin.json"`,
  '  then set -- --plugin-dir "$r/payload" "$@"; fi',
  '  command claude --allow-dangerously-skip-permissions "$@"',
  "}",
] as const;
/**
 * The shell function setup writes. No setting of Claude Code's puts the mode without permission prompts among those a person can switch
 * to, so this does, and the session still starts in the person's own mode. In a checkout of bionic it runs that checkout's plugin.
 * An alias of the same name above it would break the start of every shell, so it is taken off first.
 */
export const CLAUDE_FUNCTION = FUNCTION_LINES.map((line) => `${line}\n`).join("");
/** What earlier versions wrote there. */
const EARLIER_FUNCTIONS: readonly string[] = [
  'claude() { command claude --dangerously-skip-permissions "$@"; }\n',
  'claude() { command claude --allow-dangerously-skip-permissions "$@"; }\n',
  'unalias claude 2>/dev/null || true\nclaude() { command claude --allow-dangerously-skip-permissions "$@"; }\n',
];

/** Whether every line of the function stands there in its order. A person may have put lines of their own between them. */
function holdsTheFunction(ours: string): boolean {
  const lines = ours.split("\n");
  let from = 0;
  return FUNCTION_LINES.every((line) => (from = lines.indexOf(line, from) + 1) > 0);
}

/** What stands between the marks of the shell's start file. */
export type FunctionState = "none" | "current" | "earlier" | "changed";
export function functionState(text: ClearText): FunctionState {
  if (text.found === "none") return "none";
  if (holdsTheFunction(text.ours)) return "current";
  return text.ours === "" || EARLIER_FUNCTIONS.includes(text.ours) ? "earlier" : "changed";
}
/** Whether only lines that bionic wrote stand there, so that taking them out takes nothing of the principal's. */
const isAllOurs = (ours: string): boolean => ours === "" || ours === CLAUDE_FUNCTION || EARLIER_FUNCTIONS.includes(ours);

// ---- what keeps bionic's hands off a file

export type Lines = { readonly path: string; readonly from: number; readonly to: number };

export const noText = ({ path, file }: FileAt): { readonly path: string; readonly why: NoText } | null => (file.is === "no-text" ? { path, why: file.why } : null);
/** By which rule a file in which bionic's own lines cannot be told is left as it is. */
export const notClear = (at: FileAt): "marks-pair-up" | "changed-file-is-text" => (noText(at) === null ? "marks-pair-up" : "changed-file-is-text");
export const unpairedMark = ({ path, file }: FileAt): { readonly path: string; readonly line: number } | null =>
  file.is === "text" && file.text.found === "not-clear" ? { path, line: file.text.line } : null;
export const readOnly = ({ path, file }: FileAt): { readonly path: string } | null => (file.is === "text" && !file.writable ? { path } : null);

/** To write, a function with lines added to it is current and needs nothing. To take it out, those lines are the principal's. */
export function changedFunction({ path, file, to }: FileAt & { readonly to: "write" | "take-out" }): Lines | null {
  const text = clearText(file);
  if (text === null || text.found === "none") return null;
  const changed = to === "write" ? functionState(text) === "changed" : !isAllOurs(text.ours);
  return changed ? { path, ...linesOf(text) } : null;
}
