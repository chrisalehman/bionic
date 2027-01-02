// What the tools on what the principal gives in advance do: a ruling on what no decision asks yet, a permission for one action on one
// thing, and a yes to an approval that is not reached. Each stands until it is withdrawn or the run is closed.
import { consult } from "../../core/consult.ts";
import { maskCommand } from "../../core/mask.ts";
import { failed, type Result, succeeded } from "../../core/result.ts";
import { endNumber } from "../../core/text/numbers.ts";
import { pathIn } from "../../core/text/paths.ts";
import type { Refusal } from "../../domain/declared.ts";
import { projectActions } from "../../domain/permissions/actions.ts";
import { permittedActionIsListed, permittedThingIsOne, standingWordIsThereToWithdraw, standingWordsAreOnOneLine } from "../../domain/permissions/standing.ts";
import { readPlan, soundOf } from "../../domain/plan/reader.ts";
import type { Plan } from "../../domain/plan/types.ts";
import type { RunState } from "../../domain/run/types.ts";
import { tasksWaitingFor, textOfTask } from "../../domain/steps/approvals.ts";
import type { Way } from "../../domain/steps/direction.ts";
import { runBegun } from "../../formats/claims/run-begun.ts";
import type { RunEntry } from "../../formats/records/run-record.ts";
import { localTime } from "../../system/clock.ts";
import { readAnyText } from "../../system/files.ts";
import { addAndRead } from "../added.ts";
import { askedBy } from "../asked.ts";
import { type Called, did, not, openedIn, type Said, type ToolAnswer } from "../caller.ts";
import { known } from "../checkout.ts";
import { askEarly } from "../early-approvals.ts";
import { failsOnUnread, valueAt } from "../kept.ts";
import { giveInAdvance } from "../numbered.ts";
import { type OpenRun, openRunOf, runAskedAbout } from "../runs.ts";

/** A call as it stands before the principal was asked about it. */
type CallToCome = Omit<Called, "asked" | "direction">;
/** What a tool found before it does anything, or what it answers where it may not do it. The event before the call asks for the same. */
type Judged<Found> = Result<Found, ToolAnswer>;
const isRefusal = (one: Said): one is Refusal => "rule" in one && one.says === "refuse";
const refusalsIn = (judged: Judged<unknown>): readonly Refusal[] => (judged.ok ? [] : judged.error.says.filter(isRefusal));
const judgedBy = <Found>(refused: readonly Said[], found: Found): Judged<Found> => (refused.length > 0 ? failed(not(...refused)) : succeeded(found));

function yesIn({ direction }: Called): Way<"permission-prompt"> {
  if (direction === null) throw new Error("something is to be recorded as given in advance and the principal was not asked");
  return direction;
}

// ---- a ruling

const OF_A_RULING = [standingWordsAreOnOneLine] as const;
interface Ruling {
  readonly text: string;
}
async function mayRule({ text }: Ruling, called: CallToCome): Promise<Judged<OpenRun>> {
  const own = await openRunOf(called);
  return own.ok ? judgedBy(consult(OF_A_RULING, { words: text }, openedIn(OF_A_RULING, called), "never"), own.value) : own;
}
export const refusalsOfRuling = async (given: Ruling, called: CallToCome): Promise<readonly Refusal[]> => refusalsIn(await mayRule(given, called));
export async function rule(given: Ruling, called: Called): Promise<ToolAnswer> {
  const own = await mayRule(given, called);
  if (!own.ok) return own.error;
  const direction = yesIn(called);
  const number = await giveInAdvance("ruling", (ruling) => ({ kind: "standing-ruling-given", ruling, words: given.text, direction }), own.value.run.run, called);
  return number.ok ? did({ message: "ruling-stands", facts: { number: number.value } }) : not({ message: "given-in-advance-not-recorded", facts: { what: "ruling", fault: number.error } });
}

// ---- a permission

const OF_A_PERMISSION = [standingWordsAreOnOneLine, permittedActionIsListed, permittedThingIsOne] as const;
interface Permission {
  readonly text: string;
  readonly action: string;
  readonly on: string;
}
async function mayPermit({ text, action, on }: Permission, called: CallToCome): Promise<Judged<{ readonly open: OpenRun; readonly object: string }>> {
  const own = await openRunOf(called);
  if (!own.ok) return own;
  const begun = await valueAt(runBegun, { run: own.value.run.run }, called.store, failsOnUnread);
  if (begun === null) throw new Error(`the run ${own.value.run.run} was taken away while it was read`);
  const { commands, faults } = askedBy(known(await readAnyText(pathIn(begun.project, ".bionic/config.yaml"))) ?? "");
  // A secret is covered before any rule sees the text, so the refusal that says it holds one does not show it.
  const object = maskCommand({ raw: on });
  const input = { words: text, text, action, on: object, own: projectActions(commands, faults) };
  return judgedBy(consult(OF_A_PERMISSION, input, openedIn(OF_A_PERMISSION, called), "never"), { open: own.value, object });
}
export const refusalsOfPermit = async (given: Permission, called: CallToCome): Promise<readonly Refusal[]> => refusalsIn(await mayPermit(given, called));
export async function permit(given: Permission, called: Called): Promise<ToolAnswer> {
  const may = await mayPermit(given, called);
  if (!may.ok) return may.error;
  const { open, object } = may.value;
  const [direction, { action, text: words }] = [yesIn(called), given];
  const number = await giveInAdvance("permission", (permission) => ({ kind: "standing-permission-given", permission, action, object, words, direction }), open.run.run, called);
  return number.ok ? did({ message: "permission-stands", facts: { number: number.value, action, on: object } }) : not({ message: "given-in-advance-not-recorded", facts: { what: "permission", fault: number.error } });
}

