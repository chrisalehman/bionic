// What the tool that gives the status report says, beside what a rule says: where a run stands, and after it each value a report of the run
// may state, with what it measures and in what unit. Each has its words in a table that is typed by the names of the values, so that none
// can be worked out and left unsaid. The words of the answer to the principal are Claude's, and its figures are from here.
import { short } from "../../core/text/commit.ts";
import { counted } from "../../core/text/count.ts";
import { itemized, listed } from "../../core/text/lists.ts";
import type { TaskId } from "../../core/ids.ts";
import { type Timestamp, wholeMinutes } from "../../core/time.ts";
import type { TaskStart, TaskWait } from "../../domain/admission/types.ts";
import type { AddedFor, Amount, CriteriaCount, GoalReading, GoalState, Held, HeldQuestion, Measured, OpenCause, RunSheet, SaidByPrincipal, StatusReport, ThemeReading, UnjoinedAgent } from "../../domain/report/types.ts";
import type { NotCounted, TaskState } from "../../domain/run/types.ts";
import type { RunEntry } from "../../formats/records/run-record.ts";
import type { Wordings } from "../wording.ts";

type Lines = { readonly lines: readonly string[] };
export type Facts = {
  readonly "report-in-one-line": Lines;
  readonly "report-stands": Lines;
  /** What the run does not have yet that it is asked for before it goes on to this step. The rules that ask for it say after this what it is. */
  readonly "report-needs": { readonly step: number; readonly asked: number; readonly missing: number };
  readonly "report-figures": Lines;
  /** What could not be read, so that nothing said of it is taken for the whole. */
  readonly "report-not-whole": Lines;
};
const inLines = ({ lines }: Lines): string => lines.join("\n");
export const wordings: Wordings<Facts> = {
  "report-in-one-line": inLines,
  "report-stands": inLines,
  "report-needs": ({ step, asked, missing }) => (missing === 0
    ? `Step ${step} could be taken now: ${asked === 0 ? "nothing more is asked" : `all of the ${counted(asked, "thing")} it asks are there`}.`
    : `Step ${step} is the next, and it lacks ${missing} of the ${counted(asked, "thing")} it asks:`),
  "report-figures": inLines,
  "report-not-whole": ({ lines }) => `bionic could not read all of it, so this report lacks what follows from it:\n${lines.map((line) => `- ${line}`).join("\n")}`,
};

/** What could not be read of what a report rests on, or is not there. */
export type Lack =
  | { readonly of: "plan" | "requirements" | "design"; readonly file: string }
  | { readonly of: "brief"; readonly agent: string }
  | { readonly of: "faults"; readonly faults: number }
  | { readonly of: "session"; readonly session: string }
  /** A session started an agent the harness gave no id of. */
  | { readonly of: "agent"; readonly session: string; readonly at: Timestamp };
export function lackSaid(lack: Lack, { when }: Pick<ReportWords, "when">): string {
  switch (lack.of) {
    case "plan": return `the plan of the run is not there: ${lack.file}`;
    case "design": return `the design is not there, so a criterion that stands there alone is left out: ${lack.file}`;
    case "brief": return `the brief of the agent ${lack.agent} cannot be read, so what it is to do and when it reports is not known`;
    case "requirements": return `the requirements are not there: ${lack.file}`;
    case "faults": return `the plan has ${counted(lack.faults, "fault")}, and a task or a setting with one is left out`;
    case "session": return `the record of the session ${lack.session} is damaged, so an agent it holds may be missing`;
    case "agent": return `an agent that the session ${lack.session} started ${when(lack.at)} was reported without its id, so it stands in no list here`;
  }
}

/** What the lines are written with, beside the values themselves. */
export interface ReportWords {
  /** A moment in the machine's own zone. */
  readonly when: (at: Timestamp) => string;
  /** What a task does, in the plan's words. Null for one the plan no longer has. */
  readonly does: (task: TaskId) => string | null;
  /** The sentence the requirements open a section with. Null where it opens with none. */
  readonly opens: (theme: string) => string | null;
}
type WordsOf<Values> = { readonly [Name in keyof Values]: (value: Values[Name], words: ReportWords) => readonly string[] };
function linesOf<Values extends object>(values: Values, table: WordsOf<Values>, words: ReportWords): readonly string[] {
  const lines: string[] = [];
  for (const name in table) lines.push(...table[name](values[name], words));
  return lines;
}

