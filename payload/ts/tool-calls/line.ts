// What the table says of one tool, and the makers of its lines. A maker fixes what goes together: a tool that only reads is for anyone
// and records nothing, so nothing under the principal's name either.
import type { MayCall } from "../domain/permissions/types.ts";
import type { RunEntry } from "../formats/records/run-record.ts";
import type { Form } from "./arguments.ts";

/** The project's own commands that Claude types through the shell tool, exactly as a tool gives them. */
export const PROJECT_COMMANDS = ["task-test-run", "landing-check", "full-test-run", "release-check"] as const;
export type ProjectCommand = (typeof PROJECT_COMMANDS)[number];

/** The kinds of entry in a run's record that have a place for the principal's direction. */
export type DirectedKind = Extract<RunEntry["entry"], { readonly direction: object | null }>["kind"];

export interface Line {
  /** What it does. Claude reads it to choose the tool. */
  readonly says: string;
  /** Each way to call it. One that takes no argument has one empty form. */
  readonly forms: readonly Form[];
  readonly mayCall: MayCall;
  /** It changes nothing and adds no entry to any record. */
  readonly onlyReads: boolean;
  /** An entry of it can stand under the principal's name, so the principal is asked before it runs. */
  readonly carriesDirection: boolean;
  /** The kinds of entry it puts that direction into. None where the run's record has no place for it yet, or the direction is kept outside a run. */
  readonly directed: readonly DirectedKind[];
  /** Shown to Claude with its arguments from the start, and not by its name alone until Claude asks for them. */
  readonly atOnce: boolean;
  /** The commands whose exact words it gives. */
  readonly gives: readonly ProjectCommand[];
}
/** A line whose forms the compiler knows, for the type of what its handler is given. */
interface LineOf<Forms extends readonly Form[]> extends Line {
  readonly forms: Forms;
}

const PLAIN = { carriesDirection: false, directed: [], atOnce: false, gives: [] } as const;
export const reads = <const Forms extends readonly Form[]>(says: string, ...forms: Forms): LineOf<Forms> => ({ ...PLAIN, says, forms, mayCall: "anyone", onlyReads: true });
export const writes = <const Forms extends readonly Form[]>(mayCall: MayCall, says: string, ...forms: Forms): LineOf<Forms> => ({ ...PLAIN, says, forms, mayCall, onlyReads: false });
export const directs = <const Forms extends readonly Form[]>(mayCall: MayCall, directed: readonly DirectedKind[], says: string, ...forms: Forms): LineOf<Forms> => ({ ...writes(mayCall, says, ...forms), carriesDirection: true, directed });
export const atOnce = <L extends Line>(line: L): L => ({ ...line, atOnce: true });
export const gives = <L extends Line>(line: L, ...commands: readonly ProjectCommand[]): L => ({ ...line, gives: commands });
