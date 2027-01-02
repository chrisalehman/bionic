// What the tools on a run's beginning and its course do: a run is begun or taken up by the session that is to direct it, the principal's
// halt and their choices of settings are recorded, and the run takes its steps. The typed command that begins or resumes a run is carried
// out here too, for it does what the tools do.
import { consult } from "../../core/consult.ts";
import type { RunName, SessionId, ToolCallId } from "../../core/ids.ts";
import { type Result, succeeded } from "../../core/result.ts";
import { pathIn } from "../../core/text/paths.ts";
import { BIONIC_VERSION } from "../../core/version.ts";
import { noWorkInInactiveSession } from "../../domain/agents/rules.ts";
import { MAIN_SKILL, MAIN_SKILL_TYPED } from "../../domain/agents/session-state.ts";
import type { AddedContext, Refusal } from "../../domain/declared.ts";
import { passingTestRunNeedsAShownFailure } from "../../domain/evidence/rules.ts";
import { choiceOf, linesOfChoice } from "../../domain/plan/document-rules.ts";
import { STEP_OF_THE_RELEASE } from "../../domain/plan/steps.ts";
import type { Step } from "../../domain/plan/types.ts";
import {
  abandonedRunIsNotResumed, directionHasWords, haltStandsToBeEnded, isPlanOfARun, manualActionSaysWhy, namedRunIsOfTheProject, nameOfARun, runCanBeRead, runNameIsFree, runOfATypedCommand, sessionDirectsOneOpenRun,
  severalStepsAreOnlyTried, yesCoversTheMove,
} from "../../domain/run/rules.ts";
import { openAmong } from "../../domain/run/session.ts";
import type { RunState, SettingChoice } from "../../domain/run/types.ts";
import { settingChoiceStandsToBeTakenBack } from "../../domain/steps/approval-rules.ts";
import { conditionRules, lastStepIsTheCloseOuts, runStandsAtTheStep } from "../../domain/steps/condition-rules.ts";
import { directionFoundIn, type Way } from "../../domain/steps/direction.ts";
import type { TypedReply } from "../../domain/steps/types.ts";
import { claimName, notKept } from "../../formats/change.ts";
import { runBegun } from "../../formats/claims/run-begun.ts";
import { readWrittenDocument } from "../../formats/documents/written-document.ts";
import type { RunEntry } from "../../formats/records/run-record.ts";
import { readBytes } from "../../system/files.ts";
import { isFile, namedFrom } from "../../system/paths.ts";
import { activate } from "../activation.ts";
import { addAndRead } from "../added.ts";
import type { Working } from "../apply.ts";
import { type Asked, byThisCore, type Called, did, directed, not, openedIn, type ToolAnswer } from "../caller.ts";
import { failsOnUnread, tried, valueAt } from "../kept.ts";
import { documentsOf, RUN_FOLDERS } from "../plan-written.ts";
import { questionsNow } from "../questions.ts";
import { runUnderWay } from "../run-read.ts";
import { addToRun, openRunOf, runNamed, runsOf, toldOfUnread } from "../runs.ts";
import { addToSession, sessionOf } from "../sessions.ts";
import { stepFacts } from "../step-facts.ts";
import { mainCheckout, movingOf, type NamedToTakeUp, placeNamed, planNamed, takenUpBy } from "../taking-up.ts";

type Says = ToolAnswer["says"];

// ---- a run is taken up

/** Who takes a run up, and the principal's direction that they do. */
interface TakingUp extends Working {
  readonly session: SessionId;
  /** The folder a plan or a page is named from. */
  readonly folder: string;
  /** Null for the typed command. */
  readonly call: ToolCallId | null;
  readonly direction: Way<"permission-prompt"> | Way<"typed-command">;
  /** The move the principal was asked about. */
  readonly put: Asked["moves"];
  /** Whether taking the run up makes the session active, as the page of the main skill does. */
  readonly activates: boolean;
}
function takingUp({ call, folder, caller: { session }, direction, asked, ...working }: Called, activates: boolean): TakingUp {
  return { ...working, session, folder, call, direction: directed({ direction }), put: asked?.moves ?? null, activates };
}