// ---- small words

const minutes = (number: number): string => `${Number(number.toFixed(1))} min`;
const inMinutes = (seconds: number): string => minutes(wholeMinutes(seconds));
const percent = (share: number | null): string => (share === null ? "not known" : `${share}%`);
const amount = ({ tasks, minutes: planned }: Amount): string => `${counted(tasks, "task")}, ${minutes(planned)}`;
/** A value, and after the dash what it measures and in what unit. */
const figure = (name: string, value: string, what: string): readonly string[] => [`${name}: ${value} — ${what}`];
const PLANNED = "minutes are those the plan gives its tasks, never time on the clock";

// ---- where it stands

export const STATE_OF_TASK: { readonly [Is in TaskState["is"]]: string } = { pending: "not begun", working: "at work", ready: "waits to land", returned: "came back from its landing", landed: "landed", dropped: "dropped" };
const QUEUE = "waiting to land";

const DEPENDENCY: { readonly [On in Exclude<Extract<TaskWait, { readonly for: "dependency" }>["dependency"]["on"], "task" | "approval" | "outside">]: string } = {
  "earlier-steps": "every task of the steps before its own", "full-test-run": "a full test run that passes", "reviews": "the reviews the plan asks for", "code": "the tasks that write code", "merge": "the merge",
};
function waitSaid(wait: TaskWait): string {
  switch (wait.for) {
    case "file": return `${wait.task}, which may write ${wait.path} too`;
    case "decision": return `the ruling on ${wait.decision}`;
    case "full-test-run": return "the full test run that is due or under way";
    case "halt": return "the end of the halt";
    case "dependency": {
      const { dependency: on, tasks } = wait;
      const of = tasks.length === 0 ? "" : ` (${tasks.join(", ")})`;
      return on.on === "task" ? on.task : on.on === "approval" ? `the principal's approval of ${on.name}` : on.on === "outside" ? `something outside the run: ${on.name}` : `${DEPENDENCY[on.on]}${of}`;
    }
  }
}
function startsSaid(next: readonly TaskStart[]): readonly string[] {
  const { free = [], held = [] } = Object.groupBy(next, ({ waits }) => (waits.length === 0 ? "free" : "held"));
  return [`Tasks that may start now: ${listed(free.map(({ task }) => task))}`, ...itemized("Tasks that wait", held.map(({ task, waits }) => `${task} waits for ${[...new Set(waits.map(waitSaid))].join("; ")}`))];
}

function unjoinedSaid(one: UnjoinedAgent, when: ReportWords["when"]): string {
  const start = one.stop === "listed" ? one.entry : one;
  const [what, stop] = one.stop === "listed"
    ? [`${one.entry.name ?? one.entry.agentCall}, started for ${one.entry.task ?? "no task"}`, `bionic's tool agent_request-stop, agent ${one.entry.name ?? one.entry.agentCall}`]
    : [`the agent ${one.agent}, which may be that of ${one.mayBe.join(" or ")}`, `bionic's tool agent_stop-unlisted, agent ${one.agent}`];
  return `${what} ${when(start.at)}: bionic cannot tell which agent works under that start, so whatever needs to know who it is is refused it. Have it stopped with ${stop}, then start its work again.`;
}

const STATE: { readonly [Is in OpenCause["state"]]: string } = { "undecided": "nobody decided on it", "asked": "the principal is asked about it", "to-fix": "to be fixed", "deferred": "left for later" };

function fullTestRunSaid(due: StatusReport["fullTestRunDue"]): readonly string[] {
  const [is, ...more] = ((): readonly string[] => {
    if (due.due === "not-known") return ["whether one is due is not known, because git did not say what stands on the working branch"];
    if (due.due) {
      const since = due.landed === null ? "" : `, ${counted(due.landed, "commit")} after the ${due.last === null ? "one the run began on" : "last one that gave a result"}`;
      return [`due now, on the commit ${short(due.commit)}${since}, ${due.because === "landings" ? "for as much has landed as the plan lets land between two" : "for nothing else can go on"}. Check that commit out and type this command, to the letter:`, due.command];
    }
    return [NOT_DUE[due.why]];
  })();
  return [`Full test run: ${is}`, ...more];
}
const NOT_DUE: { readonly [Why in Extract<StatusReport["fullTestRunDue"], { readonly due: false }>["why"]]: string } = {
  "ran-here": "not due, for the head of the working branch has a result", "under-way": "one is under way", "no-landing-since": "not due, for no code landed since the last one passed", "later": "not due yet",
  "never": "never, by the plan", "no-command": "none can be made, because the project has no command for one",
};

