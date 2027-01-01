// The rules on what has happened in a run, which run a session works on, and what stands on the run by the principal's direction.
import type { RunName, SessionId } from "../../core/ids.ts";
import { asks, chooses, refuses, tells } from "../../core/rule.ts";
import type { Digest } from "../../core/text/digest.ts";
import { byBytes } from "../../core/text/order.ts";
import type { RunEntry } from "../../formats/records/run-record.ts";
import type { Step } from "../plan/types.ts";
import { openRunsOf, openRunsTold, runOfCall, runOfReading } from "./session.ts";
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

const isBlank = (words: string): boolean => words.trim() === "";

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
  decides: "A call of a session's main thread belongs to the run that names the session as its orchestrator, and an agent's call to the run of the entry the agent is joined to.",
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

// ---- what a session is told of the project's runs

export const sessionIsToldItsRun = tells({
  name: "session-is-told-its-run",
  decides: "A session that starts is told which run it directs and at which step that run stands.",
  appliesTo: "session-started",
  /** The step is null where the run could not be read. */
  decide: ({ of, step }: { readonly of: RunOfCall; readonly step: Step | null }): { readonly run: string; readonly step: Step | "not-known" } | null =>
    of.found === "one" ? { run: of.run, step: step ?? "not-known" } : null,
});

export const openRunsAreTold = tells({
  name: "open-runs-are-told",
  decides: "A session that directs no open run is told of the project's open runs, those of the last seven days by name, and none of them is chosen for it.",
  appliesTo: "session-started",
  decide: openRunsTold,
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
  sessionDirectsOneOpenRun, movingARunAsks, namedRunIsOfTheProject, abandonedRunIsNotResumed,
  sessionIsToldItsRun, openRunsAreTold,
  directionHasWords, haltStandsToBeEnded, instructionStands, whoTakesItBack,
] as const;
