// The one file that names what only Bun has. Anything more stands here with its reason, so that another runtime changes this file
// alone.
import { failed, type Result, succeeded } from "../core/result.ts";

/** The program is tried on this version and on none before it. */
export const OLDEST_BUN = "1.5.0";

export interface OldBun {
  readonly found: string;
  readonly oldest: string;
}

/**
 * Whether a version is this one or a later one. They are compared by the language and not by Bun's own comparison, which a Bun old
 * enough to be refused may not have.
 */
export const isAtLeast = (found: string, oldest: string): boolean => found.localeCompare(oldest, "en", { numeric: true }) >= 0;

/** The version of the Bun that runs the program, or that it is too old. */
export function checkBun(found: string = Bun.version): Result<string, OldBun> {
  return isAtLeast(found, OLDEST_BUN) ? succeeded(found) : failed({ found, oldest: OLDEST_BUN });
}

export interface Unloaded {
  readonly fault: string;
  /** The file and the line, and null where the fault's own words name the file. */
  readonly place: string | null;
}

/** Why a file of the program did not load, by what its import threw. Bun has a form of its own for a file it cannot read as a program. */
export function unloaded(thrown: unknown): Unloaded {
  if (thrown instanceof AggregateError) {
    const [first]: readonly unknown[] = thrown.errors;
    if (first !== undefined) return unloaded(first);
  }
  if (thrown instanceof BuildMessage) return { fault: thrown.message, place: thrown.position === null ? null : `${thrown.position.file}:${thrown.position.line}` };
  if (!(thrown instanceof Error)) return { fault: String(thrown), place: null };
  return { fault: thrown.message, place: /^\s*at (?:.*\()?(\/.+:\d+):\d+\)?$/m.exec(thrown.stack ?? "")?.[1] ?? null };
}

/**
 * The columns a text takes on a terminal, where a letter or a mark may take two or none. Bun carries Unicode's own table of them, and
 * the language has none. What lays out a report is handed this function, since only the folders above this one may import it.
 */
export const columnsOf = (text: string): number => Bun.stringWidth(text);
