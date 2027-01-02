// What the entries of a run's record add up to. The same entries give the same state, and nothing of it is kept: it is worked out
// again each time it is asked for.
import type { AgentId, Id, RunName, SessionId, TaskId } from "../../core/ids.ts";
import type { ReplyUse } from "../../formats/claims/reply-use.ts";
import type { RunBegun } from "../../formats/claims/run-begun.ts";
import { ALLOWANCES, RAISED_AT_THE_PROMPT, STEPS } from "../../formats/documents/head.ts";
import type { RunEntry } from "../../formats/records/run-record.ts";
import type { AllowanceName, Step } from "../plan/types.ts";
import type {
  Allowance, EntryOf, GivenApproval, Halt, Instruction, InstructionTakenBack, LandingObjection, NotCounted, PutDecision, Putting, RunQuestion, RunState, SettingChoice, TaskState, WaitingReply,
} from "./types.ts";

type Entry = RunEntry["entry"];
type Kind = Entry["kind"];
type Of<One extends Kind> = Extract<Entry, { readonly kind: One }>;
type Why = NotCounted["why"];

/** What was read of one run: how it began, the entries of its record in their order there, and the use of each waiting reply that was used. */
export interface RunFacts {
  readonly run: RunName;
  readonly begun: RunBegun;
  readonly entries: readonly RunEntry[];
  readonly replyUses: ReadonlyMap<Id<"reply">, ReplyUse>;
  /** Whether a line stands in the record that cannot be read. Left out where the record was read whole. */
  readonly hasLostLines?: boolean;
}

const isStep = (step: number): step is Step => STEPS.some((one) => one === step);
const isAllowance = (name: string): name is AllowanceName => ALLOWANCES.some((one) => one === name);

/**
 * The entries that can only tighten: a halt, and the taking back of a yes. Each counts however it is said to have been directed. Taking
 * back a setting or a standing ruling is not among them, for the setting may be the stricter one and the ruling one that forbids.
 */
const ONLY_TIGHTENS: ReadonlySet<Kind> = new Set<Kind>(["halt-given", "approval-withdrawn", "standing-permission-withdrawn"]);

/** An entry as the state holds it: its members and when it was added. */
const said = <One extends Entry>(at: RunEntry["at"], { kind: _, ...members }: One): { readonly at: RunEntry["at"] } & Omit<One, "kind"> => ({ at, ...members });

type OfTask = Of<"task-started" | "task-dropped" | "task-ready" | "landing-prepared" | "landed" | "landing-returned">;

/** The task after one more entry on it, or why that entry does not count. `place` is the one a task gets that begins to wait. */
function taskAfter(before: TaskState, at: RunEntry["at"], entry: OfTask, place: number): TaskState | Why {
  // A landed task is done for good. What is owed again is another task.
  if (before.is === "landed") return "stands-already";
  switch (entry.kind) {
    case "task-started":
      return { is: "working", started: said(at, entry) };
    case "task-dropped":
      return { is: "dropped", dropped: said(at, entry) };
    // The branch holds the commit, whatever was written of the task before.
    case "landed":
      return { is: "landed", landed: said(at, entry) };
    case "task-ready":
      if (before.is === "ready") return { ...before, ready: said(at, entry) };
      if (before.is !== "working" && before.is !== "returned") return "names-nothing";
      return { is: "ready", started: before.started, ready: said(at, entry), place, prepared: null };
    case "landing-prepared":
      return before.is === "ready" ? { ...before, prepared: said(at, entry) } : "names-nothing";
    case "landing-returned":
      return before.is === "ready" ? { is: "returned", started: before.started, returned: said(at, entry) } : "names-nothing";
  }
}

/** One time the decision was put, without the times before it. */
const puttingOf = ({ earlier: _, isAsked: __, ...putting }: PutDecision): Putting => putting;

