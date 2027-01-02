// What the status report says of a run, gathered once: its plan, its record, its sessions, the working branch and the documents it names are
// read, the domain is asked what follows, and the words are made of its answers. No figure and no verdict is worked out here, and none is kept.
import { consult } from "../../core/consult.ts";
import type { RunName, SessionId } from "../../core/ids.ts";
import { counted } from "../../core/text/count.ts";
import { digestOf } from "../../core/text/digest.ts";
import { isBlank } from "../../core/text/blanks.ts";
import { secondsBetween, type Timestamp } from "../../core/time.ts";
import { agentsHeld, isOpen } from "../../domain/agents/entries.ts";
import type { AgentEntry, SessionState } from "../../domain/agents/types.ts";
import type { AddedContext, Refusal } from "../../domain/declared.ts";
import { standingCauses } from "../../domain/evidence/reviews.ts";
import { rules as evidenceRules } from "../../domain/evidence/rules.ts";
import { fullTestRunsOf, type MadeTestRun, type NamedTestRun, testRunEvidence } from "../../domain/evidence/test-runs.ts";
import { criteriaOf } from "../../domain/plan/criteria.ts";
import { sectionTitled } from "../../domain/plan/documents.ts";
import { readPlan, soundOf } from "../../domain/plan/reader.ts";
import { LAST_STEP, PLAN } from "../../domain/plan/steps.ts";
import type { Plan, Step } from "../../domain/plan/types.ts";
import { recordNamedBy, tasksOfOneFile } from "../../domain/report/goals.ts";
import { landingReport } from "../../domain/report/landings.ts";
import { approvedAt, type RecordedRun } from "../../domain/report/run-of-a-report.ts";
import { runSheet, type SheetFacts } from "../../domain/report/sheet.ts";
import { statusReport } from "../../domain/report/status.ts";
import type { RunSheet, StatusReport } from "../../domain/report/types.ts";
import { entriesOfKind } from "../../domain/run/entries.ts";
import { stateOf } from "../../domain/run/state.ts";
import { conditionRules } from "../../domain/steps/condition-rules.ts";
import { conditionsOf } from "../../domain/steps/conditions.ts";
import { whatItWaitsOn } from "../../domain/steps/questions.ts";
import { taskRecordIn } from "../../domain/landing/task-record.ts";
import { documentCopy } from "../../formats/claims/document-copy.ts";
import { runBegun } from "../../formats/claims/run-begun.ts";
import { STEPS } from "../../formats/documents/head.ts";
import { readWrittenDocument, type Section, type WrittenDocument } from "../../formats/documents/written-document.ts";
import { pathOf, read } from "../../formats/format.ts";
import type { RunEntry } from "../../formats/records/run-record.ts";
import { type ReportWords, sheetSaid, standsSaid, statusLine } from "../../messages/tell/report.ts";
import { localTime } from "../../system/clock.ts";
import { readAnyText } from "../../system/files.ts";
import { readKept, type Store } from "../../system/store.ts";
import type { Called, Said, ToolAnswer } from "../caller.ts";
import { known } from "../checkout.ts";
import { failsOnUnread, tried, valueAt } from "../kept.ts";
import { designOf, documentAt, listsOnPlan, planOfRun, pointedFrom } from "../plan-written.ts";
import { runReportedOn, timeOf } from "../recorded-run.ts";
import { type BranchFollowed, followedBranchOf, type RunUnderWay, runUnderWay } from "../run-read.ts";
import { factsOf } from "../runs.ts";
import { briefOf } from "../seen.ts";
import { otherSessionsOf } from "../sessions.ts";
import { planUnderWay, stepFacts } from "../step-facts.ts";

/** A moment as a person names it who was there on that day or a few days after. */
export const inWords = (at: Timestamp): string => { const { day, weekday, time } = localTime(at); return `${weekday} ${day} at ${time}`; };

