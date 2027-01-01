// What a session may write and delete without the principal being asked, and which files an action it asks a permission for would touch.
import type { Requested } from "../../core/calls.ts";
import { maskCommand } from "../../core/mask.ts";
import { climbs, isRooted, isUnder, pathIn } from "../../core/text/paths.ts";
import type { FileAccess, FileDoubt, FilesTouched } from "../shell-command/types.ts";
import type { Grant } from "./types.ts";

// ---- the grant

/** Who asks, as far as the grant goes by it. An agent with a worktree writes there; any other agent writes the one file of its report. */
export type Asker =
  | { readonly is: "orchestrator" }
  /** The main thread of a session that directs no open run. */
  | { readonly is: "session" }
  | { readonly is: "writing-agent"; readonly worktree: string }
  /** The report is the file its brief names. Null where it names none, or a folder. */
  | { readonly is: "read-only-agent"; readonly report: string | null };

/** The places a grant is made of. Each is where it really lies, and one that was not found is left out: a grant only ever narrows by it. */
export interface GrantPlaces {
  /** The folders for passing files, of Claude Code's and of bionic's own. The first is the one an asker is told to write in. */
  readonly scratch: readonly string[];
  /** The record folder of the session's open run. Null where it has none. */
  readonly record: string | null;
  /** What else of the run is its orchestrator's: its checkout, its worktrees, and its plan with the documents the plan names. */
  readonly run: readonly string[];
}

/** What may be a place of a grant: a whole path that does not go up, and not all there is. */
const placesIn = (paths: readonly (string | null)[]): readonly string[] =>
  [...new Set(paths.flatMap((path) => (path !== null && isRooted(path) && !climbs(path) ? [pathIn("/", path)] : [])))].filter((path) => path !== "/");

/** An agent adds to the run's record and takes nothing out of it, since others' work lies there too. */
export function grantOf(asker: Asker, { scratch, record, run }: GrantPlaces): Grant {
  const passing = placesIn(scratch);
  switch (asker.is) {
    case "session": return { write: passing, delete: passing };
    case "orchestrator": {
      const all = placesIn([...scratch, ...run, record]);
      return { write: all, delete: all };
    }
    case "writing-agent": {
      const own = placesIn([...scratch, asker.worktree]);
      return { write: placesIn([...own, record]), delete: own };
    }
    case "read-only-agent": {
      const around = placesIn([...scratch, record]);
      const report = placesIn([asker.report]).filter((file) => around.some((folder) => isUnder(folder, file)));
      return { write: [...passing, ...report], delete: passing };
    }
  }
}

// ---- the files of a request

/** A part of an action of which nobody can say what it writes or deletes. */
export interface NotKnown {
  readonly why: FileDoubt["why"] | "no-command" | "command-too-long" | "too-many-files" | "no-file" | "tool-not-known";
  /** The words of it, or the name of the tool. */
  readonly part: string;
}
export interface RequestedFiles {
  readonly accesses: readonly FileAccess[];
  readonly notKnown: readonly NotKnown[];
}

/** In characters. A longer command is not read, for the answer would come too late to count. */
const LONGEST_COMMAND = 65_536;
/** To find where each really lies takes the disk a while, and the answer has a time limit. */
const MOST_FILES = 200;
/** How much of a command an answer shows. */
const SHOWN = 200;
const shownPart = (words: string): string => maskCommand({ raw: words }).slice(0, SHOWN);

const unknown = (why: NotKnown["why"], part = ""): RequestedFiles => ({ accesses: [], notKnown: [{ why, part }] });
const ofOne = (access: FileAccess["access"], path: string): RequestedFiles => (path === "" ? unknown("no-file") : { accesses: [{ access, path, whole: false }], notKnown: [] });
/**
 * The files an action would touch, as it names them, and what nobody can say of it. `files` are those its command names, and null where
 * it is no command or nobody read it: one that is too long need not be read.
 */
export function requestedFiles(request: Requested, files: FilesTouched | null): RequestedFiles {
  switch (request.of) {
    case "other": return unknown("tool-not-known", request.tool);
    case "bionic-tool": return unknown("tool-not-known", request.call.tool);
    case "question": return unknown("tool-not-known", request.of);
    case "file-read": return ofOne("read", request.path);
    case "call": {
      const { call } = request;
      if (call.kind === "file-write") return ofOne("write", call.path);
      if (call.kind !== "shell-command") return unknown("tool-not-known", call.kind);
      const { command: { raw } } = call;
      if (raw === "") return unknown("no-command");
      if (raw.length > LONGEST_COMMAND) return unknown("command-too-long", shownPart(raw.slice(0, SHOWN)));
      if (files === null) return unknown("not-understood", shownPart(raw));
      const { accesses, doubts } = files;
      if (accesses.length + doubts.length > MOST_FILES) return unknown("too-many-files", shownPart(raw));
      return { accesses, notKnown: doubts.map(({ why, from, to }) => ({ why, part: shownPart(raw.slice(from, to)) })) };
    }
  }
}