export function stateOf({ run, begun, entries, replyUses, hasLostLines = false }: RunFacts): RunState {
  const takenUp: EntryOf<RunEntry, "orchestrator-named">[] = [];
  /** Every session that took the run up or tried to. */
  const named = new Set<SessionId>();
  /** An entry made on what a lost line says names a session that no line before it names. */
  const isOfALostLine = (from: SessionId | null): boolean => hasLostLines && from !== null && !named.has(from);
  let step: Step = 0;
  let halt: Halt | null = null;
  let closed: RunState["closed"] = null;
  let places = 0;
  const settings = new Map<string, SettingChoice>();
  const instructions = new Map<Instruction["instruction"], Instruction>();
  const instructionsTakenBack = new Map<Instruction["instruction"], InstructionTakenBack>();
  const rulings = new Map<Of<"standing-ruling-given">["ruling"], RunState["standingRulings"][number]>();
  const allowances = new Map<AllowanceName, Allowance>();
  // The early approval and the approval itself are two, which may both have been given.
  const approvals = { early: new Map<string, GivenApproval>(), itself: new Map<string, GivenApproval>() };
  const permissions = new Map<Of<"standing-permission-given">["permission"], RunState["permissions"][number]>();
  // Rulings, permissions and early approvals are numbered in one row, and a number names one of them for good. Two sessions may have given
  // theirs the same one at once, and then the first has it.
  const numbered = new Set<string>();
  const isFirstOf = (number: string): boolean => !numbered.has(number) && numbered.add(number).size > 0;
  const replies = new Map<Id<"reply">, WaitingReply>();
  const decisions = new Map<PutDecision["decision"], PutDecision>();
  const questions = new Map<RunQuestion["question"], RunQuestion>();
  const tasks = new Map<TaskId, TaskState>();
  const landingObjections = new Map<TaskId, LandingObjection>();
  const opinions = new Map<Of<"opinion-asked">["opinion"], RunState["opinions"][number]>();
  const acknowledged = new Map<string, Map<string, RunState["pendingActionsAcknowledged"][number]>>();
  const permittedActions: EntryOf<RunEntry, "action-permitted">[] = [];
  const overrides: EntryOf<RunEntry, "override-given">[] = [];
  const waivers: EntryOf<RunEntry, "waiver-given">[] = [];
  const evidence: EntryOf<RunEntry, "evidence-recorded">[] = [];
  const walks: EntryOf<RunEntry, "walk-recorded">[] = [];
  const criterionTests: EntryOf<RunEntry, "criterion-test-changed">[] = [];
  const reviews: EntryOf<RunEntry, "review-recorded">[] = [];
  const findings: EntryOf<RunEntry, "finding-recorded">[] = [];
  const resolutions: EntryOf<RunEntry, "cause-resolved">[] = [];
  const causeLinks: EntryOf<RunEntry, "cause-linked">[] = [];
  const causeSentences: EntryOf<RunEntry, "cause-sentence-given">[] = [];
  const diagnoses: EntryOf<RunEntry, "diagnosis-recorded">[] = [];
  const planChanges: EntryOf<RunEntry, "plan-changed">[] = [];
  const pendingActionsTold: EntryOf<RunEntry, "pending-action-told">[] = [];
  const notifications: EntryOf<RunEntry, "notification-sent">[] = [];
  const handoffs: EntryOf<RunEntry, "handoff-written">[] = [];
  const unadmitted = new Set<Of<"commit-not-admitted">["commit"]>();
  const closeOutParts: EntryOf<RunEntry, "close-out-part-done">[] = [];
  const closeOutCallsEnded: EntryOf<RunEntry, "close-out-call-ended">[] = [];
  const notCounted: NotCounted[] = [];

  /** Counts one entry, or says why it does not count. A kind with no case here leaves the function without an answer, which does not compile. */
  const count = ({ at, session, entry }: RunEntry): Why | null => {
    const direction = "direction" in entry ? entry.direction : null;
    // An entry does not prove its own direction: the record has to hold that the question waited and was in front of the principal.
    if (direction?.how === "waiting-reply" && !ONLY_TIGHTENS.has(entry.kind) && replies.get(direction.reply)?.shown !== true) return "reply-not-shown";
    switch (entry.kind) {
      case "orchestrator-named": {
        // Of two sessions that take the run up at once both saw the one before. It is the first's from its entry on.
        const isNext = entry.from === (takenUp.at(-1)?.session ?? null) || isOfALostLine(entry.from);
        named.add(entry.session);
        if (!isNext) return "stands-already";
        takenUp.push(said(at, entry));
        return null;
      }
      case "setting-chosen":
        settings.set(entry.setting, said(at, entry));
        return null;
      case "setting-withdrawn":
        return settings.delete(entry.setting) ? null : "names-nothing";
      case "step-taken":
        if (!isStep(entry.step)) return "not-known";
        step = entry.step;
        return null;

      case "reply-awaited":
        replies.set(entry.reply, { ...said(at, entry), session, shown: false, used: replyUses.get(entry.reply) ?? null });
        return null;
      case "reply-shown": {
        const reply = replies.get(entry.reply);
        if (reply === undefined) return "names-nothing";
        replies.set(entry.reply, { ...reply, shown: true });
        return null;
      }
      case "approval-given":
        if (entry.number !== null && !isFirstOf(entry.number)) return "stands-already";
        (entry.early ? approvals.early : approvals.itself).set(entry.of, said(at, entry));
        return null;
      case "approval-withdrawn":
        return (entry.early ? approvals.early : approvals.itself).delete(entry.of) ? null : "names-nothing";
      case "decision-put": {
        const before = decisions.get(entry.decision);
        // Asked anew, its last answer approves nothing any more: what waits for it waits for the next one.
        approvals.itself.delete(entry.decision);
        decisions.set(entry.decision, { ...said(at, entry), isAsked: true, ruled: null, earlier: before === undefined || !before.isAsked ? [] : [...before.earlier, puttingOf(before)] });
        return null;
      }
      case "decision-ruled": {
        const decision = decisions.get(entry.decision);
        if (decision === undefined) {
          const { direction, settled } = entry;
          if (direction !== null || settled?.how !== "own") return "names-nothing";
          // What the orchestrator takes by itself needs no question before it.
          decisions.set(entry.decision, { at, decision: entry.decision, question: settled.cause, options: [], recommended: null, whole: null, isAsked: false, ruled: said(at, entry), earlier: [] });
          return null;
        }
        // Of two rulings the first stands, but the principal's stands over one the orchestrator made itself.
        if (decision.ruled !== null && (decision.ruled.direction !== null || entry.direction === null)) return "stands-already";
        decisions.set(entry.decision, { ...decision, ruled: said(at, entry) });
        return null;
      }
      case "standing-ruling-given":
        if (!isFirstOf(entry.ruling)) return "stands-already";
        rulings.set(entry.ruling, said(at, entry));
        return null;
      case "standing-ruling-withdrawn":
        return rulings.delete(entry.ruling) ? null : "names-nothing";
      case "waiver-given":
        waivers.push(said(at, entry));
        return null;
      case "halt-given":
        halt = said(at, entry);
        return null;
      case "halt-ended":
        if (halt === null) return "names-nothing";
        halt = null;
        return null;
      case "instruction-given":
        // A number names one instruction for good. Two sessions may have given theirs the same one at once, and then the first has it.
        if (instructions.has(entry.instruction) || instructionsTakenBack.has(entry.instruction)) return "stands-already";
        instructions.set(entry.instruction, { ...said(at, entry), shownTo: new Set<AgentId>(), settled: null });
        return null;
      case "instruction-shown": {
        const instruction = instructions.get(entry.instruction);
        if (instruction === undefined) return "names-nothing";
        instructions.set(entry.instruction, { ...instruction, shownTo: new Set([...instruction.shownTo, entry.agent]) });
        return null;
      }
      case "instruction-ended": {
        const instruction = instructions.get(entry.instruction);
        if (instruction === undefined) return "names-nothing";
        // A settled one still binds. Only one taken back does not.
        if (entry.how === "withdrawn") {
          instructions.delete(entry.instruction);
          instructionsTakenBack.set(entry.instruction, { ...instruction, withdrawn: said(at, entry) });
          return null;
        }
        if (instruction.settled !== null) return "stands-already";
        instructions.set(entry.instruction, { ...instruction, settled: said(at, entry) });
        return null;
      }
      case "override-given":
        overrides.push(said(at, entry));
        return null;
      case "standing-permission-given":
        if (!isFirstOf(entry.permission)) return "stands-already";
        permissions.set(entry.permission, said(at, entry));
        return null;
      case "standing-permission-withdrawn":
        return permissions.delete(entry.permission) ? null : "names-nothing";
      case "allowance-raised": {
        const { allowance } = entry;
        if (!isAllowance(allowance)) return "not-known";
        if (allowance === RAISED_AT_THE_PROMPT && entry.direction.how !== "permission-prompt") return "not-at-the-prompt";
        allowances.set(allowance, { ...said(at, entry), allowance });
        return null;
      }
      case "action-permitted":
        permittedActions.push(said(at, entry));
        return null;
      case "criterion-test-changed":
        criterionTests.push(said(at, entry));
        return null;
      case "open-question-asked":
        questions.set(entry.question, said(at, entry));
        return null;
      case "open-question-closed":
        return questions.delete(entry.question) ? null : "names-nothing";

      case "plan-changed":
        planChanges.push(said(at, entry));
        return null;
      case "task-started":
      case "task-dropped":
      case "task-ready":
      case "landing-prepared":
      case "landed":
      case "landing-returned": {
        if (entry.kind === "task-ready") places += 1;
        const after = taskAfter(tasks.get(entry.task) ?? { is: "pending" }, at, entry, places);
        if (typeof after === "string") return after;
        tasks.set(entry.task, after);
        return null;
      }

      case "evidence-recorded":
        evidence.push(said(at, entry));
        return null;
      case "walk-recorded":
        walks.push(said(at, entry));
        return null;
      case "review-recorded":
        reviews.push(said(at, entry));
        return null;
      case "finding-recorded":
        findings.push(said(at, entry));
        return null;
      case "cause-resolved":
        resolutions.push(said(at, entry));
        return null;
      case "cause-linked":
        causeLinks.push(said(at, entry));
        return null;
      case "cause-sentence-given":
        causeSentences.push(said(at, entry));
        return null;
      case "diagnosis-recorded":
        diagnoses.push(said(at, entry));
        return null;
      case "opinion-asked":
        opinions.set(entry.opinion, { asked: said(at, entry), given: null, kept: null });
        return null;
      case "opinion-given": {
        const opinion = opinions.get(entry.opinion);
        if (opinion === undefined) return "names-nothing";
        opinions.set(entry.opinion, { ...opinion, given: said(at, entry) });
        return null;
      }
      case "opinion-kept": {
        const opinion = opinions.get(entry.opinion);
        if (opinion === undefined || opinion.given === null) return "names-nothing";
        opinions.set(entry.opinion, { ...opinion, kept: said(at, entry) });
        return null;
      }
      case "landing-objected-to": {
        const state = tasks.get(entry.task);
        if (state?.is !== "landed" || state.landed.commit !== entry.commit || opinions.get(entry.opinion)?.given?.result !== "objects") return "names-nothing";
        if (landingObjections.has(entry.task)) return "stands-already";
        landingObjections.set(entry.task, { ...said(at, entry), givenTo: null });
        return null;
      }
      case "objection-given-to-task": {
        const objection = [...landingObjections.values()].find((one) => one.opinion === entry.opinion);
        if (objection === undefined) return "names-nothing";
        landingObjections.set(objection.task, { ...objection, givenTo: said(at, entry) });
        return null;
      }

      case "pending-action-told":
        pendingActionsTold.push(said(at, entry));
        return null;
      case "pending-action-acknowledged": {
        const ofAction = acknowledged.get(entry.action) ?? new Map<string, RunState["pendingActionsAcknowledged"][number]>();
        ofAction.set(entry.about, said(at, entry));
        acknowledged.set(entry.action, ofAction);
        return null;
      }
      case "notification-sent":
        notifications.push(said(at, entry));
        return null;
      case "handoff-written":
        handoffs.push(said(at, entry));
        return null;
      case "close-out-part-done":
        closeOutParts.push(said(at, entry));
        return null;
      case "close-out-call-ended":
        closeOutCallsEnded.push(said(at, entry));
        return null;
      case "run-closed":
        closed = said(at, entry);
        return null;
      case "run-opened-again":
        if (closed === null) return "names-nothing";
        closed = null;
        return null;

      case "commit-not-admitted":
        unadmitted.add(entry.commit);
        return null;
      // Whoever names such a commit whole in an action by hand gives the reason it may stand. Of any other action nothing turns on it.
      case "manual-action":
        for (const commit of unadmitted) if (entry.action.includes(commit)) unadmitted.delete(commit);
        return null;

      // These tell a reader of the record what was done. Nothing bionic decides turns on one of them.
      case "entry-corrected":
      case "context-used":
      case "document-rendered":
        return null;
    }
  };
  for (const entry of entries) {
    const why = count(entry);
    if (why !== null) notCounted.push({ entry, why });
  }

  return {
    run,
    begunAt: begun.at,
    orchestrator: takenUp.at(-1)?.session ?? null,
    takenUp,
    step,
    settings: [...settings.values()],
    halt,
    instructions: [...instructions.values()],
    instructionsTakenBack: [...instructionsTakenBack.values()],
    standingRulings: [...rulings.values()],
    allowances: [...allowances.values()],
    approvals: [...approvals.itself.values(), ...approvals.early.values()],
    permissions: [...permissions.values()],
    permittedActions,
    overrides,
    waivers,
    replies,
    decisions,
    questions: [...questions.values()],
    tasks,
    planChanges,
    evidence,
    walks,
    criterionTests,
    reviews,
    findings,
    resolutions,
    causeLinks,
    causeSentences,
    diagnoses,
    opinions: [...opinions.values()],
    landingObjections: [...landingObjections.values()],
    pendingActionsTold,
    pendingActionsAcknowledged: [...acknowledged.values()].flatMap((ofAction) => [...ofAction.values()]),
    notifications,
    handoffs,
    unadmittedCommits: [...unadmitted],
    closeOutParts,
    closeOutCallsEnded,
    closed,
    notCounted,
  };
}
