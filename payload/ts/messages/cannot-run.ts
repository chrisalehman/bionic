// What bionic says where it cannot run at all: for each cause one sentence, with what mends it. Any other file of the program may be the
// one that does not load, so this one imports only what makes a wording, and its words stand in no table that other files fill.
import { type Wording, wording } from "./wording.ts";

export type CannotRun =
  | { readonly why: "old-bun"; readonly found: string; readonly oldest: string }
  /** `found` is null where Claude Code gave no version that can be read. */
  | { readonly why: "old-claude-code"; readonly found: string | null; readonly oldest: string }
  /** `place` is the file, with its line, where the fault does not name it itself. */
  | { readonly why: "not-loaded"; readonly fault: string; readonly place: string | null };

function cause(one: CannotRun): string {
  switch (one.why) {
    case "old-bun":
      return `this is Bun ${one.found} and it needs ${one.oldest} or later: ask the user to update Bun and then to start Claude Code again.`;
    case "old-claude-code":
      return `${one.found === null ? "Claude Code did not say which version it is" : `this is Claude Code ${one.found}`} and it needs ${one.oldest} or later: ask the user to update Claude Code and then to start it again.`;
    case "not-loaded":
      return `a file of it does not load (${oneLine(one.fault)}${one.place === null ? "" : `, at ${one.place}`}): ask the user to install the plugin again and then to start Claude Code again.`;
  }
}
const oneLine = (text: string): string => text.trim().replace(/\s+/g, " ");

export const wordingOfCannotRun = (one: CannotRun): Wording => wording(`bionic cannot run, because ${cause(one)}`);
