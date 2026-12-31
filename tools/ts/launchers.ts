// Writes the launchers: the shell file that stands at each script's path and starts bionic's program in its name.
//   bun tools/ts/launchers.ts write <folder>   writes each launcher, and the two files they share, at its path under <folder>
//   bun tools/ts/launchers.ts take             prints the table with each script's own lines copied from the recorded commit
// The table is tools/launchers/doors.tsv, a row for each script a person or the host starts. Its columns:
//   path     the script, by its path in the repository
//   start    `program` for bionic's built program; a file of tools/ts/ for a workshop tool, whose launcher is not written here
//   codes    the codes the script ends with; `any` where those are open; `command` where it hands on a command's code
//   after    the code when the lines in `text` come to their end
//   early    the line `first` stops before, or empty: lines that ask the shell alone, so a call they end starts no program
//   until    the line `text` stops before: the first that needs the library
//   also     lines run ahead of `text`, which the script does not have
//   first, text   the script's lines, word for word
// In a cell a newline is \n, a tab \t and a backslash \\.
import { chmodSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { ROOT } from "./fenced.ts";
import { fileAt, recordedCommit } from "./recorded.ts";

export const TABLE = "tools/launchers/doors.tsv";
const LOADER = "payload/scripts/lib/loader.sh";
/** Where the shared files stand once written, and what each is made from. */
export const SHARED: ReadonlyMap<string, string> = new Map([
  [LOADER, "tools/launchers/launch-step.sh"],
  ["payload/scripts/lib/build.sh", "tools/launchers/build-step.sh"],
]);

const COLUMNS = ["path", "start", "codes", "after", "early", "until", "also", "first", "text"] as const;
export type Row = Readonly<Record<(typeof COLUMNS)[number], string>>;
/** The table: the lines ahead of its rows, and the rows. */
export interface Table {
  readonly head: string;
  readonly rows: readonly Row[];
}

const cell = (text: string): string => text.replaceAll("\\", "\\\\").replaceAll("\n", "\\n").replaceAll("\t", "\\t");
const uncell = (cell: string): string => cell.replace(/\\(.)/g, (_, c: string) => (c === "n" ? "\n" : c === "t" ? "\t" : c));

export function readTable(text: string): Table {
  const lines = text.split("\n");
  const at = lines.indexOf(COLUMNS.join("\t"));
  if (at < 0 || lines.at(-1) !== "") throw new Error(`${TABLE}: its columns or its last newline is missing`);
  const rows = lines.slice(at + 1, -1).map((line): Row => {
    const cells = line.split("\t");
    if (cells.length !== COLUMNS.length) throw new Error(`${TABLE}: ${cells[0] ?? ""} has ${cells.length} cells, not ${COLUMNS.length}`);
    const [path = "", start = "", codes = "", after = "", early = "", until = "", also = "", first = "", body = ""] = cells.map(uncell);
    return { path, start, codes, after, early, until, also, first, text: body };
  });
  return { head: lines.slice(0, at).join("\n"), rows };
}

export function writeTable(table: Table): string {
  const rows = table.rows.map((row) => COLUMNS.map((name) => cell(row[name])).join("\t"));
  return `${[table.head, COLUMNS.join("\t"), ...rows].join("\n")}\n`;
}

/** The script's own lines: from the first that is no comment up to the row's marks, blank lines and comments at the end left out. */
export function take(row: Row, script: string): Row {
  if (row.start !== "program") return row;
  const lines = script.split("\n");
  const idle = (line: string | undefined): boolean => line !== undefined && /^\s*(#.*)?$/.test(line);
  const find = (mark: string): number => {
    const at = lines.indexOf(mark);
    if (mark === "" || at < 0) throw new Error(`${row.path} has no line '${mark}'`);
    return at;
  };
  const cut = (from: number, to: number): string => {
    let [a, b] = [from, to];
    while (a < b && idle(lines[a])) a += 1;
    while (b > a && idle(lines[b - 1])) b -= 1;
    return lines.slice(a, b).map((line) => `${line}\n`).join("");
  };
  const middle = row.early === "" ? 0 : find(row.early);
  return { ...row, first: cut(0, middle), text: cut(middle, find(row.until)) };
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

const START = '[ ! -r "$_launch_lib/loader.sh" ] || { . "$_launch_lib/loader.sh"; launch "$@"; }';
/** Starts the program by the shared file, looked for where the script looks for its library. */
function begin(path: string): string {
  if (!path.startsWith("hooks/")) return `_launch_lib="$_launch_dir/lib"\n# shellcheck source=/dev/null\n${START}`;
  return `for _launch_lib in "$_launch_dir/../scripts/lib" "$_launch_dir/../payload/scripts/lib"; do\n  # shellcheck source=/dev/null\n  ${START}\ndone`;
}

const HERE = "# --- the recorded loader stands here\n";
/**
 * The shared step with the loader's block in the place its mark holds. The block finds the library, and has one home, the
 * recorded shell, as each script's own lines have.
 */
export function filled(step: string, loader: string): string {
  const only = (text: string, line: string, file: string): number => {
    const at = `\n${text}`.split(`\n${line}`);
    if (at.length !== 2) throw new Error(`${file} holds the line '${line.trim()}' ${at.length - 1} times, not once`);
    return at[0]?.length ?? 0;
  };
  const end = "# --- bionic-loader/v2 END\n";
  const [from, to] = [only(loader, "# --- bionic-loader/v2 BEGIN\n", LOADER), only(loader, end, LOADER)];
  if (to < from) throw new Error(`${LOADER} ends its block before it begins`);
  const at = only(step, HERE, "tools/launchers/launch-step.sh");
  return step.slice(0, at) + loader.slice(from, to + end.length) + step.slice(at + HERE.length);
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
export function launcher(row: Row, limits: Limits): string {
  const script = row.path.replace(/^payload\//, "");
  return `#!/bin/bash
# tools/ts/launchers.ts writes this from ${TABLE}: change those.
${row.first}launch_door() {
${row.also}${row.text}}
_launch_script=${script} _launch_codes="${row.codes}" _launch_after=${row.after} _launch_search=${row.text.includes("bionic_load") ? "yes" : "no"} _launch_why=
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
export function launchers(root: string = ROOT): ReadonlyMap<string, string> {
  const read = (path: string): string => readFileSync(join(root, path), "utf8");
  const limits = readLimits(read("hooks/hooks.json"));
  const { rows } = readTable(read(TABLE));
  const known = new Set(rows.map((row) => row.path.replace(/^payload\//, "")));
  for (const script of limits.keys()) if (!known.has(script)) throw new Error(`${script} is registered and has no row in ${TABLE}`);
  return new Map([
    ...rows.filter((row) => row.start === "program").map((row): [string, string] => [row.path, launcher(row, limits)]),
    ...[...SHARED].map(([to, from]): [string, string] => [to, to === LOADER ? filled(read(from), fileAt(recordedCommit(), LOADER)) : read(from)]),
  ]);
}

export function writeAll(folder: string, root: string = ROOT): void {
  for (const [path, text] of launchers(root)) {
    const to = join(folder, path);
    mkdirSync(dirname(to), { recursive: true });
    writeFileSync(to, text);
    chmodSync(to, SHARED.has(path) ? 0o644 : 0o755);
  }
}

if (import.meta.main) {
  const [verb, what, ...more] = process.argv.slice(2);
  if (verb === "write" && what !== undefined && more.length === 0) writeAll(what);
  else if (verb === "take" && what === undefined) {
    const table = readTable(readFileSync(join(ROOT, TABLE), "utf8"));
    process.stdout.write(writeTable({ ...table, rows: table.rows.map((row) => take(row, row.start === "program" ? fileAt(recordedCommit(), row.path) : "")) }));
  } else {
    process.stderr.write("usage: launchers.ts write <folder> | take\n");
    process.exit(2);
  }
}
