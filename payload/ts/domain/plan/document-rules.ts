// The rules on the three documents of a run as documents: where each stands, what its head says, and the sections it owes. What the
// tasks of a plan say is in `task-rules.ts`.
import { refuses } from "../../core/rule.ts";
import { isBlank } from "../../core/text/blanks.ts";
import { unmarked } from "../../core/text/marks.ts";
import { climbs } from "../../core/text/paths.ts";
import type { Timestamp } from "../../core/time.ts";
import { TASK_COLUMNS } from "../../formats/documents/tasks-table.ts";
import { CRITERIA_SECTIONS } from "../../formats/documents/criteria-table.ts";
import { sectionsNamed, type WrittenDocument } from "../../formats/documents/written-document.ts";
import { criteriaRows, testNamedIn, testTypeIn } from "./criteria.ts";
import { bulletsUnder, dividedInto, entriesUnder, partsNamed, requirementsIn, sectionTitled, themesIn } from "./documents.ts";
import { ifAny } from "./facts.ts";
import { OF_ALLOWANCES, readHeader } from "./header.ts";
import { STEP_OF_THE_PLAN } from "./steps.ts";
import { tasksTable } from "./tasks.ts";
import type { PlanFault } from "./types.ts";

interface OfFile {
  /** The path a refusal names. */
  readonly file: string;
}
interface OfDocument {
  readonly document: WrittenDocument;
}
type InFile = { readonly file: string };

/** What a head says of a setting, in its words. Null where it does not name it. */
const wordsOf = ({ head }: WrittenDocument, setting: string): string | null => head.stated.find(({ key }) => key === setting)?.words ?? null;
/** At the smallest scale the plan may hold all there is to say, so its documents owe less. */
const isOfWaveOrEpic = ({ head: { values: { scale } } }: WrittenDocument): boolean => scale === "wave" || scale === "epic";

// ---- where a document stands

type Place = { readonly file: string; readonly folder: string; readonly stands: "elsewhere" | "in-another-copy" };
interface StandsAt extends OfFile {
  /** The project's folder of documents. */
  readonly folder: string;
  readonly stands: "there" | Place["stands"];
}
export const documentStandsInItsFolder = refuses({
  name: "document-stands-in-its-folder",
  decides: "A document of a run stands in the project's folder of documents, the one of the main checkout and not a worktree's copy.",
  appliesTo: "file-write", override: "allowed", measuredAfresh: [],
  decide: ({ file, folder, stands }: StandsAt): Place | null => (stands === "there" ? null : { file, folder, stands }),
});

interface WrittenFrom extends OfFile {
  readonly byAgent: boolean;
  /** The worktree the write was asked from. Null where it was asked from elsewhere. */
  readonly worktree: string | null;
  /** The main checkout. */
  readonly main: string;
}
type FromWorktree = { readonly file: string; readonly worktree: string; readonly main: string };
export const planIsWrittenInTheMainCheckout = refuses({
  name: "plan-is-written-in-the-main-checkout",
  decides: "The main thread writes a plan from the main checkout. In a worktree it would stand on that worktree's branch, where no session that reads the run sees it.",
  appliesTo: "file-write", override: "allowed", measuredAfresh: [],
  decide: ({ file, byAgent, worktree, main }: WrittenFrom): FromWorktree | null => (byAgent || worktree === null ? null : { file, worktree, main }),
});

export const documentHasContent = refuses({
  name: "document-has-content",
  decides: "A document of a run is written with its content, so that it can be judged.",
  appliesTo: "file-write", override: "allowed", measuredAfresh: [],
  /** The text is null where the change cannot be applied to what the file holds. */
  decide: ({ file, text }: OfFile & { readonly text: string | null }): InFile | null => (text === null || isBlank(text) ? { file } : null),
});

// ---- the head

export const documentHasAHead = refuses({
  name: "document-has-a-head",
  decides: "A document of a run begins with a head: its settings, between two lines of `---`.",
  appliesTo: "file-write", override: "allowed", measuredAfresh: [],
  decide: ({ file, document }: OfFile & OfDocument): InFile | null => (document.faults.some(({ how }) => how === "no-head") ? { file } : null),
});

