// What the event at a permission request does: it gathers who asks, what they ask for and where each of its files really lies, and asks
// the rules in their order. It changes nothing and records nothing, so an answer that comes too late leaves nothing behind.
import type { PermissionMode, Requested } from "../../core/calls.ts";
import { consult } from "../../core/consult.ts";
import type { AgentId, SessionId } from "../../core/ids.ts";
import { failed, type Result, succeeded } from "../../core/result.ts";
import { pathIn } from "../../core/text/paths.ts";
import { entryOfAgent } from "../../domain/agents/entries.ts";
import { isActive } from "../../domain/agents/session-state.ts";
import type { JoinedAgentEntry } from "../../domain/agents/types.ts";
import type { Refusal } from "../../domain/declared.ts";
import { grantOf, requestedFiles } from "../../domain/permissions/grants.ts";
import {
  type Asking, eachFileLiesInTheGrant, noGrantForBionicsOwnFiles, noGrantForPlaceNotFound, noGrantForSharedFolders, noGrantForWhatIsNotKnown, permissionRequestCanBeJudged, permissionRequestIsAnsweredBy, reservedActionIsNotGranted,
} from "../../domain/permissions/requests.ts";
import type { TouchedFile } from "../../domain/permissions/reserved.ts";
import { entriesOfKind } from "../../domain/run/entries.ts";
import { readCommand } from "../../domain/shell-command/command-text.ts";
import { filesTouched } from "../../domain/shell-command/files-touched.ts";
import type { CommandsRun, FileAccess, FilesTouched } from "../../domain/shell-command/types.ts";
import { commandsRun } from "../../domain/shell-command/where.ts";
import { sessionRecord } from "../../formats/records/session-record.ts";
import { type Environment, readEnvironment } from "../../system/environment.ts";
import { resolved } from "../../system/paths.ts";
import { spotsOf } from "../../system/protected.ts";
import type { Project, Store } from "../../system/store.ts";
import { actionsIn, changing, permissionFor, runOfTheCall, settingsWritten } from "../actions-asked.ts";
import { askerOf, type FoundAsker, type NotJudged, orNotJudged } from "../asker.ts";
import { namedPath, placeOf } from "../asked.ts";
import { type Checkout, checkoutOf, known, projectOf } from "../checkout.ts";
import { recordAt } from "../kept.ts";
import { configurationOf, type RunUnderWay } from "../run-read.ts";
import { sessionOf } from "../sessions.ts";

export interface AskedPermission {
  readonly session: SessionId;
  readonly agent: AgentId | null;
  /** The folder the call was made from. */
  readonly folder: string;
  readonly permission: PermissionMode;
  /** The folder the harness gives the asker for passing files. */
  readonly scratch: string | null;
  readonly requested: Requested;
}
/** A yes, or why not. With no refusal the question is the principal's. */
type Answer = "allow" | { readonly refusals: readonly Refusal[] };

export async function atPermissionRequest(asked: AskedPermission, store: Store): Promise<Answer> {
  const found = await gathered(asked, store);
  const by = permissionRequestIsAnsweredBy.decide(found);
  if (by === "the-principal") return { refusals: [] };
  if (by === "the-permission") return "allow";
  const judged = await judgedBy(found, store);
  const refusals = judged.ok ? refusalsOf(judged.value) : consult(JUDGED, judged.error, [], "at-first-refusal");
  return refusals.length === 0 ? "allow" : { refusals };
}

// ---- the rules, in their order

const JUDGED = [permissionRequestCanBeJudged] as const;
const GRANT = [reservedActionIsNotGranted, noGrantForBionicsOwnFiles, noGrantForWhatIsNotKnown, noGrantForPlaceNotFound, noGrantForSharedFolders, eachFileLiesInTheGrant] as const;

interface Judged extends Pick<FoundAsker, "unread"> {
  readonly asking: Asking;
}
/** The first reason is the one that is told. Where the grant is without the places of a run that could not be read, that is told beside. */
function refusalsOf({ asking, unread }: Judged): readonly Refusal[] {
  const refusals = consult(GRANT, asking, [], "at-first-refusal");
  return refusals.length === 0 ? [] : [...refusals, ...consult(JUDGED, unread, [], "at-first-refusal")];
}

// ---- what is asked, and by whom

