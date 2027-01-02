// An agent's start: which entry of the agent list it is of, and which of the plugin's pages and of the run's instructions the agent is
// told. The report of a start names no call, so the entry is found by what the report does say: the agent's id and its type.
import type { AgentId, RunName, ToolCallId } from "../../core/ids.ts";
import { chooses } from "../../core/rule.ts";
import { secondsOf, type Timestamp } from "../../core/time.ts";
import type { ReviewQuestion } from "../plan/types.ts";
import type { Instruction, RunState } from "../run/types.ts";
import { entryOfAgent, isJoined, isOpen } from "./entries.ts";
import { binds } from "./instructions.ts";
import { isReadOnly, roleOf } from "./roles.ts";
import type { AgentEntry } from "./types.ts";

/** In seconds. A start comes this soon after its call, unless a permission prompt stood between them. */
const SOON_AFTER_CALL = 300;

/** An agent's start, and the entries it is looked for among. */
export interface StartAmong {
  readonly agent: AgentId;
  /** For an agent that was given a name as a teammate the harness reports the name here. */
  readonly agentType: string | null;
  readonly at: Timestamp;
  /** The run the session works on. */
  readonly run: RunName | null;
  /** The session's entries, in the order of their starts. */
  readonly entries: readonly AgentEntry[];
}
/**
 * Each entry a start may be of: one, several, or none that is found. An agent that is joined has its entry for good, also where that was
 * closed since. A name goes before a type, and the later of two entries with one name before the earlier. By its type only an agent of
 * bionic's is found, since any helper may have a type of the harness's own.
 */
function mayBeOf({ agent, agentType, run, entries }: StartAmong): readonly AgentEntry[] {
  const own = entryOfAgent(agent, entries) ?? entries.findLast(({ name }) => name !== null && name === agentType);
  if (own !== undefined) return [own];
  if (roleOf(agentType) === null) return [];
  return entries.filter((entry) => !isJoined(entry) && isOpen(entry) && entry.role === agentType && entry.run === run);
}
/** Of those, the likely ones. */
function entriesOf(start: StartAmong): readonly AgentEntry[] {
  const all = mayBeOf(start);
  const recent = all.filter((entry) => secondsOf(start.at) - secondsOf(entry.at) <= SOON_AFTER_CALL);
  return recent.length > 0 ? recent : all;
}
export const entriesOfStart = chooses({
  name: "entries-of-start",
  decides: "A start is of the entry its agent is joined to, else of the last one with its name, else of each one that waits for an agent of its type on the session's run, and of those the ones of the last five minutes where there are any.",
  appliesTo: "agent-started", decide: entriesOf,
});

/** An entry a start may be of, with what its brief asks. */
export interface StartedFor {
  readonly entry: AgentEntry;
  /** Null where its brief could not be read. */
  readonly questions: readonly ReviewQuestion[] | null;
}
/** What the agent is asked, whichever of these entries it is of. Entries that all ask the same leave nothing open. */
function askedIn([first, ...others]: readonly StartedFor[]): readonly ReviewQuestion[] | "not-read" | "differs" {
  if (first === undefined) return [];
  const { questions } = first;
  if (others.length === 0) return questions ?? "not-read";
  return questions !== null && others.every((one) => one.questions?.join() === questions.join()) ? questions : "differs";
}

export const startNotToldApart = chooses({
  name: "start-not-told-apart",
  decides: "Where a start may be of several entries whose briefs ask for different reviews, none of their pages is given, and the session's record says that the agent was not told apart.",
  appliesTo: "agent-started",
  decide: (of: readonly StartedFor[]): readonly ToolCallId[] | null => (askedIn(of) === "differs" ? of.map(({ entry }) => entry.agentCall) : null),
});

/** A page of the plugin that is told to an agent, by the name of its file. */
export type Page = "survival" | "checks-build" | "checks-evidence" | "severity" | "checks-adversarial" | "checks-structure";
/** The pages by the three texts they go out in, since the harness measures each text by itself. */
export interface PagesAtStart {
  readonly common: readonly Page[];
  /** Null, as the next, where the agent's brief could not be read and it says which pages these are. */
  readonly task: readonly Page[] | null;
  readonly review: readonly Page[] | null;
}
const PAGE_OF = { evidence: "checks-evidence", adversarial: "checks-adversarial", structure: "checks-structure" } as const satisfies { readonly [One in ReviewQuestion]: Page };

/** An agent that is found by its name has its type in its entry. */
function pagesOf({ agentType, of }: { readonly agentType: string | null; readonly of: readonly StartedFor[] }): PagesAtStart {
  const type = of[0]?.entry.role ?? agentType;
  if (roleOf(type) === null) return { common: [], task: [], review: [] };
  const common = ["survival"] as const;
  if (!isReadOnly(type)) return { common, task: ["checks-build"], review: [] };
  const asked = askedIn(of);
  if (asked === "not-read") return { common, task: null, review: null };
  if (asked === "differs") return { common, task: [], review: [] };
  const isAsked = (question: ReviewQuestion): boolean => asked.includes(question);
  return {
    common,
    task: [...(isAsked("evidence") ? [PAGE_OF.evidence] : []), ...(asked.length > 0 ? ["severity" as const] : [])],
    review: (["adversarial", "structure"] as const).filter(isAsked).map((question) => PAGE_OF[question]),
  };
}
export const pagesAtStart = chooses({
  name: "pages-at-start",
  decides: "An agent of bionic's is told the common page; one that builds also the checks of a build, and one that reviews the checks of each question it is asked and the scale of severity.",
  appliesTo: "agent-started", decide: pagesOf,
});

interface Instructed {
  /** Null where the session works on none. */
  readonly run: RunState | null;
  readonly start: StartAmong;
}
/**
 * None that may bind the agent is left out, since an agent that is not told of one works against it and learns so when its work is to land.
 * So every entry it may be of counts here, the unlikely ones too. With none found nothing says what its task is, and one for any task may
 * bind it. The report of its start says which agent it is, so one for another agent never does.
 */
function instructionsFor({ run, start }: Instructed): readonly Instruction[] {
  if (run === null || run.closed !== null) return [];
  const of = mayBeOf(start);
  const tasks = of.length === 0 ? null : of.map(({ task }) => task);
  return run.instructions.filter((one) => (tasks ?? [one.task]).some((task) => binds(one, { task, agent: start.agent })));
}
export const instructionsAtStart = chooses({
  name: "instructions-at-start",
  decides: "Every agent is told the instructions that stand on the session's open run, and of those for one task each that binds an entry its start may be of, however old, or every one where no entry is found. One for another agent is not told.",
  appliesTo: "agent-started", decide: instructionsFor,
});

export const startRules = [entriesOfStart, startNotToldApart, pagesAtStart, instructionsAtStart] as const;
