// The text of a command that somebody types. This alone writes one from values, so each value is one word of it and is never read as more.
import { shellWord } from "./shell-word.ts";

/** Each command by its words. Every one is started only where those before it ended well, so the line ends well only where all of them did. */
export const typedIn = ([words = [], ...more]: readonly (readonly string[])[]): string =>
  (more.length === 0 ? words.map(shellWord).join(" ") : `${typedIn([words])} && ${typedIn(more)}`);