const OF_THE_RUN = ["governing-skill", "intent", "rigor", "scale"] as const;
/** Each is named. What a head says of one may be nothing, as where the work has no language. */
const OF_THE_PROJECT = ["surface_type", "language", "has_ui", "multi_agent", "deploy_target", "model_plan"] as const;
export const headHasItsSettings = refuses({
  name: "head-has-its-settings",
  decides: "The head of a document says which skill governs it, and the run's intent, rigor and scale, and names six settings of the project beside them.",
  appliesTo: "file-write", override: "allowed", measuredAfresh: [],
  /** The project's are asked only once the rest of the head is understood and the page is written from where it may be. */
  decide: ({ file, andTheProjects, document }: OfFile & OfDocument & { readonly andTheProjects: boolean }): InFile & { readonly missing: readonly string[] } | null => {
    const missing = [...OF_THE_RUN.filter((setting) => (wordsOf(document, setting) ?? "") === ""), ...(andTheProjects ? OF_THE_PROJECT : []).filter((setting) => wordsOf(document, setting) === null)];
    return ifAny(missing, { file, missing });
  },
});

type Settings = { readonly settings: readonly string[]; readonly found: readonly string[] };
/** The settings of a head a plan is read by that say nothing it may be taken for: the allowances, or the others. */
function notUnderstood(document: WrittenDocument, allowances: boolean): Settings {
  const faults = readHeader(document).faults.flatMap(({ in: at, found }: PlanFault) => (at.part === "header" && OF_ALLOWANCES.has(at.setting) === allowances ? [{ setting: at.setting, found: found ?? "" }] : []));
  return { settings: faults.map(({ setting }) => setting), found: faults.map(({ found }) => found) };
}
export const headIsUnderstood = refuses({
  name: "head-is-understood",
  decides: "A setting that takes certain words has one of them.",
  appliesTo: "file-write", override: "allowed", measuredAfresh: [],
  decide: ({ file, document }: OfFile & OfDocument): InFile & Settings | null => {
    const faults = notUnderstood(document, false);
    return ifAny(faults.settings, { file, ...faults });
  },
});
export const allowanceIsANumber = refuses({
  name: "allowance-is-a-number",
  decides: "An allowance a plan states is a whole number.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ document }: OfDocument): Settings | null => {
    const faults = notUnderstood(document, true);
    return ifAny(faults.settings, faults);
  },
});

/** A choice of the principal's over what the scale sets, as the documents of its run name it. */
export interface Chosen {
  readonly setting: string;
  readonly value: string;
  /** Who chose it. */
  readonly by: string;
  readonly day: string;
}
interface Choices {
  readonly plan: WrittenDocument;
  readonly design: WrittenDocument | null;
  /** As the run's record holds them. Of two for one setting the later counts. */
  readonly chosen: readonly Chosen[];
}
const INTERVIEW = "design-interview";
const WAIVED = "design-waived";
/** The record has the choice about the design under the design's own name, and a design has a line for it only where it was waived. */
export const choiceOf = ({ setting, value, at }: { readonly setting: string; readonly value: string; readonly at: Timestamp }): Chosen =>
  ({ setting: setting === "design" ? WAIVED : setting, value, by: "the principal", day: at.slice(0, "2026-01-01".length) });
