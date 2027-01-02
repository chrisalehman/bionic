// Where programs lie that are found by their name. Nothing is started here.
import { accessSync, constants, statSync } from "node:fs";
import { isAbsolute, join } from "node:path";
import { childEnvironment } from "./environment.ts";
import { resolved } from "./paths.ts";

/** The places the path of an environment names, in their order. One that is no whole path is none: it would be looked for in whatever folder a program stands in. */
export const placesIn = (env: Readonly<Record<string, string>>): readonly string[] => (env["PATH"] ?? "").split(":").filter((place) => isAbsolute(place));
/** The places the principal's own programs are found in. */
export const placesOfPrograms = (): readonly string[] => placesIn(childEnvironment("system"));
/** The file a name leads to in the first of these places that has a program of it, every link followed. */
export const programIn = (places: readonly string[], name: string): string | null => places.map((place) => realOf(join(place, name))).find((one) => one !== null && canRun(one)) ?? null;
export const isProgramThere = (name: string): boolean => programIn(placesOfPrograms(), name) !== null;

/** Where a path leads, or null where the system would not say. */
export function realOf(path: string): string | null {
  const real = resolved(path);
  return real.ok ? real.value : null;
}
function canRun(file: string): boolean {
  try {
    accessSync(file, constants.X_OK);
    return statSync(file).isFile();
  } catch {
    return false;
  }
}
