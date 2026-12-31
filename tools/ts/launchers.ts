// Writes the launchers: the shell file that stands at each script's path and starts bionic's program in its name.
//   bun tools/ts/launchers.ts write <folder>   writes each launcher, and the two files they share, at its path under <folder>
// What today's shell says is taken from the recorded commit as it is written, and kept nowhere else. The table is
// tools/launchers/doors.tsv, a row for each script a person or the host starts. Its columns:
//   path     the script, by its path in the repository
//   start    `program` for bionic's built program; a file of tools/ts/ for a workshop tool, whose launcher is not written here
//   codes    the codes the script ends with; `any` where those are open; `command` where it hands on a command's code
//   after    the code when the script's lines come to their end
//   early    the beginning of a line, or empty: those above it ask the shell alone, so a call they end starts no program
//   until    the beginning of the first line that needs the library
//   passes   what this launcher lets through and its script does not: a word of PASSES, or empty
import { chmodSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join, relative } from "node:path";
import { ROOT } from "./fenced.ts";
import { fileAt, recordedCommit } from "./recorded.ts";

export const TABLE = "tools/launchers/doors.tsv";
const LOADER = "payload/scripts/lib/loader.sh";
const CEILINGS = "payload/scripts/lib/ceilings.sh";
const STEP = "tools/launchers/launch-step.sh";
/** Where the shared files stand once written, and what each is made from. */
export const SHARED: ReadonlyMap<string, string> = new Map([
  [LOADER, STEP],
  ["payload/scripts/lib/build.sh", "tools/launchers/build-step.sh"],
]);

