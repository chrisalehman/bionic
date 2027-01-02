// How far a run is from what it is for: each section of its requirements by the criteria that were shown, and each goal of its plan by
// what was read where the plan says it is measured.
import type { Id, TaskId } from "../../core/ids.ts";
import { nameIn } from "../../core/text/paths.ts";
import { wholeMinutes } from "../../core/time.ts";
import type { WrittenDocument } from "../../formats/documents/written-document.ts";
import { figureIn, meets, type Target, targetIn } from "../evidence/figures.ts";
import type { CriterionState } from "../evidence/types.ts";
import type { TaskRecord } from "../landing/task-record.ts";
import { type Criterion, testTypeIn } from "../plan/criteria.ts";
import { requirementsIn, type Theme, themesIn } from "../plan/documents.ts";
import { isCode } from "../plan/files.ts";
import { STEP_OF_THE_REVIEWS } from "../plan/steps.ts";
import type { Goal, Plan, Scale, Step } from "../plan/types.ts";
import type { CriteriaCount, GoalReading, LandingReport, Measured, ThemeReading, ThemeReadings } from "./types.ts";

// ---- the sections of the requirements

/** The name of a requirement as its heading or a cell gives it, without what may be written against it. */
const REQUIREMENT = /REQ-[A-Za-z0-9]+/g;
/** The number of a criterion holds the one of its requirement, as AC-2.1 is of REQ-2. */
const NUMBERED = /^AC-(.+)\.[^.]*$/;

interface Dealt extends Criterion {
  readonly of: string | null;
  readonly by: "first-of-several" | "only" | "number" | null;
}
function dealt(criterion: Criterion): Dealt {
  const [first, ...others] = criterion.cell("requirement").match(REQUIREMENT) ?? [];
  if (first !== undefined) return { ...criterion, of: first, by: others.length > 0 ? "first-of-several" : "only" };
  const [, number] = NUMBERED.exec(criterion.id) ?? [];
  return { ...criterion, of: number === undefined ? null : `REQ-${number}`, by: number === undefined ? null : "number" };
}

export interface ThemesToRead {
  readonly scale: Scale | null;
  readonly step: Step;
  /** Null where the run has no page of requirements. */
  readonly requirements: WrittenDocument | null;
  readonly plan: WrittenDocument;
  readonly criteria: readonly Criterion[];
  readonly states: ReadonlyMap<string, Pick<CriterionState, "is">>;
}
type Part = Pick<Theme, "title" | "requirements">;
const named = (requirements: readonly string[]): readonly string[] => requirements.flatMap((one) => one.match(REQUIREMENT)?.[0] ?? []);

/** A plan of one task is for one thing: the requirements that some criterion is for. */
function partsOf({ scale, requirements, plan }: ThemesToRead, criteria: readonly Dealt[]): readonly Part[] {
  if (scale === null) return [];
  if (scale !== "task") return (requirements === null ? [] : themesIn(requirements)).filter(({ title }) => title !== null);
  const written = [requirements, plan].map((page) => (page === null ? [] : named(requirementsIn(page).map(({ id }) => id)))).find((ids) => ids.length > 0);
  const served = new Set(criteria.flatMap(({ of }) => of ?? []));
  const own = written === undefined ? [...served] : [...new Set(written)].filter((id) => served.has(id));
  return own.length === 0 ? [] : [{ title: null, requirements: own }];
}

export function themeReadings(read: ThemesToRead): ThemeReadings {
  const criteria = read.criteria.map(dealt);
  const stateOf = ({ id }: Criterion): CriterionState["is"] => read.states.get(id)?.is ?? "not-shown";
  const isOpen = (one: Criterion): boolean => stateOf(one) !== "shown" && stateOf(one) !== "waived";
  const count = (of: readonly Dealt[]): CriteriaCount => ({ of: of.length, shown: of.filter((one) => stateOf(one) === "shown").length, waived: of.filter((one) => stateOf(one) === "waived").length });
  const themes = partsOf(read, criteria).map(({ title, requirements }): ThemeReading => {
    const ids = named(requirements);
    const own = criteria.filter(({ of }) => of !== null && ids.includes(of));
    const { principal = [], tests = [] } = Object.groupBy(own, ({ cell }) => (testTypeIn(cell("test-type")) === "human" ? "principal" : "tests"));
    const open = new Set(own.filter(isOpen).flatMap(({ of }) => of ?? []));
    const anyShown = own.some((one) => stateOf(one) === "shown");
    // From the reviews on what is still open is late, and before them it is only not there yet.
    const is = own.length === 0 ? "not-measured" : open.size === 0 ? "met" : read.step >= STEP_OF_THE_REVIEWS ? "not-met" : anyShown ? "on-course" : "not-measured";
    return { theme: title, is, shown: count(tests), byPrincipal: count(principal), open: ids.filter((id) => open.has(id)) };
  });
  const by = (way: Dealt["by"]): readonly string[] => criteria.filter((one) => one.by === way).map(({ id }) => id);
  return { themes, byTheirNumber: by("number"), toTheFirst: by("first-of-several"), toNone: by(null) };
}

// ---- the goals of the plan

