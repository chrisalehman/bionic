// A world in which a run is under way, for a test that goes from end to end or reads what stands in a run from the disk: a project with
// real git, the plan, the run's beginning and its record, the brief of an agent, and a worktree with whose it is.
import { appendFileSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { digestOf } from "../../payload/ts/core/text/digest.ts";
import type { Timestamp } from "../../payload/ts/core/time.ts";
import { runBegun } from "../../payload/ts/formats/claims/run-begun.ts";
import { renderedDocument } from "../../payload/ts/formats/documents/rendered-document.ts";
import { read, write } from "../../payload/ts/formats/format.ts";
import { type RunEntry, runRecord } from "../../payload/ts/formats/records/run-record.ts";
import { type WorktreeOwner, worktreeOwner } from "../../payload/ts/formats/records/worktree-owner.ts";
import { idOf } from "../formats/samples.ts";
import { type World, world } from "../start/planted.ts";
import { git } from "./host.ts";
import { CORE, keptAt, SESSION } from "./recorded-session.ts";
import { at as momentAt } from "./rule-cases.ts";
import { valueOf } from "./value-of.ts";

export const RUN = "wave-1";
type Told = RunEntry["entry"];

/** Puts a file there, with the folders above it. */
export function put(path: string, text: string): void {
  mkdirSync(dirname(path), { recursive: true, mode: 0o700 });
  writeFileSync(path, text);
}
/** Commits these files as they are to be, and gives the commit. */
export function committed(folder: string, files: Readonly<Record<string, string>>): string {
  for (const [path, text] of Object.entries(files)) put(join(folder, path), text);
  git(folder, "add", "--", ...Object.keys(files));
  git(folder, "commit", "-q", "-m", "a change");
  return git(folder, "rev-parse", "HEAD");
}
/** A world whose project is a repository of git's with one commit on `main`. The folder of bionic's is no part of it. */
export const repositoryWorld = (): World => inRepository(world());
/** Makes the project of a world such a repository. What `beside` names is no part of it either. */
export function inRepository(one: World, ...beside: readonly string[]): World {
  git(one.project, "init", "-q");
  git(one.project, "config", "user.name", "A Test");
  git(one.project, "config", "user.email", "test@example.invalid");
  committed(one.project, { ".gitignore": [".bionic/", ".worktrees/", ...beside, ""].join("\n") });
  return one;
}
/** Makes the project's repository one with no commit yet, on the branch it was on. bionic's own folder in it stays. */
export function withNoCommit({ project }: World): void {
  for (const name of git(project, "for-each-ref", "--format=%(refname)").split("\n")) git(project, "update-ref", "-d", name);
  git(project, "reflog", "expire", "--expire=now", "--all");
  git(project, "gc", "--quiet", "--prune=now");
}

// ---- the run

export const planAt = ({ project }: World): string => join(project, ".bionic/docs/plans/a.plan.md");
const line = (at: Timestamp, entry: Told): string => write(runRecord, { at, core: CORE, session: idOf("session", SESSION), call: null, override: null, entry });
export function keepInRun(one: World, at: Timestamp, entries: readonly Told[]): void {
  const record = keptAt(one, runRecord.place, { run: RUN });
  mkdirSync(dirname(record), { recursive: true, mode: 0o700 });
  appendFileSync(record, entries.map((entry) => `\n${line(at, entry)}`).join(""));
}
/** Begins the run at a moment, with the session as its orchestrator and this text as its plan. */
export function beginRun(one: World, at: Timestamp, plan: string): void {
  const { project } = one;
  put(planAt(one), plan);
  put(keptAt(one, runBegun.place, { run: RUN }), write(runBegun, { at, core: CORE, session: idOf("session", SESSION), bionic: "3.0.0", plan: planAt(one), project, recordFolder: join(project, ".bionic/docs/record"), beginsAgain: false }));
  keepInRun(one, at, [{ kind: "orchestrator-named", session: idOf("session", SESSION), from: null, direction: { how: "typed-command", said: "begin" } }]);
}
export const digestAt = (path: string) => digestOf(new Uint8Array(readFileSync(path)));
/** The principal's yes to the plan as it stands, with the question it was given to: a yes to one that nobody was shown counts for nothing. */
export function approvalOfPlan(one: World): readonly Told[] {
  const [reply, digest] = [idOf("reply", "r1"), digestAt(planAt(one))];
  return [
    { kind: "reply-awaited", reply, turn: 1, digest, replies: ["approve"], sentence: "May the plan be built?", replyLine: "approve" }, { kind: "reply-shown", reply },
    { kind: "approval-given", of: "plan", documents: [digest], commit: null, early: false, number: null, direction: { how: "waiting-reply", reply, said: "approve" } },
  ];
}
/** Each entry of the run's record. */
export const runEntriesOf = (one: World): readonly Told[] =>
  valueOf(read(runRecord, { ok: true, value: new Uint8Array(readFileSync(keptAt(one, runRecord.place, { run: RUN }))) })).entries.map(({ entry }) => entry);

// ---- an agent's work

/** Puts the brief of a document's name in the state folder, as it was rendered for the agent. */
export const keepBrief = (one: World, document: string, ...lines: readonly string[]): void =>
  put(join(one.project, ".bionic/state", ...renderedDocument.place.names.map((name) => (typeof name === "string" ? name : name.id === "run" ? RUN : document))), write(renderedDocument, { head: { document: "brief" }, body: `# A brief\n\n${lines.join("\n")}\n` }));
/** Makes a worktree for an agent from the head of the project's branch, with its entry in the store, and gives its folder. */
export function keepWorktree(one: World, worktree: string, agentName: string | null, at: Timestamp): string {
  const path = join(one.project, ".worktrees", worktree);
  git(one.project, "worktree", "add", "-q", "-b", `wt/${worktree}`, path);
  keepOwner(one, worktree, { at, agentName });
  return path;
}
/** Puts an entry there on whose a worktree is, whether it stands or not. */
export function keepOwner(one: World, worktree: string, more: Partial<WorktreeOwner>): void {
  const { project } = one;
  put(keptAt(one, worktreeOwner.place, { worktree }), write(worktreeOwner, {
    at: momentAt(1), core: CORE, session: idOf("session", SESSION), call: null, override: null, run: idOf("run", RUN), task: null, agentName: null, path: join(project, ".worktrees", worktree), branch: `wt/${worktree}`, base: idOf("commit", git(project, "rev-parse", "HEAD")),
    ...more,
  }));
}
