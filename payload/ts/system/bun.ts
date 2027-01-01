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
 * The version of the Bun that runs the program, or that it is too old. The versions are compared by the language and not by Bun's
 * own comparison, which a Bun old enough to be refused may not have.
 */
export function checkBun(found: string = Bun.version): Result<string, OldBun> {
  return found.localeCompare(OLDEST_BUN, "en", { numeric: true }) >= 0 ? succeeded(found) : failed({ found, oldest: OLDEST_BUN });
}

/**
 * The columns a text takes on a terminal, where a letter or a mark may take two or none. Bun carries Unicode's own table of them, and
 * the language has none. What lays out a report is handed this function, since only the folders above this one may import it.
 */
export const columnsOf = (text: string): number => Bun.stringWidth(text);
