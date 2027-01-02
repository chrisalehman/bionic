// What a call of Claude's asks for, before any rule is asked about it: where each path it names leads and whose worktree that is, what a
// file says, and what the project's configuration says of the actions the principal is asked about.
import { parseId, type WorktreeId } from "../core/ids.ts";
import { isRooted, nameIn, pathIn, unfolded } from "../core/text/paths.ts";
import type { TaskWorktree } from "../domain/agents/types.ts";
import { NOWHERE, type noWriteIntoMemoryStore } from "../domain/permissions/places.ts";
import type { PushPlace } from "../domain/permissions/pushes.ts";
import { type Configuration, readConfiguration } from "../formats/documents/configuration.ts";
import { type WorktreeOwner, worktreeOwner } from "../formats/records/worktree-owner.ts";
import type { Environment } from "../system/environment.ts";
import { bytesOf } from "../system/files.ts";
import { COMMANDS } from "../system/git.ts";
import { namedFrom, resolved, standing } from "../system/paths.ts";
import type { Store } from "../system/store.ts";
import { type Checkout, known, worktreeOf } from "./checkout.ts";
import { askOrThrow } from "./git-answers.ts";
import { failsOnUnread, recordAt } from "./kept.ts";

/** What a rule is asked about. */
export type InputOf<Rule extends { readonly decide: (input: never) => unknown }> = Parameters<Rule["decide"]>[0];

// ---- where a path leads

/** The path as the call means it, whole. What goes up in it stays, since behind a link the disk may take it to another place. */
export function namedPath(path: string, { folder, home }: { readonly folder: string; readonly home: Environment["home"] }): string {
  if (path.startsWith("~/") && home.ok) return `${home.value}/${path.slice(2)}`;
  return isRooted(path) ? path : `${folder}/${path}`;
}

export interface Place {
  /** With nothing in it that goes up, as the harness writes it. */
  readonly path: string;
  /** Where that leads on the disk, and where the disk leads what the call gave, which goes up from the end of a link and not from where it stands. */
  readonly spots: readonly [string, string];
  readonly checkout: Checkout;
  readonly worktree: string | null;
}
export function placeOf(named: string, checkout: Checkout): Place {
  const path = unfolded(named);
  const [real, other] = [ledTo(path), ledTo(named)];
  return { path, spots: [real, other], checkout, worktree: worktreeOf(real, checkout) ?? worktreeOf(other, checkout) };
}
/** Where a path leads on the disk. It throws where that cannot be told, since every rule on a path rests on it. */
const ledTo = (path: string): string => known(resolved(path));

/** A worktree as its record says last. Undefined where there is no record of it. */
export const lastOfWorktree = async (worktree: WorktreeId, store: Store): Promise<WorktreeOwner | undefined> => (await recordAt(worktreeOwner, { worktree }, store, failsOnUnread)).at(-1);

/** The worktree that stands at the top of a checkout, as its record says last. Null where there is no record, or only one of another place: a record is of a name, and a worktree that somebody made elsewhere may have the same one. */
export async function worktreeRecordedAt(top: string, store: Store): Promise<(WorktreeOwner & Pick<TaskWorktree, "id">) | null> {
  const id = parseId("worktree", nameIn(top));
  const last = id.ok ? await lastOfWorktree(id.value, store) : undefined;
  return id.ok && last !== undefined && known(resolved(last.path)) === top ? { ...last, id: id.value } : null;
}

/** A worktree is known by its folder's name, and is whose its record says last. One that bionic did not make has no record. */
export async function ownerOf(path: string, store: Store): Promise<Pick<TaskWorktree, "id" | "path" | "agentName">> {
  const id = parseId("worktree", nameIn(path));
  if (!id.ok) throw new Error(`the worktree ${path} has a name that is no id`);
  const last = await lastOfWorktree(id.value, store);
  return { id: id.value, path, agentName: last?.agentName ?? null };
}

/**
 * What is asked about Claude Code's memory folders of each place that is written. One of them may itself be a link, so the text of a path
 * counts beside where it leads.
 */
export function memoryWritten(places: readonly Place[], claudeHome: string): readonly InputOf<typeof noWriteIntoMemoryStore>[] {
  const projects = pathIn(claudeHome, "projects");
  const real = ledTo(projects);
  return [
    { written: places.map(({ path }) => path), projects },
    { written: places.flatMap(({ spots }) => spots.flatMap((spot) => namedFrom(real, spot, ["memory"]) ?? [])), projects: real },
  ];
}

/** What git says of the folder a push runs in. Null where the text of the command names no one folder, or none is there. */
export async function placeOfAPush(folder: string | null): Promise<PushPlace | null> {
  if (folder === null || known(standing(ledTo(folder)))?.isDirectory() !== true) return null;
  const [branch, names, settings] = await Promise.all([askOrThrow(COMMANDS.branchAt(folder)), askOrThrow(COMMANDS.branchesAndTags(folder)), askOrThrow(COMMANDS.pushSettings(folder))]);
  // In a folder that is in no repository git refuses the push too.
  if (names === null) return NOWHERE;
  const under = (start: string): ReadonlySet<string> => new Set(names.flatMap((name) => (name.startsWith(start) ? [name.slice(start.length)] : [])));
  return { branch, branches: under("refs/heads/"), tags: under("refs/tags/"), settings: settings ?? [] };
}

// ---- the configuration as it stands

/** What a configuration says of the question, with what is wrong in its list whatever line that stands on. */
export function askedBy(text: string): { readonly asks: boolean; readonly commands: NonNullable<Configuration["values"]["screen-commands"]>; readonly faults: Configuration["faults"] } {
  const read = readConfiguration<never>({ ok: true, value: bytesOf(text) });
  if (!read.ok) throw new Error(`the configuration was not read: ${read.error.why}`);
  if (!read.value.found) return { asks: true, commands: [], faults: [] };
  const { values, faults } = read.value.value;
  return { asks: values["permission-screen"] !== "off", commands: values["screen-commands"] ?? [], faults: faults.flatMap((one) => ("key" in one && one.key === "screen-commands" ? [{ ...one, line: 0 }] : [])) };
}
