// What the three events at an agent's start do. Each gathers the same facts, asks the same rules and gives one text, in parts, since
// the harness measures the text of each event by itself. Only the first of the three writes anything.
import { type AgentId, parseId, type SessionId } from "../../core/ids.ts";
import { paragraphs } from "../../core/text/paragraphs.ts";
import { entriesOfStart, instructionsAtStart, type Page, type PagesAtStart, pagesAtStart, type StartAmong, type StartedFor, startNotToldApart } from "../../domain/agents/at-start.ts";
import { readBrief } from "../../domain/agents/brief-reader.ts";
import { isActive } from "../../domain/agents/session-state.ts";
import type { AgentEntry } from "../../domain/agents/types.ts";
import type { Instruction } from "../../domain/run/types.ts";
import { addEntry } from "../../formats/change.ts";
import { renderedDocument } from "../../formats/documents/rendered-document.ts";
import { pathOf, read } from "../../formats/format.ts";
import { type SessionEntry, sessionRecord } from "../../formats/records/session-record.ts";
import { type DeclaredMessage, wordingOfMessage } from "../../messages/message.ts";
import { readEnvironment } from "../../system/environment.ts";
import { makeFolder, readText } from "../../system/files.ts";
import { scratchFolder } from "../../system/owned.ts";
import { readKept, type Store } from "../../system/store.ts";
import type { Means, Working } from "../apply.ts";
import { byThisCore } from "../caller.ts";
import { runOf } from "../runs.ts";
import { sessionOf } from "../sessions.ts";

/** An agent's start, as the harness reports it. */
export interface ReportedStart {
  readonly session: SessionId;
  /** Null where the report named none. Nothing then says what the agent was started for. */
  readonly agent: AgentId | null;
  readonly agentType: string | null;
}
type Told = readonly DeclaredMessage[];

/** What every agent is told, and what is recorded of its start. */
export async function atAgentStart({ session, agent, agentType }: ReportedStart, working: Working): Promise<Told> {
  if (agent === null) {
    // In a session that is not active too, for it may become active while the agent works.
    await recorded(session, { kind: "agent-started-without-id" }, working);
    return [];
  }
  const found = await gathered({ session, agent, agentType }, working);
  if (found === null) return [];
  const notToldApart = startNotToldApart.decide(found.of);
  if (notToldApart !== null) await recorded(session, { kind: "agents-not-told-apart", agentCalls: [...notToldApart], agent }, working);

  const [own, ...others] = found.of;
  const entry = own !== undefined && others.length === 0 ? own.entry : null;
  const pages = await textsOf(found.pages.common);
  const scratch = pages.length === 0 ? [] : await scratchOf(session, agent, entry);
  const instructions = await instructionsOf(found.start, working.store);
  const toRead = instructions.length === 0 ? [] : TO_READ;
  return shortEnough([...inFull(pages), ...scratch, ...instructions], [...inFull(pages), ...scratch, ...toRead], [...byName(pages), ...scratch, ...toRead]);
}

/** The text with the pages for an agent's task, or the one with those for a review. */
export async function pagesForAgent(text: "task" | "review", { session, agent, agentType }: ReportedStart, means: Means): Promise<Told> {
  const found = agent === null ? null : await gathered({ session, agent, agentType }, means);
  if (found === null) return [];
  const named = found.pages[text];
  if (named === null) throw new Error("the agent's brief was not read, which says what pages the agent is told");
  const pages = await textsOf(named);
  return shortEnough(inFull(pages), byName(pages));
}

interface Found {
  readonly start: StartAmong;
  /** The entries it is taken to be of. */
  readonly of: readonly StartedFor[];
  readonly pages: PagesAtStart;
}
/** Null in a session in which bionic is not active. */
async function gathered({ session, agent, agentType }: ReportedStart & { readonly agent: AgentId }, { clock, store }: Means): Promise<Found | null> {
  const state = await sessionOf(session, store);
  if (!isActive(state)) return null;
  const start = { agent, agentType, at: clock.now(), run: state.plan?.run ?? null, entries: [...state.agents.entries.values()] };
  const of = await Promise.all(entriesOfStart.decide(start).map(async (entry): Promise<StartedFor> => ({ entry, questions: await questionsOf(entry, store) })));
  return { start, of, pages: pagesAtStart.decide({ agentType, of }) };
}

