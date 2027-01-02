// A world that is made once for a test file and copied for each of its cases. To make one asks git many things, and to copy it asks nothing.
import { spawnSync } from "node:child_process";
import { mkdtempSync, readdirSync, readFileSync, realpathSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import type { World } from "../start/planted.ts";
import { quiet } from "./admission-record.ts";

const made = new Map<string, World>();
/** A copy of the world of this name, which is made where it was not yet. No case gets the one that was made, so none finds what another left. */
export function copiedWorld(name: string, make: () => World): World {
  const one = made.get(name) ?? make();
  made.set(name, one);
  return copyOf(one);
}
/** What is kept of a busy machine counts for half a minute, and the world may have been made long before, so each copy is laid quiet anew. */
export function copyOf(one: World): World {
  const [from, to] = [dirname(one.project), realpathSync(mkdtempSync(join(tmpdir(), "world-")))];
  const ran = spawnSync("/bin/cp", ["-Rpc", `${from}/.`, to], { encoding: "utf8" });
  if (ran.status !== 0) throw new Error(`the world was not copied: ${ran.stderr}`);
  renamed(to, { from, to });
  const moved = (path: string): string => path.replace(from, to);
  const copy = { project: moved(one.project), git: moved(one.git), claudeHome: moved(one.claudeHome) };
  quiet(copy);
  return copy;
}

/** git names the folders of its worktrees, and bionic's records those of the run, by their whole paths. What git keeps of files and commits names none. */
function renamed(folder: string, place: { readonly from: string; readonly to: string }): void {
  for (const one of readdirSync(folder, { withFileTypes: true })) {
    const path = join(folder, one.name);
    if (one.isDirectory()) { if (one.name !== "objects") renamed(path, place); } else if (one.isFile() && one.name !== "index") {
      const text = readFileSync(path, "utf8");
      if (text.includes(place.from)) writeFileSync(path, text.replaceAll(place.from, place.to));
    }
  }
}