type Answering = Parameters<typeof permissionRequestIsAnsweredBy.decide>[0];
interface Typed {
  readonly commands: CommandsRun;
  readonly files: FilesTouched;
}
interface Found extends Answering {
  readonly asked: AskedPermission;
  readonly environment: Environment;
  readonly session: Result<SessionAsked, NotJudged>;
  readonly checkout: Result<Checkout, NotJudged>;
  /** The command as it was read. Null where the request is for none. */
  readonly typed: Typed | null;
  /** The whole path of the file a tool names. Null where the request is for no such tool, or it names none. */
  readonly named: string | null;
}
async function gathered(asked: AskedPermission, store: Store): Promise<Found> {
  const environment = readEnvironment();
  const project = projectOf(environment);
  if (!project.ok) throw new Error(`the project is not known: ${project.error.name}`);
  const checkout = await checkoutAsked(project.value);
  const { isKnownActive, session } = await sessionAsked(asked, store);
  const { values } = await configurationOf(checkout.ok ? checkout.value.main : project.value.folder);

  const { requested: request, folder, agent, permission } = asked;
  const path = request.of === "file-read" ? request.path : request.of === "call" && request.call.kind === "file-write" ? request.call.path : "";
  const named = path === "" ? null : namedPath(path, { folder, home: environment.home });
  const typed = request.of === "call" && request.call.kind === "shell-command" ? typedIn(request.call.command, folder, environment) : null;
  const run = session.ok ? session.value.run : () => Promise.reject(new Error(session.error.fault));
  return {
    asked, environment, session, checkout, typed, named, isActive: isKnownActive, isOn: values["permission-answers"] !== false, permission, requested: request.of, isAgent: agent !== null,
    ...(checkout.ok ? await whatIsNotFree({ asked, typed, named, checkout: checkout.value, run }) : FREE),
  };
}
async function checkoutAsked(project: Project): Promise<Found["checkout"]> {
  const found = await orNotJudged("project-not-found", (async () => checkoutOf(project))());
  return found.ok ? found : failed({ ...found.error, fault: project.folder });
}

interface SessionAsked {
  readonly entry: JoinedAgentEntry | null;
  readonly run: () => Promise<RunUnderWay | null>;
}
/** A session whose record is damaged is active where what is sound of it says so. Where nothing says so, bionic claims no word in it. */
async function sessionAsked({ session, agent }: AskedPermission, store: Store): Promise<Pick<Found, "session"> & { readonly isKnownActive: boolean }> {
  const read = await orNotJudged("record-not-read", sessionOf(session, store));
  if (!read.ok) return { isKnownActive: entriesOfKind(await recordAt(sessionRecord, { session }, store, () => {}), "session-activated").length > 0, session: read };
  const entry = agent === null ? null : entryOfAgent(agent, read.value.agents.entries.values());
  return { isKnownActive: isActive(read.value), session: succeeded({ entry, run: runOfTheCall(read.value, entry, store) }) };
}

function typedIn(command: Parameters<typeof readCommand>[0], folder: string, { home }: Environment): Typed {
  const commands = commandsRun(readCommand(command), { folder, variables: home.ok ? { HOME: home.value } : {} });
  return { commands, files: filesTouched(commands) };
}

// ---- what of it is the principal's to say

type NotFree = Pick<Answering, "actions" | "unread" | "changesSettings" | "standing">;
/** Also where the project is not found, so that nobody can say what asks the principal there: nothing is granted then, and nothing of it goes on. */
const FREE: NotFree = { actions: [], unread: null, changesSettings: false, standing: null };
/** No grant covers a place that is not found, so what stands there need not be told. */
const isFound = (path: string): boolean => spotsOf(path).every(({ ok }) => ok);

async function whatIsNotFree({ asked, typed, named, checkout, run }: Pick<Found, "asked" | "typed" | "named"> & Pick<SessionAsked, "run"> & { readonly checkout: Checkout }): Promise<NotFree> {
  const { agent, folder, requested } = asked;
  if (requested.of !== "call") return FREE;
  const { call } = requested;
  if (call.kind === "file-write") return { ...FREE, changesSettings: named !== null && isFound(named) && (await settingsWritten({ agent, fileWrite: call }, placeOf(named, checkout))) !== null };
  if (call.kind !== "shell-command" || typed === null) return FREE;
  const changed = changing(typed.files).filter(({ path }) => isFound(path)).map((one) => ({ ...one, at: placeOf(one.path, checkout) }));
  const { actions } = await actionsIn({ agent, command: call.command, ...typed, checkout }, changed, run);
  return { ...FREE, actions: actions.actions, unread: actions.unread, standing: actions.actions.length === 0 ? null : await permissionFor({ actions, commands: typed.commands, folder, checkout, run }) };
}

// ---- what it touches, held against the grant

async function judgedBy({ asked, environment: { home }, session, checkout, typed, named }: Found, store: Store): Promise<Result<Judged, NotJudged>> {
  if (!session.ok) return session;
  if (!checkout.ok) return checkout;
  const found = await askerOf({ ...asked, ...session.value, checkout: checkout.value, store });
  if (!found.ok) return found;
  const { asker, places, unread } = found.value;
  const { main } = checkout.value;
  const { accesses, notKnown } = requestedFiles(asked.requested, typed?.files ?? null);
  const real = home.ok ? resolved(home.value) : null;
  const asking: Asking = {
    asker, grant: grantOf(asker, places), command: typed?.commands ?? null, touched: accesses.flatMap((one) => everyPlaceOf(named === null ? one : { ...one, path: named })), notKnown,
    home: real?.ok === true ? real.value : null, project: main, own: [store.protected.path, store.state.path, store.home.path], shared: [".bionic", ".worktrees"].map((name) => known(resolved(pathIn(main, name)))),
  };
  return succeeded({ asking, unread });
}
/** A file at each place its path may mean: a removal and a rename take the link at its end, and a write goes through it. So all of them have to be granted. */
function everyPlaceOf(one: FileAccess): readonly TouchedFile[] {
  const spots = spotsOf(one.path);
  const found = spots.flatMap((spot) => (spot.ok ? [spot.value] : []));
  return found.length < spots.length ? [{ ...one, lies: null }] : [...new Set(found)].map((lies) => ({ ...one, lies }));
}
