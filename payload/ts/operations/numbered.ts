// The numbers a run gives its own things, such as its instructions. A number names one thing for good, and two sessions may give the next
// one at the same moment: so none is read and then added. The entry is added under the next number, and its place in the record says
// whether the number is its own. Where an earlier entry has it, the thing is added again under the one after.
import { type Id, parseId, type RunName, type ToolCallId } from "../core/ids.ts";
import { numberAfter } from "../core/numbers.ts";
import { failed, type Result, succeeded } from "../core/result.ts";
import { digestOfValue } from "../core/text/digest.ts";
import { endNumber } from "../core/text/numbers.ts";
import { notKept } from "../formats/change.ts";
import { type RunEntry, runRecord } from "../formats/records/run-record.ts";
import type { Called } from "./caller.ts";
import { failsOnUnread, recordAt, tried } from "./kept.ts";
import { addToRun } from "./runs.ts";

type Entry = RunEntry["entry"];

/** One kind of thing a run numbers. */
export interface Numbered<Kind extends string> {
  readonly kind: Kind;
  /** What its names begin with, before the number. */
  readonly letter: string;
  /** The number of the one after all of these. */
  readonly next: (used: readonly Id<Kind>[]) => number;
  /** The name an entry gives to a thing of this kind. Null for an entry that names none, or one that has its name already. */
  readonly named: (entry: Entry) => Id<Kind> | null;
  /** The entry of the thing under this name. */
  readonly entry: (name: Id<Kind>) => Entry;
  /** Names that are given away outside the run's record. */
  readonly elsewhere?: readonly Id<Kind>[];
}
function nameOf<Kind extends string>({ kind, letter }: Pick<Numbered<Kind>, "kind" | "letter">, number: number): Id<Kind> {
  const name = parseId(kind, `${letter}${String(number)}`);
  if (!name.ok) throw new Error(`${letter}${String(number)} is no name for one ${kind}`);
  return name.value;
}
/** What an entry is added by: a call of a tool, or the event of a prompt, which has none. */
export interface Adding extends Pick<Called, "clock" | "store" | "over"> {
  readonly call: ToolCallId | null;
  readonly caller: Pick<Called["caller"], "session">;
}
/** Whether an entry of the record is the one that was added so. What a prompt adds has no call, and is known by what it says. */
export const isOurs = (entry: Entry, call: ToolCallId | null) => (one: RunEntry): boolean => one.call === call && digestOfValue(one.entry) === digestOfValue(entry);

/** Adds a thing to the run's record under a number of its own, and gives its name, or why it has none. Nothing is added to a record that cannot be read. */
export async function addNumbered<Kind extends string>(of: Numbered<Kind>, run: RunName, { call, caller: { session }, ...working }: Adding): Promise<Result<Id<Kind>, string>> {
  const entries = (): Promise<Result<readonly RunEntry[], string>> => tried(recordAt(runRecord, { run }, working.store, failsOnUnread));
  let found = await entries();
  while (found.ok) {
    const name = nameOf(of, of.next([...of.elsewhere ?? [], ...found.value.flatMap((one) => of.named(one.entry) ?? [])]));
    const entry = of.entry(name);
    const fault = notKept(await addToRun(run, session, entry, working, call));
    if (fault !== null) return failed(fault);
    found = await entries();
    const first = found.ok ? found.value.find((one) => of.named(one.entry) === name) : undefined;
    if (first !== undefined && isOurs(entry, call)(first)) return succeeded(name);
  }
  return failed(found.error);
}

type Given = Extract<Entry, { readonly kind: "instruction-given" }>;
/** What the principal gives in advance. */
export type InAdvance = "ruling" | "permission" | "early-approval";
function givenInAdvance(entry: Entry): Id<InAdvance> | null {
  switch (entry.kind) {
    case "standing-ruling-given": return entry.ruling;
    case "standing-permission-given": return entry.permission;
    case "approval-given": return entry.number;
    default: return null;
  }
}
/** Gives one thing in advance. Whatever it is its number is of one row, so that the principal and the agent can name it by the number alone. */
export async function giveInAdvance<const Kind extends InAdvance>(kind: Kind, entry: (number: Id<Kind>) => Entry, run: RunName, by: Adding): Promise<Result<number, string>> {
  const letter = "standing-";
  const added = await addNumbered<InAdvance>({ kind, letter, next: (used) => numberAfter(letter, used), named: givenInAdvance, entry: (number) => entry(nameOf({ kind, letter }, endNumber(number))) }, run, by);
  return added.ok ? succeeded(endNumber(added.value)) : added;
}

/** Gives an instruction, to one agent or to several, and says by which number it is known. */
export const giveInstruction = (given: Omit<Given, "kind" | "instruction">, run: RunName, by: Adding): Promise<Result<Id<"instruction">, string>> => addNumbered({
  kind: "instruction",
  letter: "I",
  next: (used) => numberAfter("I", used),
  named: (entry) => (entry.kind === "instruction-given" ? entry.instruction : null),
  entry: (instruction) => ({ kind: "instruction-given", instruction, ...given }),
}, run, by);