/** A line, by the setting it names and the parts of what it says, which one space keeps apart. */
type Line = readonly [setting: string, ...said: readonly string[]];
/** The lines of a document's head that say what was chosen. None where nothing is said of it: that a design is asked for is so without a line. */
export function linesOfChoice({ setting, value, by, day }: Chosen): readonly Line[] {
  const who = ["by", by, "on", day] as const;
  if (setting === WAIVED) return value === "waived" ? [[WAIVED, ...who]] : [];
  return setting === INTERVIEW ? [[INTERVIEW, value, ...who]] : [[setting, value], [`${setting}-override`, ...who]];
}
/** What the documents say was chosen, and the document that says so. */
function saidToBeChosen({ plan, design }: Choices): readonly { readonly setting: string; readonly by: WrittenDocument }[] {
  const interview = wordsOf(plan, INTERVIEW);
  return [
    ...["regression", "rigor"].filter((setting) => wordsOf(plan, `${setting}-override`) !== null).map((setting) => ({ setting, by: plan })),
    ...(interview === null || interview === "true" ? [] : [{ setting: INTERVIEW, by: plan }]),
    ...(design === null || wordsOf(design, WAIVED) === null ? [] : [{ setting: WAIVED, by: design }]),
  ];
}
function says(document: WrittenDocument, chosen: Chosen): boolean {
  const lines = linesOfChoice(chosen);
  return lines.length > 0 && lines.every(([setting, ...said]) => wordsOf(document, setting) === said.join(" "));
}
type NotChosen = { readonly settings: readonly string[]; readonly chosen: readonly string[]; readonly by: readonly string[]; readonly on: readonly string[] };
export const settingChoiceIsRecorded = refuses({
  name: "setting-choice-is-recorded",
  decides: "A line that says the principal chose a setting is the line of the newest choice the run's record holds. Any hand can write a line, and only the principal's direction makes an entry.",
  appliesTo: "file-write", override: "allowed", measuredAfresh: [],
  decide: (choices: Choices): NotChosen | null => {
    const wrong = saidToBeChosen(choices).flatMap(({ setting, by }) => {
      const newest = choices.chosen.findLast((one) => one.setting === setting);
      return newest !== undefined && says(by, newest) ? [] : [newest ?? { setting, value: "", by: "", day: "" }];
    });
    return ifAny(wrong, { settings: wrong.map(({ setting }) => setting), chosen: wrong.map(({ value }) => value), by: wrong.map(({ by }) => by), on: wrong.map(({ day }) => day) });
  },
});

// ---- the goal and the requirements

export const documentHasAGoal = refuses({
  name: "document-has-a-goal",
  decides: "A document put to the principal has a section for its goal.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ document }: OfDocument): { readonly section: string } | null => (sectionTitled(document, "Goal") === null ? { section: "Goal" } : null),
});

type Goal = { readonly file: string; readonly wrong: "not-first" | "empty" };
export const documentOpensOnItsGoal = refuses({
  name: "document-opens-on-its-goal",
  decides: "A document of a wave or an epic has its goal as its first section, and the section says something.",
  appliesTo: "file-write", override: "allowed", measuredAfresh: [],
  decide: ({ file, document }: OfFile & OfDocument): Goal | null => {
    if (!isOfWaveOrEpic(document)) return null;
    const first = document.sections.find(({ level }) => level === 2);
    if (first === undefined || !/^Goal(?:[ \t]|$)/.test(first.title)) return { file, wrong: "not-first" };
    const saysSomething = first.lines.some(({ is, text }) => is === "prose" && !isBlank(text)) || dividedInto(document, first).length > 0;
    return saysSomething ? null : { file, wrong: "empty" };
  },
});

export const requirementSaysWhereItComesFrom = refuses({
  name: "requirement-says-where-it-comes-from",
  decides: "Each requirement says what it was asked by.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ document }: OfDocument): { readonly requirements: readonly string[] } | null => {
    const requirements = requirementsIn(document).filter(({ provenance }) => provenance === null).map(({ id }) => id);
    return ifAny(requirements, { requirements });
  },
});

const ISSUES = /^[0-9]+(?: in part)?(?:[ \t]*,[ \t]*[0-9]+(?: in part)?)*$/;
type WrongIssues = { readonly requirements: readonly string[]; readonly wrong: readonly ("place" | "words")[]; readonly found: readonly string[] };
export const requirementNamesItsIssues = refuses({
  name: "requirement-names-its-issues",
  decides: "The issues a requirement delivers stand by their numbers on the line directly after the one that says where it comes from. Lower down the line would be read as part of a criterion.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ document }: OfDocument): WrongIssues | null => {
    const wrong = requirementsIn(document).flatMap(({ id, issues }) => issues.map(({ words, inPlace }) => ({ id, words, how: inPlace ? "words" : "place" } as const)))
      .filter(({ words, how }) => how === "place" || !ISSUES.test(words));
    return ifAny(wrong, { requirements: wrong.map(({ id }) => id), wrong: wrong.map(({ how }) => how), found: wrong.map(({ words }) => words) });
  },
});

