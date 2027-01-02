// The rules on what has happened in a run, which run a session works on, and what stands on the run by the principal's direction.
import { isSameProcess, parseId, type ProcessIdentity, type RunName, type SessionId } from "../../core/ids.ts";
import type { Result } from "../../core/result.ts";
import { asks, chooses, refuses, tells } from "../../core/rule.ts";
import { isBlank } from "../../core/text/blanks.ts";
import type { Digest } from "../../core/text/digest.ts";
import { byBytes } from "../../core/text/order.ts";
import { folderOf, nameIn } from "../../core/text/paths.ts";
import type { RunEntry } from "../../formats/records/run-record.ts";
import { PLAN_ENDING } from "../plan/documents.ts";
import type { Step } from "../plan/types.ts";
import { openRunsOf, openRunsTold, type OwnRun, ownRunTold, runOfCall, runOfReading } from "./session.ts";
import type { DirectedRun, EntryOf, GivenApproval, Halt, Instruction, RunOfCall } from "./types.ts";

// ---- what an open run rests on

/** How the two files an open run rests on were read. A run that has begun has both, so one that is absent was lost or moved. */
export interface ReadingOfRun {
  readonly run: RunName;
  readonly record: "read" | "absent" | "not-read";
  readonly plan: "read" | "absent" | "not-read";
}
type ReadingFacts = { readonly run: string; readonly record: ReadingOfRun["record"]; readonly plan: ReadingOfRun["plan"] };

export const runCanBeRead = refuses({
  name: "run-can-be-read",
  decides: "What rests on a run waits until its record and its plan can be read: a run that cannot be read is neither closed nor gone.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: ({ run, record, plan }: ReadingOfRun): ReadingFacts | null => (record === "read" && plan === "read" ? null : { run, record, plan }),
});

export const manualActionSaysWhy = refuses({
  name: "manual-action-says-why",
  decides: "Something done outside bionic's tools is recorded with what was done and why it was done so.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: ({ action, reason }: { readonly action: string; readonly reason: string }): { readonly missing: "action" | "reason"; readonly action: string } | null => {
    if (isBlank(action)) return { missing: "action", action };
    // A lone hyphen stands for no reason in the lists of bionic, so it is none here.
    return isBlank(reason) || reason === "-" ? { missing: "reason", action } : null;
  },
});

/** An approval and the digests of the documents that bionic holds a copy of. */
export interface ApprovedText {
  readonly run: RunName;
  readonly approval: GivenApproval;
  readonly kept: ReadonlySet<Digest>;
}

export const approvedTextIsKept = refuses({
  name: "approved-text-is-kept",
  decides: "A limit is read from the text the principal approved, and where no copy of that text is kept it is read from nothing else.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: ({ run, approval, kept }: ApprovedText): { readonly run: string; readonly approved: string; readonly missing: readonly string[] } | null => {
    const missing = approval.documents.filter((document) => !kept.has(document));
    return missing.length === 0 ? null : { run, approved: approval.of, missing };
  },
});

// ---- which run a call belongs to

export const runOfACall = chooses({
  name: "run-of-a-call",
  decides: "A call of a session's main thread belongs to the run that names the session as its orchestrator, and an agent's call to the run of the entry the agent is joined to, or where it is joined to none to its session's.",
  appliesTo: "tool",
  decide: runOfCall,
});

export const runOfAReading = chooses({
  name: "run-of-a-reading",
  decides: "A tool that only reads is about the run it is given, else about the caller's own, else about the project's one open run; where the project has several it lists them.",
  appliesTo: "tool",
  decide: runOfReading,
});

/** A call with the run it was found to belong to, and the runs of the project. */
export interface CallOnRun {
  readonly of: RunOfCall;
  readonly runs: readonly DirectedRun[];
}
type NoOpenRun = { readonly why: "none" | "closed" | "several"; readonly runs: readonly string[] };
export const callHasAnOpenRun = refuses({
  name: "call-has-an-open-run",
  decides: "What is done for a run is done only for the one open run the call belongs to.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: ({ of, runs }: CallOnRun): NoOpenRun | null => {
    if (of.found === "none") return { why: "none", runs: [] };
    if (of.found === "several") return { why: "several", runs: of.runs };
    const own = runs.find(({ run }) => run === of.run);
    if (own === undefined) return { why: "none", runs: [of.run] };
    return own.closed === null ? null : { why: "closed", runs: [of.run] };
  },
});

