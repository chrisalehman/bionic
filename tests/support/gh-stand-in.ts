// What stands for gh in a test: a program under the run's folder that answers from a file of answers and keeps what it was asked. A
// test hands its path in where the program would have gh's. As gh does, it runs git where it stands: whatever a repository's own
// settings name for git to run, runs when this is started inside that repository.
import { spawnSync } from "node:child_process";
import { appendFileSync, existsSync, mkdtempSync, readFileSync, realpathSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";

export interface Answer {
  /** The words an asked command begins with. Of several answers that fit, the first is given. */
  readonly to: readonly string[];
  readonly out?: string;
  readonly err?: string;
  readonly code?: number;
}
export interface Asked {
  /** The folder it was started in, its links followed. */
  readonly folder: string;
  readonly words: readonly string[];
}
export interface StandIn {
  readonly program: string;
  /** Everything it was asked, in order. */
  readonly asked: () => readonly Asked[];
}

/** The code of a question with no answer. gh has none of this number, so a test cannot take it for one of gh's own. */
export const UNANSWERED = 99;
const ANSWERS = "answers.json";
const ASKED = "asked.jsonl";

export function ghStandIn(answers: readonly Answer[]): StandIn {
  const folder = realpathSync(mkdtempSync(join(tmpdir(), "gh-")));
  const program = join(folder, "gh");
  writeFileSync(join(folder, ANSWERS), JSON.stringify(answers));
  writeFileSync(program, `#!${process.execPath}\nimport { answer } from ${JSON.stringify(import.meta.path)};\nprocess.exitCode = answer(${JSON.stringify(folder)}, process.argv.slice(2));\n`, { mode: 0o755 });
  const kept = join(folder, ASKED);
  return { program, asked: () => (existsSync(kept) ? readFileSync(kept, "utf8").trimEnd().split("\n").map((line) => JSON.parse(line) as Asked) : []) };
}

/** What the program does when it is started: it gives the exit code. */
export function answer(folder: string, words: readonly string[]): number {
  const asked: Asked = { folder: process.cwd(), words };
  appendFileSync(join(folder, ASKED), `${JSON.stringify(asked)}\n`);
  const git = spawnSync("git", ["status"], { stdio: "ignore" });
  const found = git.error === undefined ? (JSON.parse(readFileSync(join(folder, ANSWERS), "utf8")) as readonly Answer[]).find(({ to }) => to.every((word, i) => words[i] === word)) : undefined;
  if (found === undefined) {
    process.stderr.write(`gh stand-in: ${git.error === undefined ? "no answer" : "no git to run"} for: ${words.join(" ")}\n`);
    return UNANSWERED;
  }
  process.stdout.write(found.out ?? "");
  process.stderr.write(found.err ?? "");
  return found.code ?? 0;
}
