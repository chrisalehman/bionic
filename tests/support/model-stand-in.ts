// What stands for the program of a fresh model in a test: one of its name in a folder that the test puts first on the path. It keeps what it
// was asked and answers as the test says, so that no test starts the real one, which would cost money.
import { existsSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, realpathSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";

/** What it does once it was asked. */
export type Answers =
  | { readonly prints: string; readonly code?: number }
  /** It prints nothing and ends only when it is made to. */
  | "never"
  /** It ends without a look at what it was asked. */
  | "unheard";

export interface AskedOfModel {
  /** The folder it was started in, its links followed, and the names of what stood there. */
  readonly folder: string;
  readonly holds: readonly string[];
  readonly words: readonly string[];
  /** What came on its standard input. */
  readonly question: string;
  /** The names in its environment, and no value. */
  readonly names: readonly string[];
}
export interface ModelStandIn {
  /** The folder for the path. */
  readonly bin: string;
  readonly asked: () => readonly AskedOfModel[];
  /** The ids of its processes. */
  readonly processes: () => readonly number[];
}

/** An answer as the program prints one: the model's own words in a member of a JSON object. */
export const printed = (answer: string): { readonly prints: string } => ({ prints: JSON.stringify({ type: "result", result: answer, total_cost_usd: 0.25 }) });
export const AGREES = printed('{"ok": true}');
export const objecting = (reason: string, ...stands: readonly string[]): Answers =>
  printed(JSON.stringify({ ok: false, reason, searched: stands.map((nearest) => ({ for: "a rule", nearest, same: true })) }));

const quoted = (word: string): string => `'${word.replaceAll("'", "'\\''")}'`;

export function modelStandIn(answers: Answers): ModelStandIn {
  const top = realpathSync(mkdtempSync(join(tmpdir(), "model-")));
  const [bin, kept, answer] = [join(top, "bin"), join(top, "asked"), join(top, "answer")];
  for (const folder of [bin, kept]) mkdirSync(folder);
  writeFileSync(answer, typeof answers === "string" ? "" : answers.prints);
  const ends = answers === "never" ? "trap 'kill $!; exit 143' TERM\nsleep 30 & wait" : `cat ${quoted(answer)}\nexit ${typeof answers === "string" ? 0 : answers.code ?? 0}`;
  writeFileSync(join(bin, "claude"), [
    "#!/bin/sh",
    `n=1; while ! mkdir ${quoted(kept)}/$n 2>/dev/null; do n=$((n + 1)); done; at=${quoted(kept)}/$n`,
    'echo $$ > "$at/process"; pwd -P > "$at/folder"; ls -A > "$at/holds"; printf \'%s\\0\' "$@" > "$at/words"; env | sed -n \'s/^\\([A-Za-z_][A-Za-z0-9_]*\\)=.*/\\1/p\' > "$at/names"',
    answers === "unheard" ? 'exec 0<&-; : > "$at/question"' : 'cat > "$at/question"',
    ends, "",
  ].join("\n"), { mode: 0o755 });

  const calls = (): readonly string[] => readdirSync(kept).sort((a, b) => Number(a) - Number(b)).map((name) => join(kept, name)).filter((at) => existsSync(join(at, "question")));
  const read = (at: string, name: string): string => readFileSync(join(at, name), "utf8");
  const lines = (text: string): readonly string[] => text.split("\n").filter((line) => line !== "");
  return {
    bin,
    asked: () => calls().map((at) => ({
      folder: read(at, "folder").trimEnd(), holds: lines(read(at, "holds")), words: read(at, "words").split("\0").slice(0, -1), question: read(at, "question"), names: lines(read(at, "names")),
    })),
    processes: () => calls().map((at) => Number(read(at, "process"))),
  };
}
