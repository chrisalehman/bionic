// The real tool beside the kit: a test names many cases, the shell text that answers one of them, and the kit's own answer. Where
// `comparison` of units/compare.ts calls a function of a shell file and its translation, each in a folder and a state of its own,
// this holds the raw bytes of a tool of the system to one operation of the kit, thousands of cases to one start of the shell.
import { expect } from "bun:test";
import { spawnSync } from "node:child_process";
import { tmpdir } from "node:os";
import { decode, encode, type Locale } from "../payload/ts/kit/text.ts";
import type { BashVersion } from "../payload/ts/shapes.ts";
import { EVERYWHERE } from "./units/compare.ts";

export type Case = readonly string[];
export type Cases = readonly Case[];

/** Each bash of `EVERYWHERE`: its path and what it says its version is. */
export const BASHES: readonly { readonly path: string; readonly version: BashVersion }[] = EVERYWHERE.bash.map((bash) => {
  const [path = "", major, minor] = spawnSync(bash, ["-c", 'echo "$BASH ${BASH_VERSINFO[0]} ${BASH_VERSINFO[1]}"'], { encoding: "utf8" }).stdout.trim().split(" ");
  return { path, version: { major: Number(major), minor: Number(minor) } };
});
const tools = (name: string, nocase = false): Locale => ({ ctype: name, collate: name, nocase });

/**
 * Runs `body` in one bash for every case, its fields in $1, $2 and on, and gives what each printed. The cases come by standard
 * input with a NUL behind each field, since an argument could not hold a byte that is no character.
 */
export function real(cases: Cases, body: string, options: { readonly locale: string; readonly bash?: string; readonly setup?: string }): readonly string[] {
  const names = Array.from({ length: cases[0]?.length ?? 0 }, (_, i) => `f${i}`);
  const script = `${options.setup ?? ""}
while ${names.map((name) => `IFS= read -r -d '' ${name}`).join(" && ")}; do set -- ${names.map((name) => `"$${name}"`).join(" ")}
( ${body}
) </dev/null 2>/dev/null; printf '\\0\\001'; done`;
  const run = spawnSync(options.bash ?? "/bin/bash", ["-c", script], {
    input: encode(cases.flat().map((one) => `${one}\0`).join("")), env: { PATH: "/usr/bin:/bin", LC_ALL: options.locale, TMPDIR: tmpdir() }, maxBuffer: 1 << 28,
    // bash 3.2 makes the file behind a `<<<` in the folder it stands in.
    cwd: tmpdir(),
  });
  const answers = run.stdout.toString("latin1").split("\0\x01").slice(0, -1).map((one) => decode(Buffer.from(one, "latin1")));
  if (answers.length !== cases.length) throw new Error(`bash answered ${answers.length} of ${cases.length} cases: ${run.stderr.toString()}`);
  return answers;
}
/** Holds the kit to those answers: what differs is shown case by case. A list of answers that are all alike proves nothing. */
export function held(cases: Cases, answers: readonly string[], kit: (...fields: string[]) => string, where = ""): void {
  const wrong = cases.flatMap((fields, i) => {
    const mine = kit(...fields);
    return mine === answers[i] ? [] : [{ where, fields, kit: mine, real: answers[i] }];
  });
  expect(wrong.slice(0, 12)).toEqual([]);
  expect(new Set(answers).size).toBeGreaterThan(1);
}
/** A command whose output counts only where it ended well, and is `stops` where the tool gave a bad status. */
export const orStops = (command: string): string => `out=$(${command}; rc=$?; printf .; exit $rc) && printf '%s' "\${out%.}" || printf stops`;
/** The kit's answer, or `said` where it ends as the tool does. A refusal of what the kit does not hold is none, and goes on. */
export function stopping(kit: () => string, said = "stops"): string {
  try {
    return kit();
  } catch (error) {
    if (error instanceof Error && error.message.includes("and the kit with it")) return said;
    throw error;
  }
}
/** The same in each locale. */
export function eachTool(cases: Cases, body: string, kit: (loc: Locale, ...fields: string[]) => string): void {
  for (const locale of EVERYWHERE.locale) held(cases, real(cases, body, { locale }), (...fields) => kit(tools(locale), ...fields), locale);
}
/** The same in each locale and in both versions of bash. */
export function eachBash(cases: Cases, body: string, kit: (loc: Locale, ...fields: string[]) => string, options: { readonly nocase?: boolean; readonly setup?: string } = {}): void {
  const setup = `${options.setup ?? ""}${options.nocase === true ? "\nshopt -s nocasematch" : ""}`;
  for (const locale of EVERYWHERE.locale) {
    for (const { path, version } of BASHES) {
      held(cases, real(cases, body, { locale, bash: path, setup }), (...fields) => kit({ ...tools(locale, options.nocase === true), bash: version }, ...fields), `${locale} bash ${version.major}.${version.minor}`);
    }
  }
}

/** Cases made by chance that is the same on every run. */
export function some(seed: number, count: number, make: (pick: <T>(from: readonly T[]) => T, below: (n: number) => number) => Case): Cases {
  let state = seed;
  const below = (n: number): number => {
    state = (Math.imul(state, 1103515245) + 12345) >>> 0;
    return (state >>> 8) % n;
  };
  const pick = <T,>(from: readonly T[]): T => {
    const one = from[below(from.length)];
    if (one === undefined) throw new Error("nothing to pick from");
    return one;
  };
  return Array.from({ length: count }, () => make(pick, below));
}
/** Each of one list with each of the next. */
export const crossed = (...lists: readonly Case[]): Cases => lists.reduce<Cases>((all, list) => all.flatMap((one) => list.map((next) => [...one, next])), [[]]);

/** A byte that is no character, as the kit holds it. */
export const BAD = "\udcff";
/** Values as they come: empty, blanks, several bytes to a character, a byte that is none, and half of one. */
export const TEXTS: readonly string[] = [
  "", "a", "abc", "é", "aéb", "€uro ça", "😀x😀", BAD, `a${BAD}é c`, "\udcc3", "a\udce2\udc82", "\udce2\udc82b", "  two  words  ", "\ta\t b\t", "a\nb\nc", "\n", "a\n\n", "ABC Éà", "x=y=z", "a/b//c/", "*", "a*b?[c]\\d",
  "-n", "0123456789", "~a", "ÿ\u00a0\u3000İıß", "a\r\n",
];
