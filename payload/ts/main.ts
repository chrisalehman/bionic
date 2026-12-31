// The entry: `bionic <script it stands in for> <the path that was run, its $0> <its bash, major.minor> <its parent, $PPID> [argument …]`.
import { CRASH, rcOf, settle } from "./kit/codes.ts";
import { endProcess, programWords, thisShell } from "./kit/out.ts";
import { PART, partOf } from "./kit/proc.ts";
import type { Door, Shell, Voice } from "./shapes.ts";

/** Every script this program stands in for, by its path in the plugin. */
const DOORS: ReadonlyMap<string, Door<Shell>> = new Map();

/** The functions the shell ran in the background, `f … &`: the program starts itself again for one, by its name here. */
const PARTS: ReadonlyMap<string, Door<Shell>> = new Map();

/** Runs the script the first word names and gives its exit code. */
export async function enter<S extends Shell>(doors: ReadonlyMap<string, Door<S>>, words: readonly string[], st: S & Voice): Promise<number> {
  const [name = "", self = "", version = "", parent = "", ...args] = words;
  const door = doors.get(name);
  if (door === undefined) {
    st.err(`bionic: no script is named '${name}'\n`);
    return CRASH;
  }
  const [, major, minor] = /^(\d+)\.(\d+)$/.exec(version) ?? [];
  if (major === undefined || minor === undefined) {
    st.err(`bionic: '${name}' was started with no version of bash but '${version}'\n`);
    return CRASH;
  }
  if (!/^\d+$/.test(parent)) {
    st.err(`bionic: '${name}' was started with no parent's number but '${parent}'\n`);
    return CRASH;
  }
  st.bash = { major: Number(major), minor: Number(minor) };
  st.ppid = Number(parent);
  try {
    return (await settle(st, async () => {
      const said = await door(st, self, args);
      if (typeof said === "string") st.out(said);
      else if (typeof said === "object") st.out(said.out);
      return rcOf(said);
    })) & 255;
  } catch (error) {
    st.err(`bionic: ${error instanceof Error ? `${error.message}\n${error.stack ?? ""}` : String(error)}\n`);
    return CRASH;
  }
}

if (import.meta.main) {
  const words = programWords();
  const st = thisShell();
  void (words[0] === PART ? enter(PARTS, words.slice(1), partOf(st)) : enter(DOORS, words, st)).then(endProcess);
}
