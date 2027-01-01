// How many lines a plan says its tasks add and remove: in the program, in its tests and in the tools its makers use.

/** What of the repository a task states lines of, with what stands before `adds:` and `removes:` for it. */
const STATED_AS = { code: "", tests: "tests-", tools: "tools-" } as const;
export type Measured = keyof typeof STATED_AS;
export const MEASURED: readonly Measured[] = ["code", "tests", "tools"];

/** The first figure a task gives for one mark. A person may write commas among its digits. */
function figureAt(mark: string, does: string): number | null {
  const [, digits] = new RegExp(`(?:^|\\s)${mark}:\\s*([0-9][0-9,]*)`).exec(does) ?? [];
  return digits === undefined ? null : Number(digits.replaceAll(",", ""));
}

export interface Growth {
  /** Whether any task states lines of it, a 0 too. */
  readonly isStated: boolean;
  /** What is added less what is removed. */
  readonly net: number;
}
/** What the tasks state together, from the words of each. */
export function growthOf(measured: Measured, tasks: readonly string[]): Growth {
  const figures = (mark: string): readonly number[] => tasks.flatMap((does) => figureAt(`${STATED_AS[measured]}${mark}`, does) ?? []);
  const [added, removed] = [figures("adds"), figures("removes")];
  const sum = (all: readonly number[]): number => all.reduce((total, one) => total + one, 0);
  return { isStated: added.length + removed.length > 0, net: sum(added) - sum(removed) };
}