const FEWEST_THEMES = 3;
const MOST_THEMES = 6;
/** `of` is the requirement or the theme that is wrong, or how many themes there are. */
type Themes = { readonly file: string; readonly wrong: "under-none" | "in-a-list" | "no-sentence" | "count"; readonly of: string };
export const requirementsStandUnderThemes = refuses({
  name: "requirements-stand-under-themes",
  decides: "The requirements of a wave or an epic stand under three to six themes, and each theme opens on a sentence that says what the run is for in that respect.",
  appliesTo: "file-write", override: "allowed", measuredAfresh: [],
  decide: ({ file, document }: OfFile & OfDocument): Themes | null => {
    const themes = isOfWaveOrEpic(document) ? themesIn(document) : [];
    const seen = new Set<string>();
    for (const { title, requirements: [first = ""], opensOnSentence } of themes) {
      if (title === null) return { file, wrong: "under-none", of: first };
      if (/^Requirements(?:[ \t]|$)/.test(title)) return { file, wrong: "in-a-list", of: first };
      // A theme may be taken up again further down. It was introduced where it first stood.
      if (!seen.has(title) && !opensOnSentence) return { file, wrong: "no-sentence", of: title };
      seen.add(title);
    }
    return seen.size === 0 || (seen.size >= FEWEST_THEMES && seen.size <= MOST_THEMES) ? null : { file, wrong: "count", of: String(seen.size) };
  },
});

// ---- the design

/** A decision is named in a refusal by so many of its words. */
const WORDS_OF_A_NAME = 10;
export const decisionNamesWhatItServes = refuses({
  name: "decision-names-what-it-serves",
  decides: "Each decision of a design has a number and names the requirements it serves.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ document }: OfDocument): { readonly decisions: readonly string[] } | null => {
    const decisions = partsNamed(document, /Component boundaries/).flatMap((part) => bulletsUnder(document, part)).filter((words) => !/\(D[0-9]+;[^)]*\)/.test(words))
      .map((words) => unmarked(words).split(/[ \t]+/).slice(0, WORDS_OF_A_NAME).join(" "));
    return ifAny(decisions, { decisions });
  },
});

export const recordNamesItsDecision = refuses({
  name: "record-names-its-decision",
  decides: "Each decision record a design points to is named with the decision it holds.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ document }: OfDocument): { readonly records: readonly string[] } | null => {
    const records = partsNamed(document, /ADR pointers/).flatMap((part) => bulletsUnder(document, part)).flatMap((words) => {
      const [, record] = /`([^`]*adr-[^`]*)`/.exec(words) ?? [];
      return record === undefined || /\(D[0-9]+[^)]*\)/.test(words) ? [] : [record];
    });
    return ifAny(records, { records });
  },
});

export const designHasItsTableOfTests = refuses({
  name: "design-has-its-table-of-tests",
  decides: "A design has a section for how each criterion is tested. At the smallest scale the plan may hold it.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ document }: OfDocument): { readonly scale: string } | null =>
    (document.head.values.scale === "task" || sectionTitled(document, ...CRITERIA_SECTIONS) !== null ? null : { scale: document.head.values.scale ?? "" }),
});

export const rowNamesItsCriterion = refuses({
  name: "row-names-its-criterion",
  decides: "Each row of a design's table of tests names its criterion, or several with commas between.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ document }: OfDocument): { readonly lines: readonly string[]; readonly found: readonly string[] } | null => {
    const rows = criteriaRows(document).filter(({ criteria }) => criteria === null);
    return ifAny(rows, { lines: rows.map(({ line }) => String(line)), found: rows.map(({ cell }) => cell("criterion")) });
  },
});