const TAKEN_UP = [abandonedRunIsNotResumed, sessionDirectsOneOpenRun, yesCoversTheMove] as const;
interface MayTakeUp {
  readonly mayNot: readonly Refusal[];
  /** The runs of the project that could not be read: the session may direct one of them. */
  readonly unread: readonly string[];
}
async function mayTakeUp(run: RunState, { session, put, store }: TakingUp): Promise<MayTakeUp> {
  const { runs, unread } = await runsOf(store);
  const from = movingOf(session, run).moves?.from ?? null;
  return { unread, mayNot: consult(TAKEN_UP, { run: run.run, orchestrator: run.orchestrator, closed: run.closed, session, asked: run.run, runs, from, put }, [], "at-first-refusal") };
}

/**
 * The session directs the run from here on. Each entry is added only where it does not stand yet, so the same call again changes nothing
 * and does what an earlier one left undone. Of two sessions that take one run up at once the later entry counts, so it is looked at once
 * more, and the other is told.
 */
async function takeUp(run: RunState, by: TakingUp, page = ""): Promise<ToolAnswer> {
  const { mayNot } = await mayTakeUp(run, by);
  if (mayNot.length > 0) return not(...mayNot);
  const { session, call, direction, store } = by;
  const plan = (await valueAt(runBegun, { run: run.run }, store, failsOnUnread))?.plan;
  if (plan === undefined) throw new Error(`the run ${run.run} was taken away while it was taken up`);

  const notRecorded = (part: "activation" | "orchestrator" | "session", fault: string): ToolAnswer => not({ message: "run-not-taken-up", facts: { run: run.run, part, fault } });
  if (by.activates) {
    const fault = notKept((await activate({ session, page: MAIN_SKILL, toolCall: call }, by)).kept);
    if (fault !== null) return notRecorded("activation", fault);
  }
  if (run.orchestrator !== session) {
    const fault = notKept(await addToRun(run.run, session, { kind: "orchestrator-named", session, direction }, by, call));
    if (fault !== null) return notRecorded("orchestrator", fault);
  }
  if ((await sessionOf(session, store)).plan?.run !== run.run) {
    const fault = notKept(await addToSession(session, { kind: "session-plan-set", plan, run: run.run }, by, call));
    if (fault !== null) return notRecorded("session", fault);
  }

  const now = await runNamed(run.run, store);
  if (now.is !== "read") throw new Error(`the run ${run.run} could not be read once it was taken up`);
  const taken = await mayTakeUp(now.run, { ...by, put: null });
  if (taken.mayNot.length > 0) return not(...taken.mayNot);
  const waiting = await waitingIn(now.run, by);
  return did(takenUp(now.run, { plan, page, waiting: waiting.ok ? waiting.value : [] }), ...(waiting.ok ? [] : [{ message: "questions-not-known", facts: { run: run.run, fault: waiting.error } } as const]), ...toldOfUnread(taken.unread));
}
/** The questions that wait for the principal and for nothing else, or in words why that is not known. A run that is closed waits for nobody. */
async function waitingIn(run: RunState, { session, store }: TakingUp): Promise<Result<readonly string[], string>> {
  if (run.closed !== null) return succeeded([]);
  const open = await tried(questionsNow(run, session, store));
  return open.ok ? succeeded(open.value.flatMap(({ wait: { waitsOn, question: { question, words } } }) => (waitsOn === "principal" ? [`${question}: ${words}`] : []))) : open;
}
/** What stands on the run and waits in it, as the record has it. Where it stands in full is for the report to say. */
function takenUp({ run, step, closed, halt, instructions }: RunState, { plan, page, waiting }: { readonly plan: string; readonly page: string; readonly waiting: readonly string[] }): Says[number] {
  return {
    message: "run-taken-up",
    facts: { run, plan, step, isFinished: closed !== null, halt: halt?.words ?? "", instructions: instructions.map((one) => `${one.instruction}: ${one.words}`), waiting, page },
  };
}

// ---- a run begins

/** Whether a plan is there, and lies where the plans of the project do. */
function isPlanOf(main: string, plan: string): boolean {
  const documents = documentsOf({ main });
  return isPlanOfARun(namedFrom(documents, plan, RUN_FOLDERS)?.slice(documents.length + 1).split("/") ?? []) && isFile(plan);
}