// ---- which session directs a run

/** A run that is to begin or to be resumed in a session, and the runs of the project. */
export interface TakingUp {
  readonly session: SessionId;
  readonly asked: RunName;
  readonly runs: readonly DirectedRun[];
}
export const sessionDirectsOneOpenRun = refuses({
  name: "session-directs-one-open-run",
  decides: "A session directs one open run at most, so none begins and none is resumed in a session that directs another.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: ({ session, asked, runs }: TakingUp): { readonly asked: string; readonly open: readonly string[] } | null => {
    const open = openRunsOf(session, runs).filter((run) => run !== asked);
    return open.length === 0 ? null : { asked, open };
  },
});

export const movingARunAsks = asks({
  name: "moving-a-run-asks",
  decides: "A run that another session directs is moved to this one only on the principal's yes, whether that session lives or not.",
  appliesTo: "tool",
  decide: ({ session, run: { run, orchestrator } }: { readonly session: SessionId; readonly run: DirectedRun }): { readonly run: string; readonly from: string } | null =>
    orchestrator === null || orchestrator === session ? null : { run, from: orchestrator },
});

/** A run that is to be taken up, as it stands at the call itself, and the move the principal was asked about before it. */
export interface CoveredMove {
  readonly run: RunName;
  /** The session it would be taken from now. Null where it is taken from none. */
  readonly from: SessionId | null;
  /** Null where no move was put to them. */
  readonly put: { readonly run: RunName; readonly from: SessionId } | null;
}
type NotCovered = { readonly run: string; readonly why: "not-asked" | "another-run" | "another-session"; readonly from: string; readonly asked: string };
export const yesCoversTheMove = refuses({
  name: "yes-covers-the-move",
  decides: "A run is moved only as the principal was asked: the run that was named to them, from the session that was named to them. Where that has changed since, they are asked again.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: ({ run, from, put }: CoveredMove): NotCovered | null => {
    if (put !== null && put.run !== run) return { run, why: "another-run", from: from ?? "", asked: put.run };
    if (from === null || put?.from === from) return null;
    return put === null ? { run, why: "not-asked", from, asked: "" } : { run, why: "another-session", from, asked: put.from };
  },
});

/** Whether a run is begun for a file, by its path within the project's documents: a plan in one of two folders there, or in a folder of theirs. */
export function isPlanOfARun([kind, ...below]: readonly string[]): boolean {
  return (kind === "plans" || kind === "incidents") && below.length <= 2 && below.at(-1)?.endsWith(PLAN_ENDING) === true;
}
/** The one plan of an epic's folder that is named for what it is and not for its work. */
const OF_AN_EPIC = "epic";
/** The name of the run whose record folder has this name. Null where that gives none. */
function runWithFolder(folder: string): RunName | null {
  const run = parseId("run", folder.replace(/[^A-Za-z0-9_-]/g, "-"));
  return run.ok ? run.value : null;
}
function namesFor(plan: string): { readonly run: RunName | null; readonly folder: string } {
  const file = nameIn(plan).slice(0, -PLAN_ENDING.length);
  const own = folderOf(plan);
  const folder = file === OF_AN_EPIC && nameIn(folderOf(own)) === "plans" ? nameIn(own) : file;
  return { run: runWithFolder(folder), folder };
}
export const nameOfARun = chooses({
  name: "name-of-a-run",
  decides: "A run has the name of its plan's file, and an epic's that of its folder. Its record folder has that name as it is; in the run's own name a hyphen stands for each character no name of a run has.",
  appliesTo: "tool",
  decide: namesFor,
});

/** What follows a page's name in the command that calls it. */
export const runOfATypedCommand = chooses({
  name: "run-of-a-typed-command",
  decides: "The typed command of bionic's main skill begins or resumes a run where one path and nothing else follows it: a plan's, which is known by the end of its name, or that of a handoff page. With any other words it begins none.",
  appliesTo: "prompt",
  decide: (said: string): { readonly plan: string } | { readonly handoff: string } | null => {
    const [, path] = /^\S+\s+(\S+)\s*$/.exec(said) ?? [];
    return path === undefined || !path.endsWith(".md") ? null : path.endsWith(PLAN_ENDING) ? { plan: path } : { handoff: path };
  },
});

