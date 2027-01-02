// What the rules of `domain/report/` say.
import { withDecimals } from "../../core/numbers.ts";
import { counted } from "../../core/text/count.ts";
import { wholeMinutes } from "../../core/time.ts";
import type { FactsIn } from "../../domain/declared.ts";
import type { rules } from "../../domain/report/rules.ts";
import type { Wordings } from "../wording.ts";

type Facts = FactsIn<typeof rules>;

// ---- the landings, the account of the time and the scorecard

const minutes = (number: number): string => `${withDecimals(1, number)} min`;
const hours = (seconds: number): string => `${withDecimals(1, seconds / 3600)} h`;
/** Each of the names with the number that belongs to it. */
const each = (names: readonly string[], times: readonly string[]): string => names.map((name, i) => `${name} (${times[i] ?? ""})`).join(", ");

const ENDED: { readonly [Ended in Facts["length-of-the-run-is-told"]["ended"]]: string } = {
  "finished": "when it was finished",
  "abandoned": "when it was given up",
  "not-yet": "so far",
};

type Scored = Facts["scorecard-figure-is-told"];
/** Each figure of the scorecard: what it measures, and how its number reads. */
const SCORED: { readonly [Figure in Scored["figure"]]: readonly [is: string, reads: (number: number) => string] } = {
  "answers-of-the-principal": ["Questions the principal answered since the plan was approved", String],
  "agents-after-the-release": ["Time from the yes to the release to the last start of an agent", (number) => `${number} min`],
  "slowest-landing": ["The slowest landing, from ready to landed", (number) => `${Number(withDecimals(1, number))} min`],
  "wait-for-the-principal": ["Time those questions stood open, added up", (number) => `${Math.round(number)} min`],
  "questions-put": ["Questions put to the principal since the plan was approved", String],
  "questions-open": ["Time in which at least one of them stood open", (number) => `${Math.round(number)} min`],
};
const MET: { readonly [Met in Exclude<Scored["met"], "no-target">]: string } = { yes: "met", no: "missed" };

const FIGURES: { readonly [Figure in Facts["figures-are-not-recorded"]["figures"][number]]: string } = {
  "landings-are-told": "the landings",
  "landing-times-are-told": "the time landings took",
  "landing-checks-are-told": "the tests run on the merges",
  "actions-by-hand-are-told": "what was done by hand",
  "length-of-the-run-is-told": "the approval of the plan, which the length of the run is counted from",
  "returns-are-told": "the landings sent back",
  "review-to-last-fix-is-told": "the time from the first review to the last fix",
  "full-test-runs-are-told": "the runs of all the tests",
  "waits-for-room-are-told": "the waits for room on the machine",
  "work-against-the-plan-is-told": "the time at work against the plan",
  "questions-answered-are-told": "the questions the principal answered",
  "decisions-are-told": "the decisions",
  "actions-asked-for-are-told": "what bionic asked for",
  "late-answers-are-told": "the ends of turns",
  "time-of-the-agents-is-told": "the time of the agents",
  "halts-are-told": "the halts",
  "answers-of-the-principal": "how many questions the principal answered",
  "agents-after-the-release": "agents started after the yes to the release",
  "slowest-landing": "the slowest landing",
  "wait-for-the-principal": "how long the principal took",
  "questions-put": "how many questions were put",
  "questions-open": "how long questions stood open",
};