/** What a goal may be read from. */
export interface GoalSources {
  /** What was done by hand since the plan was approved, or since the run began where it was not. */
  readonly byHand: number;
  readonly landings: LandingReport;
  /** The landings of the tasks that write one file alone. */
  readonly landingsOfOneFile: LandingReport;
  /** The newest full test run and how long it took. Null where none has a result. */
  readonly fullTestRun: { readonly commit: Id<"commit">; readonly seconds: number | null } | null;
  /** The result of each record a goal names, by the path the goal gives it. One that is not there is not in it. */
  readonly records: ReadonlyMap<string, TaskRecord["result"]>;
  /** What the newest result of each test file was, by its path. */
  readonly testFiles: ReadonlyMap<string, { readonly commit: Id<"commit">; readonly passed: boolean }>;
}

/** The tasks that write one file of the repository and no other. */
export const tasksOfOneFile = ({ tasks }: Plan): readonly TaskId[] => [...tasks.values()].filter(({ files }) => files.filter(isCode).length === 1).map(({ id }) => id);

const IN_WORDS = ["zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve", "thirteen", "fourteen", "fifteen", "sixteen", "seventeen", "eighteen", "nineteen", "twenty"];
const inDigits = (words: string): string => words.replace(/[A-Za-z0-9]+/g, (word) => (IN_WORDS.includes(word) ? String(IN_WORDS.indexOf(word)) : word));

/** Such as “under 10 min”. A goal of minutes is always one to stay under. */
function minutesTarget(measure: string): Target | null {
  const target = targetIn(inDigits(measure));
  return typeof target !== "string" && target.bound === "under" && /^(?:m|min|minutes)$/.test(target.unit) ? target : null;
}
/** A count is the most there may be, and “none” is none at all. */
function countTarget(measure: string): Target | null {
  const words = inDigits(measure.toLowerCase());
  const figure = /^(?:none|no)(?![a-z])/.test(words) ? { figure: 0, unit: "" } : figureIn(/[0-9]+/.exec(words)?.[0] ?? "");
  return figure === null ? null : { bound: "at most", ...figure };
}

type GoalResult = Exclude<GoalReading, Goal & { readonly is: "unreadable" }> extends infer One ? One extends Goal ? Omit<One, keyof Goal> : never : never;
const notMeasured = (why: "no-target" | "nothing-yet" | "no-time"): GoalResult => ({ is: "not-measured", why });
const held = (reached: boolean, measured: Measured): GoalResult => ({ is: reached ? "met" : "not-met", measured });

const RECORD = /record\/[^ ()]+\.md/;
/** The record a goal is measured by, by the path the goal gives it. Null where it names none. */
export const recordNamedBy = ({ readFrom }: Pick<Goal, "readFrom">): string | null => RECORD.exec(readFrom ?? "")?.[0] ?? null;

function readAt(goal: Goal, from: GoalSources): GoalResult | null {
  const { theme, measure, readFrom } = goal;
  const where = readFrom ?? "";
  const words = measure ?? "";
  const isOfLandings = where.includes("landing-report");
  if (where === "hand-holds" || (isOfLandings && /[Hh]and-hold/.test(`${theme} ${words}`))) {
    const target = countTarget(words);
    return target === null ? notMeasured("no-target") : held(meets(target, from.byHand), { in: "manual-actions", count: from.byHand });
  }
  if (isOfLandings) {
    const target = minutesTarget(words);
    if (target === null) return notMeasured("no-target");
    const ofOneFile = words.includes("one-file");
    const { medianMinutes: minutes, landed, byHand } = ofOneFile ? from.landingsOfOneFile : from.landings;
    return minutes === null ? notMeasured("nothing-yet") : held(meets(target, minutes), { in: "landings", minutes, landings: landed - byHand, ofOneFile });
  }
  if (where.includes("run log")) {
    if (from.fullTestRun === null) return notMeasured("nothing-yet");
    const { commit, seconds } = from.fullTestRun;
    const target = minutesTarget(words);
    if (target === null) return notMeasured("no-target");
    if (seconds === null) return notMeasured("no-time");
    const minutes = wholeMinutes(seconds);
    return held(meets(target, minutes), { in: "full-test-run", minutes, commit });
  }
  const file = recordNamedBy(goal);
  if (file !== null) {
    const result = from.records.get(file) ?? null;
    return result === null ? notMeasured("nothing-yet") : held(result === "reached", { in: "record", file });
  }
  const before = /^(.*?) §/s.exec(where)?.[1];
  if (before === undefined) return null;
  const name = nameIn(before.slice(before.lastIndexOf(" ") + 1));
  const run = [...from.testFiles].find(([path]) => nameIn(path) === name || nameIn(path).startsWith(`${name}.test.`));
  return run === undefined ? notMeasured("nothing-yet") : held(run[1].passed, { in: "test-file", file: run[0], commit: run[1].commit });
}

/** The goals of the plan in their order, each with what was read for it. */
export const goalReadings = (goals: readonly Goal[], from: GoalSources): readonly GoalReading[] =>
  goals.map((goal) => ({ ...goal, ...(readAt(goal, from) ?? { is: "unreadable" }) }));
