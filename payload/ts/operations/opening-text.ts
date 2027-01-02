// What a session is told of the project as it opens: at its first prompt, and again after a clear or a compaction, when what it heard is
// gone. It changes nothing. What cannot be read is told of, and holds up none of the rest.
import { consult, type SaidIn } from "../core/consult.ts";
import type { RunName, SessionId } from "../core/ids.ts";
import { agentsOfEarlierSessions } from "../domain/agents/rules.ts";
import { handoffLeadsToARun } from "../domain/close-out/handoff.ts";
import type { AddedContext } from "../domain/declared.ts";
import { openRunsAreTold, sessionIsToldItsRun } from "../domain/run/rules.ts";
import { openRunsOf } from "../domain/run/session.ts";
import type { DeclaredMessage } from "../messages/message.ts";
import { type FoundSession, runsSeen, sessionFound } from "./activation.ts";
import type { Means } from "./apply.ts";
import { toldOfEarlierRuns } from "./earlier-version.ts";
import { handedPage } from "./handoffs.ts";
import { tried } from "./kept.ts";
import { runOf } from "./runs.ts";
import { otherSessionsOf } from "./sessions.ts";

const OF_RUNS = [sessionIsToldItsRun, openRunsAreTold] as const;
const OF_AGENTS = [agentsOfEarlierSessions] as const;
const LEADS_ON = [handoffLeadsToARun] as const;

export interface OpeningText {
  readonly context: readonly AddedContext[];
  readonly messages: readonly DeclaredMessage[];
}
/** What was found of one part, and in words what was not. */
interface Part<Said> {
  readonly said: readonly Said[];
  readonly unread: readonly string[];
}

export async function openingText(session: SessionId, means: Means): Promise<OpeningText> {
  const { store } = means;
  const { found, active } = await sessionFound(session, store);
  const { seen, messages } = await runsSeen({ session, active }, means);
  const [only, ...others] = openRunsOf(session, seen.runs);
  const directed = only === undefined || others.length > 0 ? null : await tried(runOf(only, store));
  const runs = consult(OF_RUNS, { ...seen, step: directed?.ok === true ? directed.value?.step ?? null : null }, [], "never");

  const earlier = await tried(toldOfEarlierRuns(seen, store));
  const agents = await agentsLeft(session, found, means);
  const first = seen.runs.find(({ run }) => run === firstNamed(runs))?.run ?? null;
  const handoff = await handedOn(first, active, means);
  const unread = [...(earlier.ok ? [] : [earlier.error]), ...agents.unread, ...handoff.unread];
  return {
    context: [...runs, ...(earlier.ok ? earlier.value : []), ...agents.said],
    messages: [{ message: "decisions-go-through-the-skill", facts: {} }, ...handoff.said, ...messages, ...(unread.length === 0 ? [] : [{ message: "opening-not-whole", facts: { why: unread } } as const])],
  };
}

async function agentsLeft(session: SessionId, found: FoundSession, { store }: Means): Promise<Part<AddedContext>> {
  const others = await tried(otherSessionsOf(session, store));
  const unread = [found, others].flatMap((one) => (one.ok ? [] : [one.error]));
  return { said: found.ok && others.ok ? consult(OF_AGENTS, { session: found.value, others: others.value }, [], "never") : [], unread };
}

// ---- the page a run was handed on with

/** The run the session directs, or else the one named to it first. Null where it is told of none by name. */
function firstNamed([said]: readonly SaidIn<typeof OF_RUNS>[]): string | null {
  if (said === undefined) return null;
  if (said.rule === "open-runs-are-told") return said.facts.named[0] ?? null;
  return said.facts.directs === "one" ? said.facts.run : null;
}
/** The last page of the run, where the session can go on from it. A page that leads nowhere is not spoken of: the run itself is told of. */
async function handedOn(run: RunName | null, active: boolean, { store }: Means): Promise<Part<DeclaredMessage>> {
  const state = run === null ? null : await tried(runOf(run, store));
  if (state?.ok === false) return { said: [], unread: [state.error] };
  const page = state?.value?.handoffs.at(-1)?.page;
  if (run === null || page === undefined) return { said: [], unread: [] };
  const handed = await tried(handedPage(page, store));
  if (!handed.ok) return { said: [], unread: [handed.error] };
  if ("unread" in handed.value) return { said: [{ message: "handoff-not-known", facts: { run, page } }], unread: [] };
  const { page: read } = handed.value;
  if (typeof read.page !== "string" && "cause" in read.page) return { said: [], unread: [read.page.cause] };
  const leadsOn = consult(LEADS_ON, read, [], "never").length === 0 && typeof read.page !== "string" && read.page.run === run;
  return { said: leadsOn ? [{ message: "run-was-handed-on", facts: { run, page, active } }] : [], unread: [] };
}
