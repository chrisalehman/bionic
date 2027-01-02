// What Claude Code itself says of its processes: for each it keeps one file in its own folder, named by the process's id, which holds the
// session it works on. A session that is continued is told there from its first moment, before any event of it comes. Of a file the
// session and the moment the process began are read and nothing else, and no other file of that folder is opened: keys lie beside them.
// The form is Claude Code's own and may change. A file that is not as it is known here tells nothing, and never that no session is open.
import { lstat, readdir } from "node:fs/promises";
import { join } from "node:path";
import { failed, type Result, succeeded } from "../core/result.ts";
import type { Timestamp } from "../core/time.ts";
import { readText } from "./files.ts";
import { type Unread, whereThere } from "./paths.ts";
import { startOf } from "./processes.ts";

export interface HarnessProcess {
  readonly pid: number;
  /** Null where its file does not tell. The id may be another process's by now, which the moment it began says. */
  readonly works: { readonly session: string; readonly startedAt: Timestamp } | null;
}

/** Every process Claude Code keeps a file of, those that have ended among them. Where the folder is not there it is not known which there are. */
export async function harnessProcesses(claudeHome: string): Promise<Result<readonly HarnessProcess[], Unread>> {
  const folder = join(claudeHome, "sessions");
  const names = await whereThere(folder, (at) => readdir(at));
  if (!names.ok) return names;
  if (names.value === null) return failed({ path: folder, code: "ENOENT" });
  const files = names.value.flatMap((name) => {
    const pid = /^([1-9]\d*)\.json$/.exec(name)?.[1];
    return pid === undefined ? [] : [processIn(join(folder, name), Number(pid))];
  });
  return succeeded((await Promise.all(files)).filter((one) => one !== null));
}

/** Null where the file went meanwhile, as it does when its process ends. */
async function processIn(path: string, pid: number): Promise<HarnessProcess | null> {
  const there = await whereThere(path, (at) => lstat(at));
  if (there.ok && there.value === null) return null;
  // A pipe in the place of a file would be waited for.
  if (!there.ok || there.value?.isFile() !== true) return { pid, works: null };
  const text = await readText(path);
  if (text.ok && text.value === null) return null;
  return { pid, works: text.ok && text.value !== null ? worksOn(text.value) : null };
}

function worksOn(text: string): HarnessProcess["works"] {
  try {
    const told = JSON.parse(text) as { readonly sessionId?: unknown; readonly procStart?: unknown } | null;
    const [session, startedAt] = [told?.sessionId, startOf(String(told?.procStart))];
    return typeof session === "string" && startedAt !== null ? { session, startedAt } : null;
  } catch {
    return null;
  }
}