/** What an entry with the principal's name on it says, and how what it did is taken back. */
type Directed = Extract<RunEntry["entry"], { readonly direction: unknown }>;
type DirectedBy = { readonly [Kind in Directed["kind"]]: Extract<Directed, { readonly kind: Kind }> };
type SaidAs = { readonly [Kind in keyof DirectedBy]: (entry: DirectedBy[Kind]) => readonly [says: string, undo: string] };
const WITHDRAWN_ALREADY = "giving again what it took back";
const DIRECTED: SaidAs = {
  "orchestrator-named": ({ session }) => [`the session ${session} directs the run`, "bionic's tool run_bind or run_resume, in the session that is to direct it"],
  "setting-chosen": ({ setting, value }) => [`the setting ${setting} is ${value}`, "bionic's tool run_set, with undo"],
  "setting-withdrawn": ({ setting }) => [`the choice of the setting ${setting} is taken back`, WITHDRAWN_ALREADY],
  "approval-given": ({ of, early }) => (early ? [`approval of ${of} in advance`, "bionic's tool standing_withdraw"] : [`approval of ${of}`, "bionic's tool approval_record, with undo"]),
  "approval-withdrawn": ({ of, early }) => [`the approval of ${of}${early ? " in advance" : ""} is taken back`, WITHDRAWN_ALREADY],
  "decision-ruled": ({ decision, ruling }) => [`ruling on ${decision}: ${ruling}`, "another decision, put with bionic's tool decision_put"],
  "standing-ruling-given": ({ ruling, words }) => [`standing ruling ${ruling}: “${words}”`, "bionic's tool standing_withdraw"],
  "standing-ruling-withdrawn": ({ ruling }) => [`the standing ruling ${ruling} is taken back`, WITHDRAWN_ALREADY],
  "waiver-given": ({ of, commit, reason }) => [`waiver of ${of} at ${short(commit)}, because ${reason}`, "nothing, and it need not be: once what it let go is shown after all, nothing rests on it"],
  "halt-given": ({ words }) => [`halt: “${words}”`, "bionic's tool run_continue"],
  "halt-ended": () => ["the halt is ended", "bionic's tool run_halt"],
  "instruction-given": ({ instruction, words, task, agent }) => [`instruction ${instruction} to ${task ?? agent ?? "every agent"}: “${words}”`, "bionic's tool instruction_withdraw"],
  "instruction-ended": ({ instruction, how }) => (how === "withdrawn" ? [`the instruction ${instruction} is taken back`, WITHDRAWN_ALREADY] : [`the instruction ${instruction} has its home and binds all the same`, "bionic's tool instruction_withdraw, which takes back the instruction itself"]),
  "open-question-closed": ({ question, how, reason }) => [`the question ${question} is closed, ${how === "answered" ? "with its answer" : "for it needs no answer any more"}${reason === null ? "" : `: ${reason}`}`, "asking it again, with the tool that asked it"],
  "override-given": ({ key, commit }) => [`${key.rules.join(", ")} passed over once, for one ${key.action.kind} at ${short(commit)}`, "nothing: it let one action through, and holds for no other"],
  "standing-permission-given": ({ permission, action, object }) => [`standing permission ${permission}: ${action} on ${object}`, "bionic's tool standing_withdraw"],
  "standing-permission-withdrawn": ({ permission }) => [`the standing permission ${permission} is taken back`, WITHDRAWN_ALREADY],
  "allowance-raised": ({ allowance, to }) => [`the limit ${allowance} is raised to ${to}`, "nothing: a limit that was raised is never lowered, so put what is to hold instead to the principal"],
  "action-permitted": ({ action, object }) => [`${action} on ${object} is permitted`, "nothing, once it is done: what was done is undone by hand"],
  "criterion-test-changed": ({ criterion, from, to }) => [`${criterion} is shown by ${to} and not by ${from}`, "bionic's tool criterion_set-test, with the test before it"],
  "task-dropped": ({ task, reason }) => [`${task} is dropped, because ${reason}`, "starting the task again, with bionic's tool task_start"],
  "cause-resolved": ({ cause, resolution, reason }) => [`finding ${cause} of a review: ${resolution}, because ${reason}`, "another word on it, with bionic's tool finding_resolve"],
};
const isDirected = (entry: RunEntry["entry"]): entry is Directed => "direction" in entry;
const saidAs = <Kind extends keyof DirectedBy>(entry: { readonly kind: Kind } & DirectedBy[Kind]): readonly [says: string, undo: string] => DIRECTED[entry.kind](entry);
const HOW: { readonly [How in NonNullable<Directed["direction"]>["how"]]: string } = { "waiting-reply": "by a reply that was waited for", "typed-command": "by a command they typed", "permission-prompt": "by a yes at the permission prompt" };
const NOT_COUNTED: { readonly [Why in NotCounted["why"]]: string } = {
  "names-nothing": "it is about something the run does not hold", "not-known": "it names a step or a limit there is none of", "reply-not-shown": "its question never stood whole in front of the principal", "stands-already": "the matter was settled before it",
};
function saidByPrincipal({ entry: { at, entry }, notCounted }: SaidByPrincipal, { when }: ReportWords): string {
  if (!isDirected(entry) || entry.direction === null) return `${when(at)}: ${entry.kind}`;
  const [says, undo] = saidAs(entry);
  return `${when(at)}, ${HOW[entry.direction.how]}: ${says}. ${notCounted === null ? `Undone by ${undo}` : `It counts for nothing, because ${NOT_COUNTED[notCounted]}`}.`;
}