/** A plan that a run is to begin for, and who has the name that run would have. */
export interface NewRun {
  readonly plan: string;
  /** Null where the plan's file gives none. */
  readonly run: RunName | null;
  /** The plan of the run that has it. Null where none has. */
  readonly taken: string | null;
}
export const runNameIsFree = refuses({
  name: "run-name-is-free",
  decides: "A run begins under a name that no other run of the project has.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: ({ plan, run, taken }: NewRun): { readonly plan: string; readonly run: string; readonly taken: string } | null =>
    run !== null && taken === null ? null : { plan, run: run ?? "", taken: taken ?? "" },
});

/** A run as it was named to a tool: by its name, or where one is to begin by the path of its plan. */
export interface NamedRun {
  readonly named: string;
  /** Whether it is a run of the project, or a plan in its folder of documents. */
  readonly isOfProject: boolean;
  readonly open: readonly RunName[];
}
export const namedRunIsOfTheProject = refuses({
  name: "named-run-is-of-the-project",
  decides: "A run that is named to be begun, resumed or read is one of this project.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: ({ named, isOfProject, open }: NamedRun): { readonly named: string; readonly open: readonly string[] } | null =>
    isOfProject ? null : { named, open: open.toSorted(byBytes) },
});

interface LeftOpen {
  /** The runs bionic 2.x left open, each by the name of its record folder. */
  readonly earlier: readonly string[];
  /** Every run that was begun here, one that is closed and one that cannot be read among them. */
  readonly here: readonly RunName[];
}
/** A run that was begun here has taken the place of the one 2.x left under its name, and nobody is told of that one any more. */
const withNoneHere = ({ earlier, here }: LeftOpen): readonly string[] => earlier.filter((folder) => { const run = runWithFolder(folder); return run === null || !here.includes(run); });

/** A plan that a run is to begin for, and what bionic 2.x left in the project. */
export interface BesideAnEarlierRun extends Pick<LeftOpen, "here"> {
  readonly plan: string;
  /** Whether it is a plan in the project's folder of documents. Another file of its name is not the plan 2.x knows. */
  readonly isOfProject: boolean;
  /** Or what could not be read, so that nobody can say whether one is open. */
  readonly earlier: Result<LeftOpen["earlier"], { readonly path: string; readonly code: string }>;
  /** Whether the principal has it begun here all the same. */
  readonly beginAgain: boolean;
}
type HeldByAnEarlierRun = { readonly plan: string; readonly why: "open" } | { readonly plan: string; readonly why: "not-read"; readonly path: string; readonly cause: string };
export const noRunBesideAnOpenEarlierOne = refuses({
  name: "no-run-beside-an-open-earlier-one",
  decides: "Where bionic 2.x left the run of a plan open, or it cannot be told whether it did, a run begins here for that plan only on the principal's direction that it begins again.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: ({ plan, isOfProject, here, earlier, beginAgain }: BesideAnEarlierRun): HeldByAnEarlierRun | null => {
    const { folder } = namesFor(plan);
    if (beginAgain || !isOfProject || withNoneHere({ earlier: [folder], here }).length === 0) return null;
    if (!earlier.ok) return { plan, why: "not-read", path: earlier.error.path, cause: earlier.error.code };
    return earlier.value.includes(folder) ? { plan, why: "open" } : null;
  },
});

/**
 * A finished run may be resumed, for a correction of what it released. One that was given up opens again only in the session it was
 * given up in. That is a fault which is kept: where that session is gone, nobody can open the run again.
 */
export const abandonedRunIsNotResumed = refuses({
  name: "abandoned-run-is-not-resumed",
  decides: "A run that was ended before it was finished is not resumed.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: ({ run, closed }: DirectedRun): { readonly run: string } | null => (closed?.how === "abandoned" ? { run } : null),
});

// ---- the steps of a run

export const severalStepsAreOnlyTried = refuses({
  name: "several-steps-are-only-tried",
  decides: "A run takes one step at a time. Of several it is only said whether it could take each.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: ({ steps, isOnlyTried }: { readonly steps: readonly Step[]; readonly isOnlyTried: boolean }): { readonly steps: readonly string[] } | null =>
    isOnlyTried || steps.length <= 1 ? null : { steps: steps.map(String) },
});

// ---- what a session is told of the project's runs

