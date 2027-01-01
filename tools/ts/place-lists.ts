// The lists of the places where the shell refuses, asks or tells, as they stand in rules/shell-places. What a line says is told where the
// places are found, in shell-places.ts. This file loads no recording of the shell, so that a test that only needs the lists needs none.
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { MODULES } from "./modules.ts";
import { ROOT } from "./sandbox.ts";

/** The files of places: one a module, and one for the places that have none yet. */
export const LISTS = [...MODULES, "unplaced"] as const;
export type List = (typeof LISTS)[number];
/** The lines of each file. */
export type Lists = ReadonlyMap<List, readonly string[]>;

const FOLDER = join(ROOT, "rules/shell-places");

/** The file of a list. */
export const pathOf = (list: string): string => join(FOLDER, `${list}.tsv`);
export const readLists = (): Lists => new Map(LISTS.map((list) => [list, readFileSync(pathOf(list), "utf8").split("\n").filter((line) => line !== "")]));