export const criterionNamesItsTest = refuses({
  name: "criterion-names-its-test",
  decides: "A criterion no person checks names its test by the file and the title, whether the test stands or is still to be written.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ document }: OfDocument): { readonly criteria: readonly string[]; readonly found: readonly string[] } | null => {
    const rows = criteriaRows(document).filter(({ criteria, cell }) => criteria !== null && testTypeIn(cell("test-type")) !== "human" && testNamedIn(cell("test")) === null);
    return ifAny(rows, { criteria: rows.map(({ cell }) => cell("criterion")), found: rows.map(({ cell }) => cell("test")) });
  },
});

interface AbsentTests {
  /** Each test a design says stands that the project's committed files do not hold. */
  readonly absent: readonly { readonly criterion: string; readonly file: string; readonly title: string }[];
}
export const namedTestStands = refuses({
  name: "named-test-stands",
  decides: "A test a design says stands is in the project's committed files.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ absent }: AbsentTests): { readonly criteria: readonly string[]; readonly files: readonly string[]; readonly titles: readonly string[] } | null =>
    ifAny(absent, { criteria: absent.map(({ criterion }) => criterion), files: absent.map(({ file }) => file), titles: absent.map(({ title }) => title) }),
});

interface DesignAt extends OfFile, OfDocument {
  /** Where the path the head names leads, and what was read there: null where no file is. Null where the head names none, or one that goes up. */
  readonly pointed: { readonly file: string; readonly document: WrittenDocument | null } | null;
}
type NoDesign = { readonly file: string; readonly wrong: "nowhere" | "climbs" | "absent" | "without"; readonly pointer: string; readonly leadsTo: string };
export const designIsStated = refuses({
  name: "design-is-stated",
  decides: "The design page of a wave or an epic has a section for the design, or its head names a file that has one, or says that the principal waived it.",
  appliesTo: "file-write", override: "allowed", measuredAfresh: [],
  decide: ({ file, document, pointed }: DesignAt): NoDesign | null => {
    const hasDesign = (one: WrittenDocument): boolean => sectionsNamed(one, "Design").length > 0;
    if (!isOfWaveOrEpic(document) || wordsOf(document, WAIVED) !== null) return null;
    const pointer = wordsOf(document, "design") ?? "";
    if (pointer === "") return hasDesign(document) ? null : { file, wrong: "nowhere", pointer, leadsTo: "" };
    if (climbs(pointer)) return { file, wrong: "climbs", pointer, leadsTo: "" };
    const leadsTo = pointed?.file ?? "";
    if (pointed === null || pointed.document === null) return { file, wrong: "absent", pointer, leadsTo };
    return hasDesign(pointed.document) ? null : { file, wrong: "without", pointer, leadsTo };
  },
});

interface RecordsAt extends OfFile, OfDocument {
  /** What was found for each path the head names, but for one that goes up. */
  readonly found: readonly { readonly stated: string; readonly file: string; readonly isThere: boolean }[];
}
type NoRecords = { readonly file: string; readonly records: readonly string[]; readonly wrong: readonly ("climbs" | "absent")[]; readonly leadTo: readonly string[] };
export const decisionRecordsAreThere = refuses({
  name: "decision-records-are-there",
  decides: "Once the plan is made, each decision record the design page of a wave or an epic names is there.",
  appliesTo: "file-write", override: "allowed", measuredAfresh: [],
  decide: ({ file, document, found }: RecordsAt): NoRecords | null => {
    const { adrs, "sdlc-step": step } = document.head.values;
    if (!isOfWaveOrEpic(document) || step === null || step < STEP_OF_THE_PLAN) return null;
    const wrong = (adrs ?? []).map((record) => ({ record, at: found.find(({ stated }) => stated === record), how: climbs(record) ? "climbs" : "absent" } as const))
      .filter(({ at, how }) => how === "climbs" || at?.isThere !== true);
    return ifAny(wrong, { file, records: wrong.map(({ record }) => record), wrong: wrong.map(({ how }) => how), leadTo: wrong.map(({ at, how }) => (how === "climbs" ? "" : at?.file ?? "")) });
  },
});

