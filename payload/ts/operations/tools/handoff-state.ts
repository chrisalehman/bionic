// What a handoff says of where the work stands: the folder as git has it, the agents this session holds, the questions that are open, and
// the run with its tasks and branches. It is read once, and nothing is decided from it.
import type { RunName, SessionId, WorktreeId } from "../../core/ids.ts";
import { isUnder, pathIn } from "../../core/text/paths.ts";
import type { Timestamp } from "../../core/time.ts";
import { readBrief } from "../../domain/agents/brief-reader.ts";
import { agentName, agentsHeld, type HeldAgent, isOpen } from "../../domain/agents/entries.ts";
import type { AgentEntry } from "../../domain/agents/types.ts";
import { isPutOff } from "../../domain/close-out/put-off.ts";
import { readHeader } from "../../domain/plan/header.ts";
import { stateOfTask } from "../../domain/report/work.ts";
import type { RunState } from "../../domain/run/types.ts";
import { isOver } from "../../domain/steps/questions.ts";
import { renderedDocument } from "../../formats/documents/rendered-document.ts";
import type { WrittenDocument } from "../../formats/documents/written-document.ts";
import { pathOf } from "../../formats/format.ts";
import { monitorPass } from "../../formats/home-store/monitor-pass.ts";
import { heldQuestionSaid, lackSaid, statusLine } from "../../messages/tell/report.ts";
import type { HandedAgent, HandedBranch, HandedFolder, HandedLanding, HandedRun, HandedState, HandedTask } from "../../messages/tell/handoff.ts";
import { localMoment } from "../../system/clock.ts";
import { type Commit, COMMANDS } from "../../system/git.ts";
import { standing } from "../../system/paths.ts";
import type { Store } from "../../system/store.ts";
import { lastOfWorktree } from "../asked.ts";
import type { Checkout } from "../checkout.ts";
import { type BranchNow, branchNow } from "../full-test-runs.ts";
import { askInTime, headOfBranch, tipOfIntegration } from "../git-answers.ts";
import { failsOnUnread, tried, valueAt } from "../kept.ts";
import { recordedRun } from "../recorded-run.ts";
import { mustBeRead, type RunUnderWay, runUnderWay, withChoices } from "../run-read.ts";
import { briefOf, deliveryNow } from "../seen.ts";
import { otherSessionsOf, sessionOf } from "../sessions.ts";
import { mergeOf, planUnderWay } from "../step-facts.ts";
import { readReport } from "./report.ts";

/** The run a handoff is of, as it was read, with its plan. */
export interface RunToHand {
  readonly state: RunState;
  /** Null where no file is there, which is so of closed runs alone, and for those also where it cannot be read. */
  readonly plan: WrittenDocument | null;
}
export interface ToRead {
  readonly session: SessionId;
  readonly run: RunToHand | null;
  readonly checkout: Checkout;
  readonly now: Timestamp;
  readonly store: Store;
}

export async function stateToHand({ session: id, run, checkout, now, store }: ToRead): Promise<HandedState> {
  const { main } = checkout;
  const session = await sessionOf(id, store);
  const held = agentsHeld([session, ...await otherSessionsOf(id, store)]);
  const own = held.filter(({ entry, holder }) => holder === id && isOpen(entry));
  const under = run === null ? null : await runUnderWay(run.state, id, store);
  const reported = run === null || run.state.closed !== null ? null : await tried(reportOf(run.state.run, { session: id, now, store }));
  return {
    status: reported === null ? null : reported.ok ? { line: reported.value.line } : { unread: reported.error },
    lacks: reported?.ok === true ? reported.value.lacks : [],
    questions: [...(reported?.ok === true ? reported.value.questions : (run?.state.questions ?? []).map(({ words }) => words)), ...session.questions.map(({ words }) => words)],
    folder: await folderToHand(checkout),
    agents: await Promise.all(own.map(({ entry }) => agentToHand(entry, { main, now, store }))),
    monitored: await lastPass(id, store),
    run: run === null || under === null ? null : run.state.closed === null ? await openRun(under, held, main) : await finishedRun(under, run.state.closed.at, run.plan, main),
  };
}

async function lastPass(session: SessionId, store: Store): Promise<HandedState["monitored"]> {
  const pass = await tried(valueAt(monitorPass, { session }, store, failsOnUnread));
  return !pass.ok ? { is: "not-read" } : pass.value === null ? { is: "never" } : { is: "at", when: localMoment(pass.value.at) };
}

/** The one line of the status report, each question with what it holds back, and what could not be read for it. */
async function reportOf(run: RunName, { session, now, store }: Pick<ToRead, "session" | "now" | "store">): Promise<{ readonly line: string; readonly questions: readonly string[]; readonly lacks: readonly string[] }> {
  const { stands, sheet, words, lacks } = await readReport({ recorded: await recordedRun(run, now, store), session, now, store });
  return { line: statusLine(stands, sheet, words, lacks), questions: sheet.questions.map((question) => heldQuestionSaid(question, words)), lacks: lacks.map((one) => lackSaid(one, words)) };
}

/** As a person in the project's folder names it. */
const shown = (path: string, main: string): string => (isUnder(main, path) ? path.slice(main.length + 1) : path);