const criteriaIn = (criteria: StatusReport["criteria"], is: (typeof SHOWN)[number][0]): readonly string[] => [...criteria].flatMap(([id, state]) => (state.is === is ? [id] : []));
const SHOWN = [["not-shown", "nothing shows"], ["failed", "what was recorded failed for"], ["refuted", "a review refuted"], ["waived", "the principal let go"], ["shown", "shown are"]] as const;

/** In the order they are told. The run and the moment stand above them, and what the next step lacks is told by the rules that ask for it. */
const STANDS: WordsOf<Omit<StatusReport, "run" | "at" | "needs">> = {
  step: (step) => [`Step: ${step}`],
  halt: (halt, { when }) => (halt === null ? [] : [`Halted since ${when(halt.at)}: “${halt.words}”. No task and no test run starts until the principal ends the halt.`]),
  tasks: (tasks, { does, when }) => itemized("Tasks", [...tasks].map(([id, state]) => `${id} · ${STATE_OF_TASK[state.is]}${state.is === "landed" ? ` ${when(state.landed.at)}` : state.is === "dropped" ? `: ${state.dropped.reason}` : state.is === "returned" ? `: ${state.returned.reason}` : ""} · ${does(id) ?? "the plan has it no longer"}`)),
  next: startsSaid,
  agents: (agents, { when }) => itemized("Agents at work", agents.map(({ name, agentCall, role, task, at }) => `${name ?? agentCall} · ${role ?? "no role named"} · ${task ?? "no task"} · started ${when(at)}`)),
  unjoined: (agents, { when }) => (agents.length === 0 ? [] : itemized("Agents that bionic cannot tell who they are", agents.map((one) => unjoinedSaid(one, when)))),
  queue: (queue) => itemized(`Tasks ${QUEUE}, in their order`, queue.map(({ task, prepared }) => (prepared === null ? task : `${task}, whose landing is prepared at ${short(prepared.commit)}`))),
  criteria: (criteria) => {
    const parts = SHOWN.flatMap(([is, says]) => { const ids = criteriaIn(criteria, is); return ids.length === 0 ? [] : [`${says} ${ids.join(", ")}`]; });
    return [`Criteria: ${criteria.size === 0 ? "the design names none" : `${criteriaIn(criteria, "shown").length} of ${criteria.size} shown. ${parts.join("; ")}`}`];
  },
  causes: (causes) => itemized("What the reviews found that is open", causes.map(({ name, told, state }) => `${name}: ${told} · ${STATE[state]}`)),
  lastFullTestRun: (run, { when }) => [`Last full test run: ${run === null ? "none gave a result" : `it ${run.passed ? "passed" : "failed"} on the commit ${short(run.commit)}, ${when(run.at)}`}`],
  fullTestRunDue: fullTestRunSaid,
  // Each stands among the figures, with what it holds back.
  questions: (questions) => [`Questions open to the principal: ${questions.length}`],
  saidByPrincipal: (said, words) => itemized("Recorded under the principal's name", said.map((one) => saidByPrincipal(one, words))),
};
export const standsSaid = ({ run, at, needs: _, ...values }: StatusReport, purpose: string | null, words: ReportWords): readonly string[] =>
  [`The run ${run}, ${words.when(at)}.`, ...(purpose === null ? [] : [`What it is for: ${purpose}`]), ...linesOf(values, STANDS, words)];