/** A file's path in an install, whose root is the repository's payload/. */
const inPlugin = (path: string): string => path.replace(/^payload\//, "");

const COLUMNS = ["path", "start", "codes", "after", "early", "until", "passes"] as const;
export type Row = Readonly<Record<(typeof COLUMNS)[number], string>>;

export function readTable(text: string): readonly Row[] {
  const lines = text.split("\n");
  const at = lines.indexOf(COLUMNS.join("\t"));
  if (at < 0 || lines.at(-1) !== "") throw new Error(`${TABLE}: its columns or its last newline is missing`);
  return lines.slice(at + 1, -1).map((line): Row => {
    const cells = line.split("\t");
    if (cells.length !== COLUMNS.length) throw new Error(`${TABLE}: ${cells[0] ?? ""} has ${cells.length} cells, not ${COLUMNS.length}`);
    const [path = "", start = "", codes = "", after = "", early = "", until = "", passes = ""] = cells;
    return { path, start, codes, after, early, until, passes };
  });
}

/** Where the one line that begins with a mark stands: a mark found twice, or nowhere, would cut in the wrong place. */
function only(lines: readonly string[], mark: string, file: string): number {
  const found = lines.flatMap((line, at) => (mark !== "" && line.startsWith(mark) ? [at] : []));
  const [at] = found;
  if (at === undefined || found.length > 1) throw new Error(`${file} has ${found.length} lines that begin '${mark}', not one`);
  return at;
}

/** The script's own lines, above and below `early`: from the first that is no comment up to `until`, blank lines and comments at the end left out. */
export function take(row: Row, script: string): { readonly first: string; readonly text: string } {
  const lines = script.split("\n");
  const idle = (line: string | undefined): boolean => line !== undefined && /^\s*(#.*)?$/.test(line);
  const cut = (from: number, to: number): string => {
    let [a, b] = [from, to];
    while (a < b && idle(lines[a])) a += 1;
    while (b > a && idle(lines[b - 1])) b -= 1;
    return lines.slice(a, b).map((line) => `${line}\n`).join("");
  };
  const middle = row.early === "" ? 0 : only(lines, row.early, row.path);
  const end = only(lines, row.until, row.path);
  const text = cut(middle, end);
  if (text === "") throw new Error(`${row.path} has no line of its own before '${row.until}'`);
  return { first: cut(0, middle), text };
}

interface Registered {
  readonly hooks: Readonly<Record<string, readonly { readonly hooks: readonly { readonly command: string; readonly timeout: number }[] }[]>>;
}
/** The seconds the host gives each registered call, by the script and then by the call's arguments. */
export type Limits = ReadonlyMap<string, ReadonlyMap<string, number>>;
export function readLimits(json: string): Limits {
  const found = new Map<string, Map<string, number>>();
  const registered = JSON.parse(json) as Registered;
  for (const { command, timeout } of Object.values(registered.hooks).flat().flatMap((one) => one.hooks)) {
    const [, script, words = ""] = /^\$\{CLAUDE_PLUGIN_ROOT\}\/(\S+)(?: ([a-z -]+))?$/.exec(command) ?? [];
    if (script === undefined || !Number.isInteger(timeout)) throw new Error(`a registration cannot be read: ${command}`);
    const calls = found.get(script) ?? new Map<string, number>();
    calls.set(words, Math.min(timeout, calls.get(words) ?? timeout));
    found.set(script, calls);
  }
  return found;
}

/** The arms that say how long the host gives this call: a call it did not register has no limit. */
function limitArms(calls: ReadonlyMap<string, number> | undefined): string {
  const byLimit = new Map<number, string[]>();
  for (const [words, limit] of calls ?? []) byLimit.set(limit, [...(byLimit.get(limit) ?? []), `'${words}'`]);
  const arms = [...byLimit].map(([limit, words]) => `${words.join("|")}) _launch_limit=${limit} ;; `);
  return arms.length === 0 ? "_launch_limit=-" : `case "$*" in ${arms.join("")}*) _launch_limit=- ;; esac`;
}

/** The lines that let a call through ahead of the script's own, by the table's word for them. */
const PASSES: ReadonlyMap<string, string> = new Map([
  ["", ""],
  ["bun", `# Setup's line with the yes for Bun: without it no session could obtain the Bun the program is built with.
_launch_root="$(cd "$_launch_dir/.." 2>/dev/null && pwd -P)" || _launch_root="$_launch_dir/.."
[ "$(printf '%s' "\${_launch_in:-}" | jq -r '.tool_input.command // empty' 2>/dev/null)" != "printf 'y\\\\n' | bash $_launch_root/scripts/setup.sh --only tool:bun" ] || exit 0
`],
]);

/** Starts the program by the shared file, looked for where it stands from the script: in an install, then in the repository. */
function begin(path: string): string {
  const from = (one: (path: string) => string): string => relative(dirname(one(path)), dirname(one(LOADER)));
  return [...new Set([from(inPlugin), from((one) => one)])].map((lib) => `_launch_lib="$_launch_dir/${lib}"
# shellcheck source=/dev/null
[ ! -r "$_launch_lib/loader.sh" ] || { . "$_launch_lib/loader.sh"; launch "$@"; }`).join("\n");
}

/**
 * The shared step with the recorded shell's words in the places its marks hold: the loader's block, which finds the library,
 * and the seconds a wall keeps for its own answer.
 */
export function filled(step: string, loader: string, ceilings: string): string {
  const [block, limits] = [loader.split("\n"), ceilings.split("\n")];
  const [from, to] = [only(block, "# --- bionic-loader/v2 BEGIN", LOADER), only(block, "# --- bionic-loader/v2 END", LOADER)];
  if (to < from) throw new Error(`${LOADER} ends its block before it begins`);
  const margin = limits[only(limits, "SC_MARGIN_S=", CEILINGS)] ?? "";
  if (!/=\d+$/.test(margin)) throw new Error(`${CEILINGS} gives no number of seconds: ${margin}`);
  const lines = step.split("\n");
  lines.splice(only(lines, "# --- the recorded loader stands here", STEP), 1, ...block.slice(from, to + 1));
  lines.splice(only(lines, "# --- the recorded margin stands here", STEP), 1, margin.replace("SC", "_LAUNCH"));
  return lines.join("\n");
}

/**
 * The file at a script's path. It defines `launch_door`, its script's lines up to the first use of the library, and sets, before
 * it calls the shared step's `launch`:
 *   _launch_script   the script's path in the plugin
 *   _launch_dir      the folder it was run from
 *   _launch_limit    the seconds its registration gives, or `-` for a call that has none
 *   _launch_codes, _launch_after   those columns of the table
 *   _launch_search   `yes` where its script searches the marketplace and the cache
 *   _launch_lib      the folder of the shared step
 *   _launch_why      empty, until the program has failed
 */
export function launcher(row: Row, recorded: string, limits: Limits): string {
  const script = inPlugin(row.path);
  const { first, text } = take(row, recorded);
  const passes = PASSES.get(row.passes);
  if (passes === undefined) throw new Error(`${TABLE}: ${row.path} passes '${row.passes}', which is no word for a call`);
  return `#!/bin/bash
# tools/ts/launchers.ts writes this from ${TABLE} and the recorded script: change those.
${first}launch_door() {
${passes}${text}}
_launch_script=${script} _launch_codes="${row.codes}" _launch_after=${row.after} _launch_search=${text.includes("bionic_load") ? "yes" : "no"} _launch_why=
case "$0" in */*) _launch_dir="\${0%/*}" ;; *) _launch_dir="." ;; esac
${limitArms(limits.get(script))}
${begin(row.path)}
# No sound shared file: the library counts as missing.
BIONIC_LIB="" BIONIC_LIB_MISSING=loader.sh
launch_door "$@"
exit ${row.after}
`;
}

/** Every file the generator writes, by its path. */
export function launchers(): ReadonlyMap<string, string> {
  const read = (path: string): string => readFileSync(join(ROOT, path), "utf8");
  const commit = recordedCommit();
  const limits = readLimits(read("hooks/hooks.json"));
  const rows = readTable(read(TABLE));
  const known = new Set(rows.map((row) => inPlugin(row.path)));
  for (const script of limits.keys()) if (!known.has(script)) throw new Error(`${script} is registered and has no row in ${TABLE}`);
  return new Map([
    ...rows.filter((row) => row.start === "program").map((row): [string, string] => [row.path, launcher(row, fileAt(commit, row.path), limits)]),
    ...[...SHARED].map(([to, from]): [string, string] => [to, to === LOADER ? filled(read(from), fileAt(commit, LOADER), fileAt(commit, CEILINGS)) : read(from)]),
  ]);
}

export function writeAll(folder: string): void {
  for (const [path, text] of launchers()) {
    const to = join(folder, path);
    mkdirSync(dirname(to), { recursive: true });
    writeFileSync(to, text);
    chmodSync(to, SHARED.has(path) ? 0o644 : 0o755);
  }
}

if (import.meta.main) {
  const [verb, folder, ...more] = process.argv.slice(2);
  if (verb !== "write" || folder === undefined || more.length > 0) {
    process.stderr.write("usage: launchers.ts write <folder>\n");
    process.exit(2);
  }
  writeAll(folder);
}