// ---- the architecture

export const architectureIsCalled = refuses({
  name: "architecture-is-called",
  decides: "A plan says whether its design owes an architecture, and why.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ document }: OfDocument): { readonly missing: readonly string[] } | null => {
    const missing = [...(document.head.values.architecture === null ? ["architecture"] : []), ...((wordsOf(document, "architecture-reason") ?? "") === "" ? ["architecture-reason"] : [])];
    return ifAny(missing, { missing });
  },
});

const PARTS = ["Parts", "Changes", "Connections", "Surfaces", "Data"] as const;
const OPENS_ON_A_PART = new RegExp(`^(${PARTS.join("|")})[ \\t]*(?:—|--?|:|[.])(.*)$`, "s");
/** What an architecture says of each part. An entry that opens on no part goes on with the one before it. */
function statedParts(entries: readonly string[]): ReadonlyMap<string, string> {
  const parts = new Map<string, string>();
  let part = "";
  for (const entry of entries) {
    const [, name = part, words = entry] = OPENS_ON_A_PART.exec(entry) ?? [];
    part = name;
    parts.set(part, `${parts.get(part) ?? ""}${words}`);
  }
  return parts;
}
interface Architecture {
  readonly plan: WrittenDocument;
  readonly design: WrittenDocument;
  /** The file the design's head names for it. Null where it names none, or none is there. */
  readonly pointed: WrittenDocument | null;
}
/** `hasSection` is whether the design or the file it names has an architecture at all. */
type NoParts = { readonly missing: readonly string[]; readonly hasSection: boolean };
export const architectureStatesItsParts = refuses({
  name: "architecture-states-its-parts",
  decides: "Where the plan owes an architecture, the design states each of its five parts, and says of one that does not apply why there is none.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ plan, design, pointed }: Architecture): NoParts | null => {
    if (plan.head.values.architecture !== "required") return null;
    const entriesIn = (document: WrittenDocument): readonly string[] => partsNamed(document, /^Architecture$/).flatMap((part) => entriesUnder(document, part));
    const own = entriesIn(design);
    const entries = own.length > 0 || pointed === null ? own : entriesIn(pointed);
    const stated = statedParts(entries);
    const missing = PARTS.filter((part) => /^(?:none)?$/i.test((stated.get(part) ?? "").replace(/[ \t.]/g, "")));
    return ifAny(missing, { missing, hasSection: entries.length > 0 });
  },
});

// ---- what a plan does not hold

/** What a plan of bionic 2 held of the state of its run, which the run's record holds now. */
const SECTIONS_OF_STATE = ["Verification Matrix", "SDLC State", "Handoff"] as const;
const SETTINGS_OF_STATE: readonly string[] = ["abandoned", "cleaned", "current", "approved-by"];
const COLUMNS: readonly string[] = TASK_COLUMNS;
type State = { readonly file: string; readonly sections: readonly string[]; readonly columns: readonly string[]; readonly settings: readonly string[] };
export const planHoldsNoState = refuses({
  name: "plan-holds-no-state",
  decides: "A plan holds what a person wrote and no state of its run. The run's record holds that, and a second copy would be the one that is out of date.",
  appliesTo: "file-write", override: "allowed", measuredAfresh: [],
  decide: ({ file, document }: OfFile & OfDocument): State | null => {
    const sections = sectionsNamed(document, ...SECTIONS_OF_STATE).map(({ title }) => title);
    const columns = (tasksTable(document)?.columns ?? []).filter((column) => !COLUMNS.includes(column));
    const settings = [...new Set(document.head.stated.map(({ key }) => key))].filter((key) => SETTINGS_OF_STATE.includes(key));
    return ifAny([...sections, ...columns, ...settings], { file, sections, columns, settings });
  },
});
