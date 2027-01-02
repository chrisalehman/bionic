// What a log of the test runner's says failed. It is read as it stands and never written. Whether the run passed is not taken from it: the
// harness reports that.
import { bodyOf } from "./written-document.ts";

export interface FailuresInALog {
  /** How many test files it counts as failed. Null where it holds no count, as where the run was cut off. */
  readonly counted: number | null;
  /** The test files it names as failed, each once, as it names them. */
  readonly names: readonly string[];
}

const BEGINS = /^head=(?:[0-9a-f]+|none) dirty=(?:[0-9]+|none)$/;
const COUNT = /^Gating: [0-9]+ passed, ([0-9]+) failed$/;
const NAMES = "Failed:";
const NAME = /^ {4}- ([^ ]+)/;
/** Of two runs in one log the last is meant, and of two counts of one run the last too: a test may have run the runner itself. */
export function failuresIn(log: string): FailuresInALog {
  let counted: number | null = null;
  let names: readonly string[] = [];
  let isNaming = false;
  for (const { text } of bodyOf(log).lines) {
    const [, count] = COUNT.exec(text) ?? [];
    const name: string | undefined = isNaming ? NAME.exec(text)?.[1] : undefined;
    if (count !== undefined || BEGINS.test(text)) [counted, names] = [count === undefined ? null : Number(count), []];
    if (name !== undefined) names = [...names, name];
    isNaming = name !== undefined || (counted !== null && text === NAMES);
  }
  return { counted, names: [...new Set(names)] };
}