// ---- the figures

const ADDED: { readonly [Why in AddedFor]: string } = { "finding": "for what a review found", "approved-change": "by a change the principal approved", "own-call": "by the orchestrator's own call" };
function addedSaid(added: RunSheet["addedFor"], { does }: ReportWords): readonly string[] {
  return added === null ? [] : itemized("Added tasks by their reason", added.map(({ task, because }) => `${task} · ${ADDED[because]} · ${does(task) ?? "the plan has it no longer"}`));
}

function heldSaid(held: Held): string {
  switch (held.is) {
    case "nothing": return "it holds nothing back";
    case "step": return `it holds step ${held.step} back`;
    case "change": return `it holds the change to the ${held.to} back`;
    case "work": return `it holds ${[...held.tasks, ...held.ends.map((end) => `the ${end}`)].join(", ")} back`;
  }
}
export function heldQuestionSaid({ wait, holds, blocks }: HeldQuestion, { when }: ReportWords): string {
  const waits = wait.waitsOn === "principal" ? blocks ? "it waits on the principal" : "it waits on the principal, and the run goes on" : wait.waitsOn === "entry" ? `it waits on ${wait.kind} in the run's record, not on the principal` : `nothing waits for it since ${wait.settledBy}: close it with bionic's tool question_close`;
  return `“${wait.question.words}” (${wait.question.question}, put ${when(wait.question.at)}): ${heldSaid(holds)}; ${waits}`;
}

const GOAL: { readonly [Is in GoalState]: string } = { "met": "met", "not-met": "not met", "on-course": "on course", "not-measured": "not measured" };
function measuredSaid(by: Measured): string {
  switch (by.in) {
    case "manual-actions": return `${counted(by.count, "thing")} done by hand`;
    case "landings": return `${minutes(by.minutes)} from ready to landed, the median of ${counted(by.landings, by.ofOneFile ? "landing of one file" : "landing", by.ofOneFile ? "landings of one file" : "landings")}`;
    case "full-test-run": return `the newest full test run took ${minutes(by.minutes)}, on the commit ${short(by.commit)}`;
    case "record": return `by the result ${by.file} gives`;
    case "test-file": return `by ${by.file} on the commit ${short(by.commit)}`;
  }
}
const UNMEASURED: { readonly [Why in Extract<GoalReading, { readonly is: "not-measured" }>["why"]]: string } = { "no-target": "the plan gives it no target", "nothing-yet": "there is nothing to measure yet", "no-time": "the time it took is not known" };
const goalSaid = (one: GoalReading): string => `${one.theme}${one.measure === null ? "" : `, measured by ${one.measure}`}: ${
  one.is === "unreadable" ? `it cannot be read from “${one.readFrom ?? "nothing"}”` : one.is === "not-measured" ? `not measured, for ${UNMEASURED[one.why]}` : `${GOAL[one.is]}, ${measuredSaid(one.measured)}`}`;

const countSaid = ({ of, shown, waived }: CriteriaCount, what: string): string => (of === 0 ? "" : `, ${shown} of ${of} ${what}${waived === 0 ? "" : ` and ${waived} let go`}`);
const themeSaid = ({ theme, is, shown, byPrincipal, open }: ThemeReading, { opens }: ReportWords): string => {
  const opening = theme === null ? null : opens(theme);
  return `${theme ?? "the whole run"}: ${GOAL[is]}${countSaid(shown, "shown")}${countSaid(byPrincipal, "seen by the principal")}${open.length === 0 ? "" : `, open in ${open.join(", ")}`}${opening === null ? "" : ` · ${opening}`}`;
};

const STEP = { done: "done", running: "under way", pending: "not begun" } as const;