export const wordings: Wordings<Facts> = {
  "report-is-of-one-run": ({ why, runs }) => (why === "none"
    ? "This project has no run to report on: none is open and none was closed. Name a run of this project, or begin one."
    : `This project has several open runs and none was named: ${runs.join(", ")}. Name the one the report is to be of.`),

  "landings-are-told": ({ landed, byHand, returned }) =>
    `${counted(landed, "task")} landed${byHand === 0 ? "" : `, ${byHand} of them by hand`}. ${counted(returned, "landing was", "landings were")} sent back.`,
  "landing-times-are-told": ({ median, threeQuarters, slowest, slowestTask, queued, checked, reworked }) =>
    `From ready to landed it took ${minutes(median)} as the median and up to ${minutes(threeQuarters)} for three quarters of them. The slowest took ${minutes(slowest)} (${slowestTask}). `
    + `As medians of their own, ${minutes(queued)} went into waiting in the queue, ${minutes(checked)} into tests and ${minutes(reworked)} into work done again.`,
  "landing-checks-are-told": ({ passed, failed, nothing, passedAfterFailing }) =>
    `Of the test runs on the merges ${passed} passed, ${failed} failed and ${nothing} showed nothing. ${counted(passedAfterFailing, "commit")} passed after a failure with nothing changed, which a test that cannot be relied on would do.`,
  "landing-is-told": ({ task, at, minutes: all, queued, checked, reworked, returned }) =>
    `${task} landed at ${at} after ${minutes(all)}: ${minutes(queued)} in the queue, ${minutes(checked)} in tests, ${minutes(reworked)} worked on again. It was sent back ${counted(returned, "time")}.`,
  "landing-by-hand-is-told": ({ task, at }) => `${task} landed at ${at} by hand, so its time from ready to landed is not known.`,
  "actions-by-hand-are-told": ({ total, landings, overrides, waivers, halts, moreTime, takenOver, others }) => {
    const kinds: readonly (readonly [number, string])[] = [
      [landings, counted(landings, "landing")], [overrides, counted(overrides, "refusal let through", "refusals let through")], [waivers, counted(waivers, "waiver")], [halts, counted(halts, "halt")],
      [moreTime, `more time for an agent ${counted(moreTime, "time")}`], [takenOver, counted(takenOver, "agent taken over", "agents taken over")], [others.length, `${others.length} recorded as done by hand`],
    ];
    const said = kinds.flatMap(([number, words]) => (number === 0 ? [] : [words])).join(", ");
    return `${counted(total, "action")} by hand: ${said}.${others.map((one) => `\n- ${one}`).join("")}`;
  },

  "length-of-the-run-is-told": ({ seconds, ended }) => `The run has taken ${hours(seconds)} from the approval of its plan, ${ended === "not-yet" ? "" : "which is counted to "}${ENDED[ended]}.`,
  "returns-are-told": ({ returned, reasons, times, seconds, reworkedSeconds }) => (returned === 0
    ? "No landing was sent back."
    : `${counted(returned, "landing was", "landings were")} sent back: ${each(reasons, times.map((number, i) => `${number}, ${hours(Number(seconds[i]))}`))}. Until each was ready again took ${hours(reworkedSeconds)}, added up.`),
  "review-to-last-fix-is-told": ({ seconds, fixes }) => (fixes === 0
    ? "No task that mends what a review found has landed since the first review."
    : `From the first review to the last fix took ${hours(seconds)}. ${counted(fixes, "task")} that mend what a review found have landed.`),
  "full-test-runs-are-told": ({ passed, failed, seconds }) => `Of the runs of all the tests ${passed} passed and ${failed} failed. They took ${wholeMinutes(seconds)} min together.`,
  "waits-for-room-are-told": ({ seconds }) => `Tasks waited ${hours(seconds)} for room on the machine. That is the waits added up, not hours of the clock.`,
  "work-against-the-plan-is-told": ({ landed, tasks, seconds, minutes: whole, planned }) => (tasks === 0
    ? `${counted(landed, "task")} landed, and for none of them is both known: how long it was worked on, and the minutes it has in a plan that can be read.`
    : `${counted(tasks, "landed task")} took ${whole} min of work against the ${planned} min the plan gave${planned === 0 ? "" : `, which is ${withDecimals(2, seconds / 60 / planned)} of it`}.`),
  "questions-answered-are-told": ({ answered, seconds }) => `The principal answered ${counted(answered, "question")} since the plan was approved. They stood open for ${wholeMinutes(seconds)} min, added up.`,
  "decisions-are-told": ({ ruled, asRecommended, otherwise, byTheOrchestrator }) =>
    `${counted(ruled, "decision was", "decisions were")} ruled since the plan was approved: ${asRecommended} as recommended, ${otherwise} another way, ${byTheOrchestrator} by the orchestrator.`,
  "actions-asked-for-are-told": ({ told, actions, times }) => `bionic told the orchestrator ${counted(told, "time")} that something waits to be done: ${each(actions, times)}.`,
  "late-answers-are-told": ({ ended, late }) => `${counted(ended, "turn")} ended while the run was open. At ${late} of them bionic's checks ran out of time.`,
  "time-of-the-agents-is-told": ({ agents, seconds }) => `${counted(agents, "agent")} worked for the run, for ${hours(seconds)} added up.`,
  "halts-are-told": ({ halts, seconds }) => `${counted(halts, "halt")} of the principal's held the run still for ${wholeMinutes(seconds)} min.`,

  "scorecard-figure-is-told": ({ figure, measured, task, bound, target, met }) => {
    const [is, reads] = SCORED[figure];
    return `${is}: ${reads(measured)}${task === "" ? "" : ` (${task})`}. ${met === "no-target" ? "It has no target, for it is the principal's own." : `The target is ${bound} ${reads(target)}: ${MET[met]}.`}`;
  },
  "figures-are-not-recorded": ({ figures }) => `The record of this run holds nothing of: ${figures.map((figure) => FIGURES[figure]).join("; ")}.`,
};
