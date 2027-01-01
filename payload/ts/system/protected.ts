// Whether a path lies in a protected place: where a folder of the protected-store kind stands or would stand, whichever project it is
// of. It is told by where the path leads on the disk and not by its text, and where that cannot be told the answer says so.
import { basename, dirname, isAbsolute, join, resolve } from "node:path";
import { type Result, succeeded } from "../core/result.ts";
import { liesInProtectedStore, type NotOwned } from "./owned.ts";
import { holds, resolved, standing, type Unread } from "./paths.ts";
import { type Project, protectedPlacesOf } from "./store.ts";

/** What is to be done to a path, which is absolute and as it was named. */
export interface Change {
  /** A delete takes away what lies in a folder too, so it is asked also of a folder that holds a protected place. */
  readonly access: "write" | "delete";
  readonly path: string;
}

export type Lies =
  | { readonly lies: "inside" | "outside" }
  /** The path, or the place it would be held against, could not be read. Nobody may take it for outside. */
  | { readonly lies: "not-known"; readonly because: NotOwned | Unread };

export function whereLies({ access, path }: Change, project: Project): Lies {
  if (!isAbsolute(path)) return { lies: "not-known", because: { kind: "protected-store", path, why: "not-a-whole-path" } };
  const { inGit, inHome } = protectedPlacesOf(project);
  const answers = spotsOf(path).map((spot): Lies => (spot.ok ? spotLies(access, spot.value, [inGit, inHome]) : { lies: "not-known", because: spot.error }));
  return answers.find(({ lies }) => lies === "inside") ?? answers.find(({ lies }) => lies === "not-known") ?? { lies: "outside" };
}

/**
 * Every spot a path may mean. The disk reads a `..` behind a link from where the link leads, and a program that folds the path first
 * reads it from where the link stands. And a write goes through a link at the end, where a removal or a rename takes the link itself.
 */
function spotsOf(path: string): readonly Result<string, Unread>[] {
  return [path, resolve(path)].flatMap((one) => {
    const above = resolved(dirname(one));
    return [resolved(one), above.ok ? succeeded(join(above.value, basename(one))) : above];
  });
}

/** The same of one resolved spot, with the two places the project's own store may stand in. */
function spotLies(access: Change["access"], spot: string, own: readonly Result<{ readonly path: string }, NotOwned | Unread>[]): Lies {
  if (liesInProtectedStore(spot)) return { lies: "inside" };
  const takes = (place: string): boolean => access === "delete" && holds(spot, place);
  if (own.some((place) => place.ok && takes(place.value.path))) return { lies: "inside" };
  for (const place of own) {
    if (place.ok) continue;
    // What is wrong there may be mended, and the store then found with what was put in it before.
    const at = resolved(place.error.path);
    if (!at.ok || [place.error.path, at.value].some((one) => holds(one, spot)) || (takes(at.value) && isThere(at.value))) return { lies: "not-known", because: place.error };
  }
  return { lies: "outside" };
}

function isThere(path: string): boolean {
  const one = standing(path);
  return !one.ok || one.value !== null;
}