// ---- an approval before its time

export async function approveEarly(names: readonly string[], called: Called): Promise<ToolAnswer> {
  const own = await openRunOf(called);
  return own.ok ? askEarly(names, own.value, called) : own.error;
}

// ---- what stands, and how it ends

type Entry = RunEntry["entry"];
type At = Pick<RunState["permissions"][number], "at">;
/** One thing that stands by what the principal gave in advance, by the number it is known by. */
type Standing = At & { readonly number: number } & (
  | { readonly is: "ruling"; readonly entry: RunState["standingRulings"][number] }
  | { readonly is: "permission"; readonly entry: RunState["permissions"][number] }
  | { readonly is: "early-approval"; readonly entry: RunState["approvals"][number] }
);
/** All that stands on a run, in the order it was given in. */
function standingOn({ standingRulings, permissions, approvals }: RunState): readonly Standing[] {
  return [
    ...standingRulings.map((entry) => ({ is: "ruling", number: endNumber(entry.ruling), at: entry.at, entry } as const)),
    ...permissions.map((entry) => ({ is: "permission", number: endNumber(entry.permission), at: entry.at, entry } as const)),
    ...approvals.flatMap((entry) => (entry.early && entry.number !== null ? [{ is: "early-approval", number: endNumber(entry.number), at: entry.at, entry } as const] : [])),
  ].toSorted((a, b) => a.number - b.number);
}

const OF_AN_END = [standingWordIsThereToWithdraw] as const;
interface Ending {
  readonly number: number;
}
function mayEndIn({ number }: Ending, run: RunState, called: CallToCome): Judged<Standing> {
  const standing = standingOn(run);
  const refused = consult(OF_AN_END, { number, given: standing.map((one) => one.number) }, openedIn(OF_AN_END, called), "never");
  const one = standing.find((each) => each.number === number);
  if (one === undefined && refused.length === 0) throw new Error("nothing with this number stands and no rule refused it");
  return one === undefined ? failed(not(...refused)) : succeeded(one);
}
async function mayWithdraw(given: Ending, called: CallToCome): Promise<Judged<{ readonly open: OpenRun; readonly one: Standing }>> {
  const own = await openRunOf(called);
  if (!own.ok) return own;
  const one = mayEndIn(given, own.value.run, called);
  return one.ok ? succeeded({ open: own.value, one: one.value }) : one;
}
export const refusalsOfWithdrawal = async (given: Ending, called: CallToCome): Promise<readonly Refusal[]> => refusalsIn(await mayWithdraw(given, called));
function endOf(one: Standing, direction: Way<"permission-prompt">): Entry {
  switch (one.is) {
    case "ruling": return { kind: "standing-ruling-withdrawn", ruling: one.entry.ruling, direction };
    case "permission": return { kind: "standing-permission-withdrawn", permission: one.entry.permission, direction };
    case "early-approval": return { kind: "approval-withdrawn", of: one.entry.of, early: true, direction };
  }
}
export async function withdraw(given: Ending, called: Called): Promise<ToolAnswer> {
  const may = await mayWithdraw(given, called);
  if (!may.ok) return may.error;
  const { open, one } = may.value;
  const added = await addAndRead(open.run, endOf(one, yesIn(called)), called);
  if (!added.ok) return not({ message: "given-in-advance-not-recorded", facts: { what: "withdrawal", fault: added.error } });
  // Another call may have withdrawn it since the run was read, and then the rule refuses this one by the run as it stands now.
  const again = added.value.counts ? null : mayEndIn(given, added.value.run, called);
  return again?.ok === false ? again.error : did({ message: "given-in-advance-was-withdrawn", facts: { number: one.number, what: one.is } });
}

export async function list(called: Called): Promise<ToolAnswer> {
  const found = await runAskedAbout(called);
  if (!found.ok) return found.error;
  const { run, plan: document } = found.value;
  const plan = document === null ? null : soundOf(readPlan(document));
  const standing = standingOn(run);
  return did(...standing.length === 0 ? [{ message: "nothing-given-in-advance", facts: { run: run.run } } as const] : standing.map((one) => told(one, plan)));
}
function told({ number, at, ...one }: Standing, plan: Plan | null): Said {
  const { day, time } = localTime(at);
  const when = { number, given: `${day} ${time}` };
  switch (one.is) {
    case "ruling": return { message: "ruling-of-run", facts: { ...when, words: one.entry.words } };
    case "permission": return { message: "permission-of-run", facts: { ...when, action: one.entry.action, on: one.entry.object, words: one.entry.words ?? "" } };
    case "early-approval": {
      const { of, documents } = one.entry;
      const tasks = plan === null ? [] : tasksWaitingFor(of, plan).map((task) => ({ id: task.id, isCovered: documents.includes(textOfTask(task)) }));
      const which = (covered: boolean): readonly string[] => tasks.filter(({ isCovered }) => isCovered === covered).map(({ id }) => id);
      return { message: "early-approval-of-run", facts: { ...when, of, covered: which(true), notCovered: which(false) } };
    }
  }
}
