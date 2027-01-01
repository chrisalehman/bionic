// The source as text, for the tests that read it.
import { readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { ROOT } from "../../tools/ts/sandbox.ts";

/** Every TypeScript file under the folders, by its path in the repository. */
export function sources(...folders: readonly string[]): Map<string, string> {
  const found = new Map<string, string>();
  for (const folder of folders) {
    for (const name of readdirSync(join(ROOT, folder), { recursive: true, encoding: "utf8" })) {
      if (name.endsWith(".ts")) found.set(`${folder}/${name}`, readFileSync(join(ROOT, folder, name), "utf8"));
    }
  }
  return found;
}

/** The code of a file without its comments, which may speak of what the code may not do. */
export const code = (whole: string): string => whole.split("\n").filter((line) => !/^\s*(\/\/|\/\*|\*)/.test(line)).join("\n");

/** What is wrong with a file whose calls `fileCalls` cannot read. */
export const UNREAD = "reaches the file calls in a way this test cannot read";
/**
 * What a file's code takes of the system's calls for files, each as the import has it, by their names from "node:fs" and
 * "node:fs/promises", and whether it reaches them in no other way, which no list of names could hold. An import inside a text is
 * read too, where it begins the text or follows a line feed: a test may plant a file by it.
 */
export function fileCalls(text: string): { readonly names: readonly string[]; readonly readable: boolean } {
  const imports = [...text.matchAll(/(?:\b|\\n)import \{([^}]*)\} from "node:fs(?:\/promises)?";/g)];
  return {
    names: imports.flatMap((one) => (one[1] ?? "").split(",")).map((one) => one.trim()).filter((one) => one !== ""),
    readable: [...text.matchAll(/["'`](?:node:)?fs(?:\/\w+)?["'`]/g)].length === imports.length,
  };
}