const NEW = [namedRunIsOfTheProject, runNameIsFree] as const;
const ONE_ALONE = [sessionDirectsOneOpenRun] as const;
/** Begins the run of a plan that has none. */
async function begin(plan: string, beginsAgain: boolean, by: TakingUp): Promise<ToolAnswer> {
  const { session, store } = by;
  const main = mainCheckout();
  const { run, folder } = nameOfARun.decide(plan);
  const holder = run === null ? null : await runNamed(run, store);
  const taken = run === null || holder?.is !== "read" ? null : (await valueAt(runBegun, { run }, store, failsOnUnread))?.plan ?? null;
  const { runs } = await runsOf(store);
  const mayNot = consult(NEW, { named: plan, isOfProject: isPlanOf(main, plan), open: openAmong(runs), plan, run, taken }, [], "at-first-refusal");
  if (run === null || mayNot.length > 0) return not(...mayNot);
  const another = consult(ONE_ALONE, { session, asked: run, runs }, [], "never");
  if (another.length > 0) return not(...another);
  // A run whose plan cannot be read would have begun and could not be gone on with.
  if (!readWrittenDocument(await readBytes(plan)).ok) return not(...consult([runCanBeRead] as const, { run, record: "absent", plan: "not-read" }, [], "never"));

  const begun = await byThisCore(by, (head) => claimName(runBegun, { run }, { ...head, session, bionic: BIONIC_VERSION, plan, project: main, recordFolder: pathIn(documentsOf({ main }), `record/${folder}`), beginsAgain }));
  if (begun.gave === "failed") return not({ message: "run-not-taken-up", facts: { run, part: "beginning", fault: begun.why } });
  // One that was there already keeps the claim: a run another session has begun since is taken up as it stands, and one that cannot be read is refused.
  const found = await runNamed(run, store);
  if (found.is === "none") throw new Error(`the run ${run} was taken away as it began`);
  return found.is === "read" ? takeUp(found.run, by) : not(...consult([runCanBeRead] as const, found.reading, [], "never"));
}

// ---- the tools that begin and resume, and the typed command

const IN_ACTIVE = [noWorkInInactiveSession] as const;
export interface NamedPlan {
  readonly plan: string;
  /** The principal has a run begun here that an older bionic had begun. */
  readonly beginAgain: boolean;
}
/** The session's rules have to hold before it directs a run. */
export async function bind(named: NamedPlan, called: Called): Promise<ToolAnswer> {
  const by = takingUp(called, false);
  const inactive = consult(IN_ACTIVE, { session: await sessionOf(by.session, by.store) }, [], "never");
  return inactive.length > 0 ? not(...inactive) : ofPlan(named, by);
}
async function ofPlan({ plan, beginAgain }: NamedPlan, by: TakingUp): Promise<ToolAnswer> {
  const { run, refusals } = await takenUpBy({ folder: by.folder, plan, handoff: null }, by.store);
  if (refusals.length > 0) return not(...refusals);
  return run === null ? begin(planNamed(by, plan), beginAgain, by) : takeUp(run, by);
}

/** Whoever resumes a run has said that bionic is to act in the session. */
export const resume = (handoff: string, called: Called): Promise<ToolAnswer> => ofPage(handoff, takingUp(called, true));
async function ofPage(handoff: string, by: TakingUp): Promise<ToolAnswer> {
  const { run, refusals, told } = await takenUpBy({ folder: by.folder, plan: null, handoff }, by.store);
  if (refusals.length > 0) return not(...refusals);
  if (told.length > 0) return did(...told);
  if (run === null) throw new Error("a handoff page led to no run, and no rule said so");
  return takeUp(run, by, placeNamed(by, handoff));
}
/** What a person types to begin or to resume a run, with the plan or the page after it. */
export const PAGES_THAT_TAKE_A_RUN_UP = MAIN_SKILL_TYPED;

export interface TypedCommand extends Pick<NamedToTakeUp, "folder"> {
  readonly session: SessionId;
  /** The prompt as it was read, which says whether it is the principal's own. */
  readonly typed: TypedReply;
}
/**
 * Begins or resumes the run the principal's typed command names, and null where it names none. Nobody is asked at a prompt, so a run
 * that another session directs is not moved: the answer then names the tool's own question.
 */
