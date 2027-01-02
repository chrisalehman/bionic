// What a log of the test runner's says failed, and of which commit. It is read as it stands and never written. Whether the run passed is
// not taken from it: the harness reports that.
import { bodyOf } from "./written-document.ts";

export interface FailuresInALog {
  /** The commit it says the run began at. Null where it names none. */
  readonly commit: string | null;
  /** Whether it says that the run began over changes that were not committed. */
  readonly uncommitted: boolean;
  /** How many test files it counts as failed. Null where it holds no count, as where the run was cut off. */
  readonly counted: number | null;
  /** The test files it names as failed, each once, as it names them. */
  readonly names: readonly string[];
}

const BEGINS = /^head=([0-9a-f]+|none) dirty=([0-9]+|none)$/;
const COUNT = /^Gating: [0-9]+ passed, ([0-9]+) failed$/;
const NAMES = "Failed:";
const NAME = /^ {4}- ([^ ]+)/;
/** Of two runs in one log the last is meant, and of two counts of one run the last too: a test may have run the runner itself. */
export function failuresIn(log: string): FailuresInALog {
  let [commit, uncommitted]: [string | null, boolean] = [null, false];
  let counted: number | null = null;
  let named: readonly string[] = [];
  let isNaming = false;
  for (const { text } of bodyOf(log).lines) {
    const [, head, changes] = BEGINS.exec(text) ?? [];
    const [, count] = COUNT.exec(text) ?? [];
    const name: string | undefined = isNaming ? NAME.exec(text)?.[1] : undefined;
    if (head !== undefined) [commit, uncommitted] = [head === "none" ? null : head, changes !== "none" && Number(changes) > 0];
    if (count !== undefined || head !== undefined) [counted, named] = [count === undefined ? null : Number(count), []];
    if (name !== undefined) named = [...named, name];
    isNaming = name !== undefined || (counted !== null && text === NAMES);
  }
  return { commit, uncommitted, counted, names: [...new Set(named)] };
}
