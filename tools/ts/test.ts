// The one test command of this repository:
//   bun tools/ts/test.ts                          every test file, the replay of the recorded calls among them, inside the sandbox
//   bun tools/ts/test.ts --count <program> [...]  any other command in the folder it is started in, and what it cost in the same measure
// It ends with 0 only where every test ran and passed. The recordings hold private data and are in no repository, so a machine without them
// cannot make the replay: here that is a failure, and the script `check`, which passes over the replay there, is for such a machine.
import { spawn, spawnSync } from "node:child_process";
import { readdirSync, statSync } from "node:fs";
import { constants } from "node:os";
import { join } from "node:path";
import { recordingsOf } from "./record.ts";
import { FINAL_BUILD } from "./recorded.ts";
import { ROOT } from "./sandbox.ts";

// ---- what a command cost

/** macOS gives each process the next number, and after the highest begins again at the lowest. */
const [LOWEST, HIGHEST] = [100, 99_998];
/** How many processes were started from one number to another, the last one counted. */
export const startsBetween = (before: number, after: number): number => after - before + (after < before ? HIGHEST - LOWEST + 1 : 0);
/** The number of a process that is started to be asked for it. */
function newestNumber(): number {
  const { pid, error } = spawnSync("/usr/bin/true");
  if (error !== undefined || pid === 0) throw new Error(`no program could be started, so none can be counted: ${error?.message ?? "it has no number"}`);
  return pid;
}
/** Often enough that the numbers cannot go round once between two looks. */
const BETWEEN_LOOKS = 2_000;
/** Counts every program that is started on the machine from now on, but for its own, and gives the count when asked. */
export function countingStarts(between = BETWEEN_LOOKS, newest: () => number = newestNumber): () => number {
  let [last, starts] = [newest(), 0];
  const look = (): void => {
    const now = newest();
    starts += startsBetween(last, now) - 1;
    last = now;
  };
  const looking = setInterval(look, between);
  return () => {
    clearInterval(looking);
    look();
    return starts;
  };
}

interface Cost {
  readonly seconds: number;
  readonly starts: number;
}
interface Ended extends Cost {
  readonly code: number;
  readonly printed: string;
}
/** Starts a command, shows what it prints as it comes where it is asked to, and gives how it ended and what it cost. */
export function costOf([program = "", ...words]: readonly string[], folder: string, isShown = true): Promise<Ended> {
  const [began, starts] = [performance.now(), countingStarts()];
  const child = spawn(program, words, { cwd: folder, stdio: ["ignore", "pipe", "pipe"] });
  const printed: Buffer[] = [];
  for (const [from, to] of [[child.stdout, process.stdout], [child.stderr, process.stderr]] as const) {
    from.on("data", (some: Buffer) => {
      printed.push(some);
      if (isShown) to.write(some);
    });
  }
  return new Promise((resolve, reject) => {
    child.on("error", (error) => {
      starts();
      reject(error);
    });
    child.on("close", (code, signal) => {
      resolve({ code: code ?? 128 + (signal === null ? 0 : constants.signals[signal]), seconds: (performance.now() - began) / 1_000, starts: starts(), printed: Buffer.concat(printed).toString() });
    });
  });
}
const costSaid = ({ seconds, starts }: Cost): string => `${Math.round(seconds)} seconds, ${starts} programs started`;
const HOLDS = "a count is of every program started on the machine during the run, so it holds on a quiet machine only, and beside a count of the same machine";

// ---- the run of the tests

/**
 * What the shell's suite cost, whole and at its released commit, counted as this file counts. The machine and the day stand with it, and so
 * does what was not in it: a count that is put in its place is taken in the same way, of a machine that did nothing else.
 */
export const SHELL_SUITE: Cost & { readonly where: string } = {
  seconds: 2_551, starts: 8_118_058, where: "on the 24GB Mac on 2 January 2027, outside the sandbox and without the one file that is run on its own for its times",
};
/** One file at a time: the recorder puts its worlds at the same places of the run's folder each time, so of two files at once one would take the other's. */
export const IN_SANDBOX: readonly string[] = [process.execPath, join(ROOT, "tools/ts/sandbox.ts"), "bun", "test"];
export const EVERY_TEST: readonly string[] = [...IN_SANDBOX, "./tests/"];

/** What Bun says last of a run, or null where the run did not come to that. */
function tallyOf(printed: string): { readonly files: number; readonly of: (name: string) => number } | null {
  const said = [...Bun.stripANSI(printed).matchAll(/((?:^ *\d+ .*\n)+)^Ran \d+ tests? across (\d+) files?\./gm)].at(-1);
  if (said === undefined) return null;
  const [, counts = "", files] = said;
  return { files: Number(files), of: (name) => Number(new RegExp(`^ *(\\d+) ${name}$`, "m").exec(counts)?.[1] ?? 0) };
}
const hasCalls = (recordings: string): boolean => {
  try {
    return readdirSync(join(recordings, "calls")).some((name) => statSync(join(recordings, "calls", name)).size > 0);
  } catch {
    return false;
  }
};

export interface Asked {
  /** The command that runs the tests. */
  readonly command?: readonly string[];
  readonly recordings?: string;
  /** Whether what the tests print is shown as it comes. */
  readonly isShown?: boolean;
}
/** Runs the tests, and gives the code to end with and what is said after all they printed. */
export async function testRun({ command = EVERY_TEST, recordings = recordingsOf(ROOT, FINAL_BUILD), isShown = true }: Asked = {}): Promise<{ readonly code: 0 | 1; readonly lines: readonly string[] }> {
  if (!hasCalls(recordings)) return { code: 1, lines: [`test: refused, and nothing was run — there are no recorded calls in ${recordings}, so the replay cannot be made`] };
  const ended = await costOf(command, ROOT, isShown);
  const tally = tallyOf(ended.printed);
  const notRun = (tally?.of("skip") ?? 0) + (tally?.of("todo") ?? 0);
  const faults = [
    ...(ended.code === 0 ? [] : [`the run of the tests ended with ${ended.code}`]),
    ...(tally === null ? ["it did not say what it ran"] : []),
    // A test that is passed over shows nothing, and a run that hides one would pass with it.
    ...(notRun === 0 ? [] : [`${notRun} of the tests did not run`]),
  ];
  return {
    code: faults.length === 0 ? 0 : 1,
    lines: [
      ...(tally === null ? [] : [`test: ${tally.of("pass")} passed, ${tally.of("fail")} failed, ${notRun} not run, in ${tally.files} files`]),
      `test: this run: ${costSaid(ended)}`, `test: the shell's suite: ${costSaid(SHELL_SUITE)}, ${SHELL_SUITE.where}`, `test: ${HOLDS}`,
      ...faults.map((why) => `test: refused — ${why}`),
    ],
  };
}

if (import.meta.main) {
  const [first, ...command] = process.argv.slice(2);
  if (first === undefined) {
    const { code, lines } = await testRun();
    for (const line of lines) console.log(line);
    process.exitCode = code;
  } else if (first === "--count" && command.length > 0) {
    const ended = await costOf(command, process.cwd());
    console.log(`count: ${costSaid(ended)}, ended with ${ended.code}; ${HOLDS}`);
    process.exitCode = ended.code;
  } else {
    console.error("usage: bun tools/ts/test.ts [--count <program> [argument …]]");
    process.exitCode = 1;
  }
}