export async function takeUpTyped({ session, folder, typed }: TypedCommand, working: Working): Promise<ToolAnswer | null> {
  const direction = directionFoundIn({ how: "typed-command", typed });
  const named = direction === null ? null : runOfATypedCommand.decide(direction.said);
  if (direction === null || named === null) return null;
  const by: TakingUp = { ...working, session, folder, call: null, direction, put: null, activates: true };
  return "plan" in named ? ofPlan({ plan: named.plan, beginAgain: false }, by) : ofPage(named.handoff, by);
}

// ---- a run takes its steps

const STEPS = [severalStepsAreOnlyTried] as const;
const THERE = [runStandsAtTheStep] as const;
const OF_THE_CLOSE_OUT = [lastStepIsTheCloseOuts] as const;
const COUNTS = [passingTestRunNeedsAShownFailure] as const;
export interface AskedSteps {
  readonly steps: readonly Step[];
  /** Whether the run only says if it could take each. */
  readonly isOnlyTried: boolean;
}
export async function advance({ steps, isOnlyTried }: AskedSteps, called: Called): Promise<ToolAnswer> {
  const open = await openRunOf(called);
  if (!open.ok) return open.error;
  const { run } = open.value;
  const mayNot = consult(STEPS, { steps, isOnlyTried }, [], "never");
  if (mayNot.length > 0) return not(...mayNot);
  if (isOnlyTried) {
    const all = await Promise.all(steps.map(async (one) => ({ step: one, found: await tried(judged(one, run, called)) })));
    const [unknown] = all.flatMap(({ step: one, found }) => (found.ok ? [] : [notJudged(run, one, found.error)]));
    return unknown ?? did(...all.flatMap(({ step: one, found }): Says => (found.ok ? [{ message: "step-was-tried", facts: { step: one, canBeTaken: found.value.canBeTaken } }, ...found.value.says] : [])));
  }
  const [step] = steps;
  if (step === undefined) throw new Error("the run was to take a step and none was named");
  const found = await tried(judged(step, run, called));
  if (!found.ok) return notJudged(run, step, found.error);
  const { canBeTaken, says } = found.value;
  if (!canBeTaken) return not(...says);
  if (says.length > 0) return did(...says);
  return await notRecorded(run.run, { kind: "step-taken", step }, called) ?? did({ message: "step-was-taken", facts: { run: run.run, from: run.step, step } });
}
/** What a step needs is read from the plan, the configuration, the store and git. Where one of them cannot be read, the run takes no step. */
const notJudged = ({ run }: RunState, step: Step, fault: string): ToolAnswer => not({ message: "step-not-judged", facts: { run, step, fault } });
/** What stands against a step, or that the run is at it. With nothing said of it the run may take it. */
interface Judged {
  readonly canBeTaken: boolean;
  readonly says: readonly (Refusal | AddedContext)[];
}
async function judged(step: Step, run: RunState, called: Called): Promise<Judged> {
  const { caller: { session }, store } = called;
  const asked = { step, before: "next-step" } as const;
  const there = consult(THERE, { ...asked, now: run.step }, [], "never");
  // What the release needs can have changed since its step was taken, so that step alone is judged again.
  if (there.length > 0 && step !== STEP_OF_THE_RELEASE) return { canBeTaken: true, says: there };
  const { awaitsAFailure, ...facts } = await stepFacts({ ...await runUnderWay(run, session, store), ...asked, commit: null });
  const against = [...consult(OF_THE_CLOSE_OUT, asked, openedIn(OF_THE_CLOSE_OUT, called), "never"), ...consult(conditionRules, facts, openedIn(conditionRules, called), "never")];
  if (against.length === 0) return { canBeTaken: true, says: there };
  return { canBeTaken: false, says: [...against, ...(awaitsAFailure === null ? [] : consult(COUNTS, awaitsAFailure, [], "never"))] };
}

// ---- what the principal says of the run, and what was done by hand