function forecastSaid(forecast: RunSheet["forecast"], { when }: ReportWords): readonly string[] {
  const what = "how long the plan said the run would take from its approval, and when that ends";
  return figure("Forecast", forecast === null ? "none, for the plan is not approved" : `${minutes(forecast.minutes)}, ends ${when(forecast.ends)}, ${forecast.by === "plan" ? "by the plan's own forecast" : "by the minutes of its tasks, for it states no forecast"}`, what);
}
function expectedSaid(end: RunSheet["expectedEnd"], { when }: ReportWords): readonly string[] {
  const what = "when the run is expected to end";
  if (end.is === "ended") return figure("Expected end", `it ended ${when(end.at)}`, what);
  if (end.is === "not-known") return figure("Expected end", end.why === "circle" ? "not known, for tasks wait for each other in a circle" : "not known, for the plan is not approved", what);
  const by = end.measuredBy;
  return [
    ...figure("Expected end", when(end.at), `${what}, ${by === null ? "with each task at the minutes its plan gives it, for too few tasks landed to measure by" : `measured by ${counted(by.tasks, "landed task")} that took ${minutes(by.minutes)} where the plan gave them ${minutes(by.planned)}`}`),
    ...figure("Expected end at the planned minutes", when(end.atPlannedMinutes), "the same with nothing measured"),
    ...figure("What that end takes for answered now", end.ifAnswered.length === 0 ? "nothing" : end.ifAnswered.map(({ words }) => `“${words}”`).join(", "), "the later the principal answers it, the later the run ends"),
  ];
}
function lineSaid(line: RunSheet["longestLine"]): readonly string[] {
  return figure("Longest line", line.is === "circle" ? `${line.tasks.join(", ")} wait for each other in a circle, so none can start` : line.tasks.length === 0 ? "no task is open" : `${line.tasks.join(", then ")}: ${minutes(line.minutes)}`, `the open tasks that can only go one after another and take longest; ${PLANNED}`);
}

