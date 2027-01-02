// What the table says of one tool, and the makers of its lines. A maker fixes what goes together: a tool that only reads is for anyone
// and records nothing, so nothing under the principal's name either.
import type { MayCall } from "../domain/permissions/types.ts";
import type { RunEntry } from "../formats/records/run-record.ts";
import type { Arguments, Form } from "./arguments.ts";

/** The project's own commands that Claude types through the shell tool, exactly as a tool gives them. */
export const PROJECT_COMMANDS = ["task-test-run", "landing-check", "full-test-run", "release-check"] as const;
export type ProjectCommand = (typeof PROJECT_COMMANDS)[number];

/** The kinds of entry in a run's record that have a place for the principal's direction. */
export type DirectedKind = Extract<RunEntry["entry"], { readonly direction: object | null }>["kind"];

/**
 * The calls of a tool that put something under the principal's name, or change the machine on their word. Where not every one does, it is
 * told by one argument: a call with one of these, or a call without this one.
 */
export type DirectingCalls = "none" | "each" | { readonly with: readonly string[] } | { readonly without: string };

export interface Line {
  /** What it does. Claude reads it to choose the tool. */
  readonly says: string;
  /** Each way to call it. One that takes no argument has one empty form. */
  readonly forms: readonly Form[];
  readonly mayCall: MayCall;
  /** It changes nothing and adds no entry to any record. */
  readonly onlyReads: boolean;
  /** The principal is asked before each of these and before no other. */
  readonly directs: DirectingCalls;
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

/** The names of a line's arguments, over all its forms. */
type ArgumentOf<L extends Line> = L["forms"][number] extends infer One ? (One extends Form ? keyof One & string : never) : never;

const PLAIN = { directs: "none", directed: [], atOnce: false, gives: [] } as const;
export const reads = <const Forms extends readonly Form[]>(says: string, ...forms: Forms): LineOf<Forms> => ({ ...PLAIN, says, forms, mayCall: "anyone", onlyReads: true });
export const writes = <const Forms extends readonly Form[]>(mayCall: MayCall, says: string, ...forms: Forms): LineOf<Forms> => ({ ...PLAIN, says, forms, mayCall, onlyReads: false });
export const directs = <const Forms extends readonly Form[]>(mayCall: MayCall, directed: readonly DirectedKind[], says: string, ...forms: Forms): LineOf<Forms> => ({ ...writes(mayCall, says, ...forms), directs: "each", directed });
/** Where only a call with one of these arguments directs. A call of any other form, or without them, puts nothing under the principal's name. */
export const onlyWith = <L extends Line>(line: L, ...these: readonly ArgumentOf<L>[]): L => ({ ...line, directs: { with: these } });
/** Where every call directs but one with this argument. */
export const unlessWith = <L extends Line>(line: L, name: ArgumentOf<L>): L => ({ ...line, directs: { without: name } });
export const atOnce = <L extends Line>(line: L): L => ({ ...line, atOnce: true });
export const gives = <L extends Line>(line: L, ...commands: readonly ProjectCommand[]): L => ({ ...line, gives: commands });

/** Whether any call of the tool can direct. */
export const canDirect = ({ directs: calls }: Line): boolean => calls !== "none";
/** Whether this call does. The arguments are read ones, in which null stands for one that was left out. */
export function isDirecting({ directs: calls }: Line, given: Arguments): boolean {
  const has = (name: string): boolean => (given[name] ?? null) !== null;
  if (typeof calls === "string") return calls === "each";
  return "with" in calls ? calls.with.some(has) : !has(calls.without);
}