export async function reportStatus({ line }: { readonly line: boolean }, called: Called): Promise<ToolAnswer> {
  const of = await runReportedOn(called);
  if (!of.ok) return of.error;
  const { recorded } = of.value;
  const made = await tried(readReport({ recorded, session: called.caller.session, now: called.clock.now(), store: called.store }));
  if (!made.ok) return { did: false, says: [{ message: "report-not-made", facts: { run: recorded.state.run, why: made.error } }] };
  const { stands, sheet, words, lacks, needs, uncounted, purpose } = made.value;
  if (line) return { did: true, says: [{ message: "report-in-one-line", facts: { lines: [statusLine(stands, sheet, words)] } }] };
  const says: Said[] = [{ message: "report-stands", facts: { lines: standsSaid(stands, purpose, words) } }];
  if (needs !== null) says.push({ message: "report-needs", facts: { step: needs.step, asked: needs.asked, missing: needs.lacks.length } }, ...needs.lacks, ...needs.faults);
  says.push(...uncounted, { message: "report-figures", facts: { lines: sheetSaid(sheet, words) } });
  return { did: true, says: lacks.length === 0 ? says : [...says, { message: "report-not-whole", facts: { lines: lacks } }] };
}

// ---- all that is read for it

interface ToReport {
  /** The run up to its end, by which its figures are worked out. */
  readonly recorded: RecordedRun;
  readonly session: SessionId;
  readonly now: Timestamp;
  readonly store: Store;
}
export interface ReadReport {
  readonly stands: StatusReport;
  readonly sheet: RunSheet;
  readonly words: ReportWords;
  /** What the plan says the run is for. Null where it says nothing. */
  readonly purpose: string | null;
  /** What the next step asks, each thing that is not there, and each fault of the plan, by which the step is judged. Null for a run that is over. */
  readonly needs: { readonly step: Step; readonly asked: number; readonly lacks: readonly Refusal[]; readonly faults: readonly Refusal[] } | null;
  /** For each session in which a test run passed that does not count yet, what makes it count. */
  readonly uncounted: readonly AddedContext[];
  /** What could not be read, or is not there. */
  readonly lacks: readonly string[];
}
/** It throws where the run, git or a file the report rests on cannot be read, for a report of the rest would pass for the whole. */
export async function readReport({ recorded, session: id, now, store }: ToReport): Promise<ReadReport> {
  const begun = await valueAt(runBegun, { run: recorded.state.run }, store, failsOnUnread);
  if (begun === null) throw new Error(`the run ${recorded.state.run} was taken away while it was read`);
  // What came after the end, and what counts for nothing, changes no figure. Under whose name it stands is told all the same, and the
  // state names what does not count by the very entries it was worked out from.
  const kept = await factsOf(recorded.state.run, begun, store);
  const { entries } = kept;
  const run = stateOf(kept);
  const under = await runUnderWay(run, id, store);
  const main = begun.project;
  const damaged: SessionId[] = [];
  const [others, { text, written, document, plan, reading }] = await Promise.all([
    otherSessionsOf(id, store, (session) => { if (!damaged.includes(session)) damaged.push(session); }), planUnderWay(under),
  ]);
  const sessions = [under.session, ...others];
  const agents = agentsHeld(sessions).map(({ entry }) => entry).filter((entry) => entry.run === run.run);
  const branch = await followedBranchOf(under, plan, agents);
  const { header } = plan;
  const [requirements, design] = await Promise.all([header.requirements === null ? null : documentAt(pointedFrom(header.requirements, { main })), designOf(document, under.begun.plan, (pointer) => pointedFrom(pointer, { main }))]);

  // The last step is followed by none, so what is asked there is asked of each commit made in it.
  const next = STEPS.find((step) => step > run.step);
  const facts = await stepFacts({ ...under, ...(next === undefined ? { step: LAST_STEP, before: "commit" } : { step: next, before: "next-step" }), commit: null });
  const conditions = run.closed === null ? conditionsOf(facts) : [];
  const faults = text === null ? [] : listsOnPlan(await planOfRun({ file: begun.plan, document: written, present: text, at: begun.plan, pointsTo: (pointer) => pointedFrom(pointer, { main }) }, run), "never").flatMap((asked) => asked());
  const criteria = new Map(facts.criteria.map(({ criterion, state }) => [criterion, { is: state }]));

  const fullTestRuns = branch.followed.said.flatMap((one) => (one.kind === "full-test-run" ? [one.run] : []));
  const causes = branch.reviewed.flatMap((question) => standingCauses(question));
  const stands = statusReport({ run, entries, plan, conditions, sessions, causes, fullTestRuns, now, next: branch.order, criteria, fullTestRunDue: branch.runs.due });
  const sheet = runSheet({
    ...await figuresOf({ under, recorded, plan, document, branch, agents, main }), causes,
    themes: { requirements, plan: document, criteria: criteriaOf({ plan: document, design }), states: criteria },
  });
  return {
    stands, sheet, purpose: purposeIn(document),
    words: { when: inWords, does: (task) => plan.tasks.get(task)?.does ?? null, opens: (theme) => (requirements === null ? null : openingOf(requirements.sections.find(({ title }) => title === theme))) },
    needs: run.closed === null ? { step: facts.step, asked: conditions.length, lacks: consult(conditionRules, facts, [], "never"), faults } : null,
    uncounted: passesNotCounted(recorded, digestOf(under.configuration.bytes)),
    lacks: [
      ...(text === null ? [`the plan of the run is not there: ${under.begun.plan}`] : reading.valid ? [] : [`the plan has ${counted(reading.faults.length, "fault")}, and a task or a setting with one is left out`]),
      ...(header.requirements !== null && requirements === null ? [`the requirements are not there: ${header.requirements}`] : []),
      ...damaged.map((session) => `the record of the session ${session} is damaged, so an agent it holds may be missing`),
      ...withoutId(sessions, run.run).map(([session, at]) => `an agent that the session ${session} started ${inWords(at)} was reported without its id, so it stands in no list here`),
    ],
  };
}