const SHEET: WordsOf<RunSheet> = {
  release: (release) => [`Release: ${release ?? "the plan names none"}`],
  steps: (steps) => itemized("Steps", steps.map(({ step, is, tasks }) => `${step} · ${STEP[is]} · ${counted(tasks, "task")}`)),
  approvedAt: (at, { when }) => figure("Plan approved", at === null ? "no" : when(at), "when the principal approved the plan first"),
  forecast: forecastSaid,
  elapsed: (passed) => figure("Time since the approval", passed === null ? "none" : minutes(passed), "on the clock, the time it waited on the principal included"),
  forecastPassed: (share) => figure("Forecast passed", percent(share), "the share of the forecast that has passed on the clock"),
  forecastUsed: (share) => figure("Forecast used", percent(share), "the same without the time the run waited on the principal; the pace is this beside the share of the work that landed"),
  planned: (planned) => figure("Planned", planned === null ? "not known, for no copy of the approved plan can be read" : amount(planned), `the tasks the plan had when it was approved; ${PLANNED}`),
  added: (added) => figure("Added", added === null ? "not known, for no copy of the approved plan can be read" : amount(added), "the tasks added since, in planned minutes"),
  addedFor: addedSaid,
  dropped: (dropped) => figure("Dropped", amount(dropped), "the tasks given up, in planned minutes"),
  landed: (landed) => figure("Landed", amount(landed), "the tasks whose work is on the working branch, in planned minutes"),
  landedShare: (share) => figure("Work landed", percent(share), "the share of the planned minutes of every task that was not dropped"),
  left: (left) => figure("Left", amount(left), "the tasks neither landed nor dropped, in planned minutes"),
  lastLandingAt: (at, { when }) => figure("Last landing", at === null ? "none" : when(at), "when a task landed last"),
  atOnce: (atOnce) => figure("Tasks at once", atOnce === null ? "none was at work" : `${atOnce.median} as the median, ${atOnce.most} at most`, "how many were at work at the same time, over the time any was"),
  timeTaken: ({ tasks, minutes: took, planned }) => figure("Time the landed tasks took", `${minutes(took)} for ${counted(tasks, "task")} the plan gave ${minutes(planned)}`, "from each start to its landing or its drop, added up"),
  notTimed: (tasks) => (tasks === 0 ? [] : figure("Landed without a start", counted(tasks, "task"), "the record shows no start of them, so their time is not known")),
  longestLine: lineSaid,
  expectedEnd: expectedSaid,
  reviews: ({ passed, failed, notCovered, notRead, atWork }) => figure("Reviews", `${passed} passed, ${failed} failed, ${notCovered} with code landed since, ${notRead} not made or not readable, ${atWork} at work`, "each question of the reviews once, by where it stands at the head of the working branch"),
  openCauses: (causes) => figure("Open findings", String(causes), "what the reviews found that nobody fixed, refuted or let go"),
  manualActions: (actions) => figure("Done by hand", String(actions), "what was recorded as done outside bionic's tools"),
  questions: (questions, words) => itemized("Questions open to the principal", questions.map((one) => heldQuestionSaid(one, words))),
  goals: (goals) => itemized("Goals of the plan", goals.map(goalSaid)),
  themes: ({ themes, byTheirNumber, toTheFirst, toNone }, words) => [
    ...itemized("Sections of the requirements", themes.map((one) => themeSaid(one, words))),
    ...(byTheirNumber.length === 0 ? [] : [`Criteria that name no requirement, counted by the number in their own name: ${byTheirNumber.join(", ")}`]),
    ...(toTheFirst.length === 0 ? [] : [`Criteria that serve several requirements, counted for the first: ${toTheFirst.join(", ")}`]),
    ...(toNone.length === 0 ? [] : [`Criteria that could be counted for no requirement: ${toNone.join(", ")}`]),
  ],
  landings: ({ landed, byHand, returned, medianMinutes, threeQuartersMinutes, slowest }) => [
    ...figure("Landings", `${landed}${byHand === 0 ? "" : `, ${byHand} of them by hand`}, ${returned} sent back`, "the tasks that changed files and landed"),
    ...figure("Time of a landing", medianMinutes === null || threeQuartersMinutes === null ? "none went through the queue" : `${minutes(medianMinutes)} as the median, up to ${minutes(threeQuartersMinutes)} for three quarters of them${slowest === null ? "" : `, ${minutes(slowest.minutes)} for ${slowest.task}, the slowest`}`, "from ready to landed, for those that went through the queue"),
  ],
  time: ({ questions, halted, halts, waitingForRoom, fullTestRuns, turnEnds }) => [
    ...figure("Waited on the principal", questions === null ? "nothing was put since an approval of the plan" : `${inMinutes(questions.waitedSeconds)} for ${questions.answered} of ${counted(questions.put, "question")} answered`, "how long each question that was answered stood open since the approval, added up"),
    ...figure("Waited for room on the machine", waitingForRoom === null ? "not recorded" : inMinutes(waitingForRoom), "how long tasks waited before the machine had room for them, added up"),
    ...figure("Halted", `${inMinutes(halted)} in ${counted(halts, "halt")}`, "how long nothing was to start"),
    ...figure("Full test runs", `${fullTestRuns.passed} passed, ${fullTestRuns.failed} failed, ${inMinutes(fullTestRuns.seconds)} in all`, "those that showed a result"),
    ...figure("Ends of turns out of time", turnEnds.all === 0 ? "none recorded" : `${turnEnds.late} of ${turnEnds.all}`, "the ends of a turn whose checks were not done in time"),
  ],
};
export const sheetSaid = (sheet: RunSheet, words: ReportWords): readonly string[] => ["The figures. Each says what it measures and in what unit, and only those of one unit compare.", ...linesOf(sheet, SHEET, words)];

// ---- in one line

/** Where the run stands, as one line: how much is done, who is owed an answer, when it ends, and whether anything of it could not be read. */
export function statusLine({ run, queue, fullTestRunDue }: StatusReport, { landed, left, questions, expectedEnd, time: { turnEnds } }: RunSheet, { when }: ReportWords, lacks: readonly Lack[]): string {
  const onThePrincipal = questions.filter(({ wait }) => wait.waitsOn === "principal").length;
  const end = expectedEnd.is === "ended" ? `ended ${when(expectedEnd.at)}` : expectedEnd.is === "expected" ? `expected to end ${when(expectedEnd.at)}` : "no end expected yet";
  const [first] = queue;
  return [
    `${run}: ${landed.tasks} of ${counted(landed.tasks + left.tasks, "task")} landed`, `${counted(onThePrincipal, "question")} on the principal`, `${questions.length - onThePrincipal} on the run's own record`, end,
    ...(turnEnds.all === 0 ? [] : [`ends of turns out of time: ${turnEnds.late} of ${turnEnds.all}`]),
    ...(first === undefined ? [] : [`${first.task} lands next, ${queue.length - 1} behind it`]),
    ...(fullTestRunDue.due === true ? ["a full test run is due"] : []),
    ...(lacks.length === 0 ? [] : ["not all of it could be read"]),
  ].join(" · ");
}