/** The core a turn was just started in, and that of each turn noted before it. */
type TurnsByCore = { readonly core: ProcessIdentity; readonly before: readonly ProcessIdentity[] };
/** Claude Code starts a core with its process, and after a clear the same one serves a session of another id, which then started again and was told all of it. */
export const sessionHearsItsOpening = chooses({
  name: "session-hears-its-opening",
  decides: "What a session hears as it opens is told at the first prompt of Claude Code's process, whichever of its sessions that prompt is in, and at no later one.",
  appliesTo: "prompt",
  decide: ({ core, before }: TurnsByCore): boolean => !before.some((one) => isSameProcess(one, core)),
});

export const sessionIsToldItsRun = tells({
  name: "session-is-told-its-run",
  decides: "A session that starts is told which open run it directs and at which step that run stands, and of several that none is taken for the one that is meant.",
  appliesTo: "session-started",
  decide: ownRunTold,
});

export const openRunsAreTold = tells({
  name: "open-runs-are-told",
  decides: "A session that directs no open run is told of the project's open runs, those of the last seven days by name, and none of them is chosen for it.",
  appliesTo: "session-started",
  decide: openRunsTold,
});

export const earlierRunsAreTold = tells({
  name: "earlier-runs-are-told",
  decides: "A session that directs no open run is told of the runs bionic 2.x left open in the project, but for those that were begun again here.",
  appliesTo: "session-started",
  decide: ({ session, runs, ...left }: Pick<OwnRun, "session" | "runs"> & LeftOpen): { readonly plans: readonly string[] } | null => {
    const plans = withNoneHere(left);
    return plans.length === 0 || openRunsOf(session, runs).length > 0 ? null : { plans };
  },
});

// ---- what stands on a run by the principal's direction

export const directionHasWords = refuses({
  name: "direction-has-words",
  decides: "A halt and an instruction are recorded with the words they were given in.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: ({ given, words }: { readonly given: "halt" | "instruction"; readonly words: string }): { readonly given: "halt" | "instruction" } | null =>
    isBlank(words) ? { given } : null,
});

export const haltStandsToBeEnded = refuses({
  name: "halt-stands-to-be-ended",
  decides: "A halt is ended only where one stands.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: ({ run, halt }: { readonly run: RunName; readonly halt: Halt | null }): { readonly run: string } | null => (halt === null ? { run } : null),
});

/** An instruction that is to be ended, and those that stand on the run. */
export interface EndingInstruction {
  readonly instruction: Instruction["instruction"];
  readonly how: EntryOf<RunEntry, "instruction-ended">["how"];
  readonly standing: readonly Instruction[];
}
type NotStanding = { readonly instruction: string; readonly how: EndingInstruction["how"]; readonly standing: readonly string[] };
export const instructionStands = refuses({
  name: "instruction-stands",
  decides: "An instruction is taken back only while it stands, and settled only where it is not settled yet.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: ({ instruction, how, standing }: EndingInstruction): NotStanding | null => {
    const fit = standing.filter(({ settled }) => how === "withdrawn" || settled === null).map((one) => one.instruction);
    return fit.includes(instruction) ? null : { instruction, how, standing: fit };
  },
});

const TAKEN_BACK_BY = { "halt-given": "principal", "instruction-given": "orchestrator", "manual-action": "nobody" } as const satisfies { readonly [Kind in RunEntry["entry"]["kind"]]?: string };
export const whoTakesItBack = chooses({
  name: "who-takes-it-back",
  decides: "Only the principal ends a halt; the orchestrator may take back or settle an instruction, the principal's too; and what was done by hand stays recorded, for nobody can take it back.",
  appliesTo: "tool",
  decide: (given: keyof typeof TAKEN_BACK_BY) => TAKEN_BACK_BY[given],
});

export const rules = [
  runCanBeRead, manualActionSaysWhy, approvedTextIsKept,
  runOfACall, runOfAReading, callHasAnOpenRun,
  sessionDirectsOneOpenRun, movingARunAsks, yesCoversTheMove, namedRunIsOfTheProject, runOfATypedCommand, nameOfARun, runNameIsFree, noRunBesideAnOpenEarlierOne,
  abandonedRunIsNotResumed,
  severalStepsAreOnlyTried,
  sessionHearsItsOpening, sessionIsToldItsRun, openRunsAreTold, earlierRunsAreTold,
  directionHasWords, haltStandsToBeEnded, instructionStands, whoTakesItBack,
] as const;