async function folderToHand({ main, gitFolder }: Checkout): Promise<HandedFolder> {
  if (gitFolder === null) return { is: "no-repository" };
  const [branch, head, changes] = await Promise.all([askInTime(COMMANDS.branchAt(main)), askInTime(COMMANDS.commitAt(main, { name: "HEAD" })), askInTime(COMMANDS.status(main))]);
  return branch.ok && head.ok && changes.ok ? { is: "read", branch: branch.value, head: head.value, changes: changes.value } : { is: "not-read" };
}

async function agentToHand(entry: AgentEntry, { main, now, store }: Pick<ToRead, "now" | "store"> & Pick<Checkout, "main">): Promise<HandedAgent> {
  const brief = await briefOf(entry, store);
  const given = entry.run === null || entry.brief === null ? null : shown(documentPath({ run: entry.run, document: entry.brief }, store), main);
  // By a brief that cannot be read nothing is owed, so what the agent does is then not asked of it.
  const delivery = brief === null && given !== null ? null : (await deliveryNow({ entry, brief: brief ?? readBrief(""), project: main, now, turnHasJustEnded: false })).delivery.is;
  return { name: agentName(entry), role: entry.role, delivery, brief: given, progress: brief?.progress ?? null };
}
const documentPath = (ids: { readonly run: RunName; readonly document: NonNullable<AgentEntry["brief"]> }, { state }: Store): string => pathIn(state.path, pathOf(state, renderedDocument.place, ids).names.join("/"));

// ---- the run

async function branchToHand(main: string, name: string | null): Promise<HandedBranch & { readonly head: Commit | null }> {
  const head = await headOfBranch(main, name);
  return { name, head: head.ok ? head.value : null, isRead: head.ok };
}

/** As everybody has it: what stands on the local branch alone may never have left this machine. */
async function integrationToHand(main: string, name: string | null): Promise<HandedBranch> {
  const head = name === null ? null : await tried(tipOfIntegration(main, { branch: name, neverFetched: "not-known" }));
  return { name, head: head?.ok === true ? head.value : null, isRead: head?.ok !== false };
}

async function openRun(under: RunUnderWay, held: readonly HeldAgent[], main: string): Promise<HandedRun> {
  const { run, begun, store } = under;
  const { plan } = await planUnderWay(under);
  const agents = held.map(({ entry }) => entry).filter((entry) => entry.run === run.run);
  // Settings nobody can read may name another command than the usual one, so without them it is not known whether a full test run goes on.
  const tested = await tried((async () => { mustBeRead(under.configuration); return (await branchNow(under, plan)).branch; })());
  const ids = new Set([...plan.tasks.keys(), ...run.tasks.keys()]);
  const tasks = [...ids].map((task) => ({ task, state: stateOfTask(run, task) })).filter(({ state }) => !isOver(state.is));
  return {
    is: "open", plan: shown(begun.plan, main), step: run.step, isTested: isTestedBy(tested.ok ? tested.value : tested),
    working: await branchToHand(main, plan.header.workingBranch), integration: await integrationToHand(main, plan.header.integrationBranch),
    landings: tasks.flatMap(({ task, state }): readonly HandedLanding[] => (state.is === "ready" && state.prepared !== null ? [{ task, commit: state.prepared.commit }] : [])),
    tasks: await Promise.all(tasks.map(async ({ task, state }): Promise<HandedTask> => {
      const worktree = "started" in state ? state.started.worktree : null;
      return { task, is: state.is, agents: agents.filter((entry) => entry.task === task && isOpen(entry)).map(agentName), worktree: worktree === null ? null : await worktreeToHand(worktree, main, store) };
    })),
  };
}

/** Whether a full test run goes on, or why that is not known. */
const isTestedBy = (branch: BranchNow["branch"]): Extract<HandedRun, { readonly is: "open" }>["isTested"] => (branch.ok ? branch.value.followed.underWay : { unread: branch.error });

async function worktreeToHand(id: WorktreeId, main: string, store: Store): Promise<HandedTask["worktree"]> {
  const last = await tried(lastOfWorktree(id, store));
  return { named: last.ok && last.value !== undefined ? shown(last.value.path, main) : id, isRead: last.ok };
}

async function finishedRun({ run, begun }: RunUnderWay, closedAt: Timestamp, plan: WrittenDocument | null, main: string): Promise<HandedRun> {
  const header = plan === null ? null : readHeader(withChoices(plan, run.settings)).header;
  const [working, integration] = await Promise.all([branchToHand(main, header?.workingBranch ?? null), integrationToHand(main, header?.integrationBranch ?? null)]);
  const page = pathIn(begun.recordFolder, renderedDocument.copy.names.join("/"));
  const there = standing(page);
  return {
    is: "finished", plan: shown(begun.plan, main), when: localMoment(closedAt), isPutOff: plan === null ? null : isPutOff(plan), working, integration,
    merge: working.head === null ? null : await mergeOf({ main, head: working.head, integration: integration.name }),
    continuation: !there.ok ? { is: "not-read" } : there.value?.isFile() === true ? { is: "there", page: shown(page, main) } : { is: "absent" },
  };
}