const withoutId = (sessions: readonly SessionState[], run: RunName): readonly (readonly [SessionId, Timestamp])[] =>
  sessions.flatMap(({ session, plan, agents: { startedWithoutId } }) => (plan?.run === run && startedWithoutId !== null ? [[session, startedWithoutId.at] as const] : []));

/** The first paragraph of a section, as one line. */
function openingOf(section: Section | null | undefined): string | null {
  const lines = (section?.lines ?? []).map(({ text }) => text.trim());
  const from = lines.findIndex((line) => !isBlank(line));
  if (from < 0) return null;
  const end = lines.findIndex((line, at) => at > from && isBlank(line));
  return lines.slice(from, end < 0 ? undefined : end).join(" ").replaceAll("`", "");
}
const purposeIn = (plan: WrittenDocument): string | null => openingOf(sectionTitled(plan, "Goal"));

// ---- the figures

interface ToFigure {
  readonly under: RunUnderWay;
  readonly recorded: RecordedRun;
  readonly plan: Plan;
  readonly document: WrittenDocument;
  readonly branch: BranchFollowed;
  /** Those of the run. */
  readonly agents: readonly AgentEntry[];
  readonly main: string;
}
async function figuresOf({ under, recorded, plan, document, branch, agents, main }: ToFigure): Promise<Omit<SheetFacts, "causes" | "themes">> {
  const { store, configuration } = under;
  const { state: run, entries, until: now } = recorded;
  const named = namedFullTestRun(branch.followed.command, digestOf(configuration.bytes), recorded.testRuns);
  const [time, approvedPlans, reportEvery, records] = await Promise.all([timeOf(recorded, plan, store), plansApproved(entries, store), reportsOf(agents, store), resultsOf(plan, main)]);
  return {
    plan, run, entries, now, next: branch.order, approvedAt: approvedAt(recorded, PLAN), forecast: document.head.values.forecast, approvedPlans, reportEvery, time,
    readings: new Map(branch.atStart.questions.entries().map(([question, { is }]) => [question, is === "not-known" ? "not-read" : is])),
    questions: run.questions.map((question) => ({ wait: whatItWaitsOn(question, { about: "anything-else" }), asksFor: { is: "anything-else" } })),
    goals: {
      landings: landingReport.decide({ run: recorded, among: null }), landingsOfOneFile: landingReport.decide({ run: recorded, among: tasksOfOneFile(plan) }),
      fullTestRun: named === null ? null : newestOf(named, recorded.testRuns), records,
      // No entry holds the result of a test file by itself.
      testFiles: new Map(),
    },
  };
}

