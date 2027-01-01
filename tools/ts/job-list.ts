// The one reader of rules/jobs.tsv: each thing the shell is asked to do, and what does it in 3.0.0. The head of that file says what its columns hold.
import { join } from "node:path";
import { listed } from "../../payload/ts/formats/documents/settings.ts";
import { rowsOf } from "./record.ts";
import { ROOT } from "./sandbox.ts";

export interface Job {
  readonly id: string;
  /** Each way the shell is asked: the file, then its words. */
  readonly forms: readonly string[];
  readonly kind: string;
  /** What does the job: a tool by its group and its job, an event, or a caller. */
  readonly by: readonly string[];
  /** Each argument of the shell, with the arguments of the tool that take it: none where it is not carried. */
  readonly arguments: readonly { readonly from: string; readonly to: readonly string[] }[];
}
/** The parts of a cell of a table in rules/, where a `-` stands for none. */
export const partsIn = (cell: string, between: string): readonly string[] => (cell === "-" ? [] : listed(cell, between));
export const readJobs = (rows: readonly (readonly string[])[]): readonly Job[] =>
  rows.map(([id = "", shell = "", , kind = "", by = "", given = ""]) => ({
    id, forms: partsIn(shell, " · "), kind, by: partsIn(by, ", "),
    arguments: partsIn(given, "; ").map((pair) => {
      const [, from, to] = /^(.*) > (.*)$/.exec(pair) ?? [];
      if (from === undefined || to === undefined) throw new Error(`${id} of the job list has an argument that goes nowhere: ${pair}`);
      return { from, to: partsIn(to, ", ") };
    }),
  }));
export const JOB_LIST: readonly Job[] = readJobs(rowsOf(join(ROOT, "rules/jobs.tsv")));
