// What ships takes its code from nowhere but the language, the standard modules and its own files: a package would have to be fetched,
// and whoever can publish it would run in the core. That the flags of the plugin's declaration forbid a fetch is held by § DECLARATION
// of tests/start/needs.test.ts, and which file may name a module of Bun's own by § RUNTIME.
import { isBuiltin } from "node:module";
import { reading, shown } from "./program.ts";
import { isBunsModule } from "./runtime.ts";

/** A standard module goes by its whole name: without `node:` in front, a package can have the same. */
const isStandard = (from: string): boolean => from.startsWith("node:") && isBuiltin(from);
/** A path from the file itself. One from the root of the disk names a file of this machine. */
const isOwn = (from: string): boolean => /^\.\.?\//.test(from);

export const faults = (root: string): Promise<readonly string[]> => reading(root, ({ program }) => program.flatMap((source) => source.imports.flatMap(({ node, from }) => {
  if (from === null) return [shown(source, node, "an import that does not say here what it takes")];
  return isOwn(from) || isStandard(from) || isBunsModule(from) ? [] : [shown(source, node, "an import of what is neither a standard module nor a file of the program")];
})));