/** The whole test command as a run of it was kept, for it is kept masked and compared whole. Null where none was made. */
function namedFullTestRun(command: string | null, configuration: NamedTestRun["configuration"], made: readonly MadeTestRun[]): NamedTestRun | null {
  const one = command === null ? undefined : made.find(({ run }) => run.intended.command === command);
  return one === undefined ? null : { command: one.run.intended.command, configuration };
}
/** One at a time, since how long a run took is known only beside its own result. */
function newestOf(named: NamedTestRun, made: readonly MadeTestRun[]): SheetFacts["goals"]["fullTestRun"] {
  return made.flatMap((one) => fullTestRunsOf(named, [one]).map(({ commit, at }) => ({ commit, seconds: secondsBetween(one.run.intended.at, at) }))).at(-1) ?? null;
}

/** Each text of the plan that the principal approved, from the copies the store keeps by their digest. With one that is not there none says what was added since. */
async function plansApproved(entries: readonly RunEntry[], store: Store): Promise<SheetFacts["approvedPlans"]> {
  const given = entriesOfKind(entries, "approval-given").filter(({ of, early }) => of === PLAN && !early);
  const plans = await Promise.all(given.map(async ({ documents: [digest] }): Promise<Plan | null> => {
    if (digest === undefined) return null;
    const copy = read(documentCopy, await readKept(pathOf(store.protected, documentCopy.place, { digest })), digest);
    const text = copy.ok && copy.value.found ? readWrittenDocument({ ok: true, value: copy.value.value }) : null;
    return text?.ok === true && text.value.found ? soundOf(readPlan(text.value.value)) : null;
  }));
  const found = plans.flatMap((plan) => plan ?? []);
  return found.length === plans.length ? found : "not-read";
}

/** The minutes between the reports of each agent at work that was told some. */
async function reportsOf(agents: readonly AgentEntry[], store: Store): Promise<SheetFacts["reportEvery"]> {
  const told = await Promise.all(agents.filter(isOpen).map(async (entry) => ({ task: entry.task, minutes: (await briefOf(entry, store))?.minutesBetweenReports ?? null })));
  return new Map(told.flatMap(({ task, minutes }) => (task === null || minutes === null ? [] : [[task, minutes] as const])));
}

/** What each record that a goal is measured by gives as its result. */
async function resultsOf({ header: { goals } }: Plan, main: string): Promise<SheetFacts["goals"]["records"]> {
  const files = [...new Set(goals.flatMap((goal) => recordNamedBy(goal) ?? []))];
  const read = await Promise.all(files.map(async (file) => ({ file, text: known(await readAnyText(pointedFrom(file, { main }))) })));
  return new Map(read.flatMap(({ file, text }) => (text === null ? [] : [[file, taskRecordIn(text).result] as const])));
}

// ---- the passes that do not count yet

const NEEDS_A_FAILURE = evidenceRules.filter((rule) => rule.name === "passing-test-run-needs-a-shown-failure");
/**
 * A pass shows nothing until the shell of its session was seen to report a failure. That is a fact of the session, so one sentence for
 * each is enough: of its newest pass that nothing else shows what it would show.
 */
function passesNotCounted({ testRuns }: RecordedRun, configuration: NamedTestRun["configuration"]): readonly AddedContext[] {
  const own = testRuns.filter(({ run }) => run.intended.configuration === configuration);
  const shownElsewhere = ({ run: { intended } }: MadeTestRun): boolean => own.some(({ run, shown }) => run.intended.command === intended.command && run.intended.state?.commit === intended.state?.commit && testRunEvidence(run, shown).shows !== "nothing");
  const waiting = own.filter((one) => !shownElsewhere(one) && consult(NEEDS_A_FAILURE, one, [], "never").length > 0);
  return [...Map.groupBy(waiting, ({ run }) => run.session).values()].flatMap((ofOne) => { const last = ofOne.at(-1); return last === undefined ? [] : consult(NEEDS_A_FAILURE, last, [], "never"); });
}
