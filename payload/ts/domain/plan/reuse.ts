// What was searched for before something new is built. A task's section says it in the plan, and the brief of its agent says it again, so
// both are held to one form and by one list of kinds.
import type { TaskKind } from "./types.ts";

/** The kinds that build a part of the program, which may stand already. */
const BUILDS: ReadonlySet<TaskKind> = new Set<TaskKind>(["build", "test", "correction"]);
export const buildsAPart = (kind: TaskKind): boolean => BUILDS.has(kind);

/** Each part of it holds a letter or a digit, of any script. */
const SEARCHED = /^searched '.*[\p{L}\p{Nd}].*' in .*[\p{L}\p{Nd}].* · (?:reused|none fits:) (.*[\p{L}\p{Nd}].*)$/u;
const NOT_FILLED_IN = /<(?:pattern|paths|site|why)>/;
/** Whether words say what was searched for, where, and what came of it. The form's own placeholders say nothing. */
export function saysWhatWasReused(words: string): boolean {
  const [, outcome] = NOT_FILLED_IN.test(words) ? [] : SEARCHED.exec(words) ?? [];
  return outcome !== undefined && !/^none\.?$/.test(outcome);
}