/** Adds one entry to the run for a call. Null where it stands, and otherwise what the tool answers. */
async function notRecorded(run: RunName, entry: RunEntry["entry"], { caller: { session }, call, ...working }: Called): Promise<ToolAnswer | null> {
  const fault = notKept(await addToRun(run, session, entry, working, call));
  return fault === null ? null : notSure(run, fault);
}
const notSure = (run: RunName, fault: string): ToolAnswer => not({ message: "entry-not-recorded", facts: { run, fault } });

const HALT = [directionHasWords] as const;
export async function halt(words: string, called: Called): Promise<ToolAnswer> {
  const open = await openRunOf(called);
  if (!open.ok) return open.error;
  const { run: { run } } = open.value;
  const mayNot = consult(HALT, { given: "halt", words }, [], "never");
  if (mayNot.length > 0) return not(...mayNot);
  return await notRecorded(run, { kind: "halt-given", words, direction: directed(called) }, called) ?? did({ message: "halt-recorded", facts: { run, words } });
}

const GOES_ON = [haltStandsToBeEnded] as const;
export async function goOn(called: Called): Promise<ToolAnswer> {
  const open = await openRunOf(called);
  if (!open.ok) return open.error;
  const { run } = open.value;
  const mayNot = consult(GOES_ON, run, [], "never");
  if (mayNot.length > 0) return not(...mayNot);
  const added = await addAndRead(run, { kind: "halt-ended", direction: directed(called) }, called);
  if (!added.ok) return notSure(run.run, added.error);
  // Another call may have ended it since the run was read. None stood then for this one.
  return added.value.counts ? did({ message: "halt-was-ended", facts: { run: run.run } }) : not(...consult(GOES_ON, { ...added.value.run, halt: null }, [], "never"));
}

const BY_HAND = [manualActionSaysWhy] as const;
export async function declareManual({ action, reason }: { readonly action: string; readonly reason: string }, called: Called): Promise<ToolAnswer> {
  const open = await openRunOf(called);
  if (!open.ok) return open.error;
  const { run: { run } } = open.value;
  const mayNot = consult(BY_HAND, { action, reason }, [], "never");
  if (mayNot.length > 0) return not(...mayNot);
  return await notRecorded(run, { kind: "manual-action", action, reason, direction: null }, called) ?? did({ message: "manual-action-recorded", facts: { run, action, why: reason } });
}

const TAKEN_BACK = [settingChoiceStandsToBeTakenBack] as const;
/** The lines that say a choice stand in the plan, but for the one that the design was waived, which is the design's. */
const sayingSo = (choice: SettingChoice) => ({
  setting: choice.setting, document: choice.setting === "design" ? "design" : "plan", lines: linesOfChoice(choiceOf(choice)).map(([name, ...said]) => `${name}: ${said.join(" ")}`),
}) as const;
export interface ChosenSetting {
  readonly setting: string;
  /** Null where the choice is taken back. */
  readonly value: string | null;
}
export async function set({ setting, value }: ChosenSetting, called: Called): Promise<ToolAnswer> {
  const open = await openRunOf(called);
  if (!open.ok) return open.error;
  const { run: { run, settings } } = open.value;
  const direction = directed(called);
  if (value === null) {
    const mayNot = consult(TAKEN_BACK, { setting, choices: settings }, [], "never");
    if (mayNot.length > 0) return not(...mayNot);
    const added = await addAndRead({ run }, { kind: "setting-withdrawn", setting, direction }, called);
    if (!added.ok) return notSure(run, added.error);
    // Another call may have taken it back since the run was read. None stood then for this one.
    return added.value.counts ? did({ message: "setting-taken-back", facts: { run, ...sayingSo(choiceIn(settings, setting)) } })
      : not(...consult(TAKEN_BACK, { setting, choices: added.value.run.settings.filter((one) => one.setting !== setting) }, [], "never"));
  }
  // The line names the day of the entry, so the entry is read.
  const added = await addAndRead({ run }, { kind: "setting-chosen", setting, value, direction }, called);
  return added.ok ? did({ message: "setting-recorded", facts: { run, value, ...sayingSo(choiceIn(added.value.run.settings, setting)) } }) : notSure(run, added.error);
}
function choiceIn(settings: readonly SettingChoice[], setting: string): SettingChoice {
  const one = settings.find((each) => each.setting === setting);
  if (one === undefined) throw new Error(`the run holds no choice of ${setting}`);
  return one;
}
