// The breach kept for each test of the source. Under breach/<section>/ stands a small tree with something wrong, each of its files with
// .txt behind its name, so that neither the compiler nor the test runner takes it for the repository's own. In FAULTS, beside the tree,
// stands what the section says of it, a line to a fault. A section's rule is what <section>.ts gives out.
import { existsSync, readdirSync, readFileSync, statSync } from "node:fs";
import { join } from "node:path";
import { plant } from "./program.ts";

const SHAPE = import.meta.dir;
const PLANTED = ".txt";

/** What the sections share has tests of its own and is no section. */
const SHARED = ["breaches", "flow", "known"];
/** The sections, by the names of their files. */
export const sections = (): readonly string[] => readdirSync(SHAPE).filter((name) => name.endsWith(".test.ts")).map((name) => name.slice(0, -".test.ts".length)).filter((name) => !SHARED.includes(name)).sort();
/** Whether a section has a rule that can be held to any tree, and so to a planted one. */
export const hasRule = (section: string): boolean => existsSync(join(SHAPE, `${section}.ts`));
/** The sections a breach is kept for. */
export const kept = (): readonly string[] => readdirSync(join(SHAPE, "breach")).sort();

export interface Breach {
  readonly root: string;
  /** What its section says of it. */
  readonly faults: readonly string[];
}
export function breachOf(section: string): Breach {
  const folder = join(SHAPE, "breach", section);
  const files = readdirSync(folder, { recursive: true, encoding: "utf8" }).filter((name) => name.endsWith(PLANTED) && statSync(join(folder, name)).isFile());
  return {
    root: plant(Object.fromEntries(files.map((name) => [name.slice(0, -PLANTED.length), readFileSync(join(folder, name), "utf8")]))),
    faults: readFileSync(join(folder, "FAULTS"), "utf8").split("\n").filter((line) => line !== ""),
  };
}

/** What a section's rule says of a tree. */
export async function saidBy(section: string, root: string): Promise<readonly string[]> {
  const rule: { readonly faults: (root: string) => Promise<readonly string[]> } = await import(join(SHAPE, `${section}.ts`));
  return rule.faults(root);
}