/** What the brief of an entry asks of a review, and null where it has a brief that could not be read. */
async function questionsOf({ run, brief }: AgentEntry, store: Store): Promise<StartedFor["questions"]> {
  if (run === null || brief === null) return [];
  const file = read(renderedDocument, await readKept(pathOf(store.state, renderedDocument.place, { run, document: brief })));
  return file.ok && file.value.found && file.value.value.head.document === "brief" ? readBrief(file.value.value.body).questions : null;
}

async function recorded(session: SessionId, entry: SessionEntry["entry"], working: Working): Promise<void> {
  const kept = await byThisCore(working, (by) => addEntry(sessionRecord, { session }, { ...by, session, call: null, override: null, entry }));
  if (kept.gave !== "done") throw new Error(`the agent's start was not recorded: ${kept.gave === "failed" ? kept.why : kept.gave}`);
}

// ---- the parts of a text

/** The folder is made here, under the name the agent was given, so that one that is started again finds what it left. Where none can be made, none is named. */
async function scratchOf(session: SessionId, agent: AgentId, entry: AgentEntry | null): Promise<Told> {
  const owner = scratchFolder(session);
  if (!owner.ok) return [];
  const name = parseId("name", entry?.name ?? agent);
  const made = await makeFolder({ owner: owner.value, names: [name.ok ? name.value : agent] });
  return made.ok ? [{ message: "agent-start-scratch", facts: { folder: made.value } }] : [];
}

const TO_READ: Told = [{ message: "agent-start-instructions-to-read", facts: {} }];
/** Where the run's record could not be read, its instructions bind all the same, and the agent is sent to read them. */
async function instructionsOf(start: StartAmong, store: Store): Promise<Told> {
  let standing: readonly Instruction[];
  try {
    standing = instructionsAtStart.decide({ run: start.run === null ? null : await runOf(start.run, store), start });
  } catch {
    return TO_READ;
  }
  if (standing.length === 0) return [];
  return [{ message: "agent-start-instructions", facts: { numbers: standing.map(({ instruction }) => instruction), tasks: standing.map(({ task }) => task ?? ""), words: standing.map(({ words }) => words) } }];
}

interface PageText {
  readonly page: Page;
  readonly path: string;
  readonly text: string;
}
async function textsOf(pages: readonly Page[]): Promise<readonly PageText[]> {
  const { plugin } = readEnvironment();
  if (!plugin.ok) throw new Error(`the plugin's folder is not known: ${plugin.error.why}`);
  return Promise.all(pages.map(async (page) => {
    const path = `${plugin.value}/context/${page}.md`;
    const text = await readText(path);
    if (!text.ok || text.value === null) throw new Error(`the page ${path} was not read: ${text.ok ? "absent" : text.error.code}`);
    return { page, path, text: text.value };
  }));
}
const inFull = (pages: readonly PageText[]): Told => pages.map(({ page, text }) => ({ message: "agent-start-page", facts: { page, text } }));
const byName = (pages: readonly PageText[]): Told => pages.map(({ path }) => ({ message: "agent-start-page-to-read", facts: { path } }));

// ---- its length

/**
 * In UTF-16 units, as the harness counts. It hands on a text of up to 10,000, and of a longer one a part, which would read as if it
 * were the whole.
 */
const LONGEST = 9500;
/** The first of the forms of one text that is short enough. The last only names what is to be read. */
function shortEnough(...forms: readonly [Told, ...Told[]]): Told {
  return forms.find((form) => paragraphs(form.map(wordingOfMessage)).length <= LONGEST) ?? forms.at(-1) ?? [];
}
