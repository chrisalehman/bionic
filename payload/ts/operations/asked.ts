// What a call of Claude's asks for, before any rule is asked about it: where each path it names leads and whose worktree that is, what a
// file says, and what the project's configuration says of the actions the principal is asked about.
import { parseId } from "../core/ids.ts";
import { isRooted, nameIn, unfolded } from "../core/text/paths.ts";
import type { TaskWorktree } from "../domain/agents/types.ts";
import { type Configuration, readConfiguration } from "../formats/documents/configuration.ts";
import { worktreeOwner } from "../formats/records/worktree-owner.ts";
import type { Environment } from "../system/environment.ts";
import { bytesOf } from "../system/files.ts";
import { resolved } from "../system/paths.ts";
import type { Store } from "../system/store.ts";
import { type Checkout, known, worktreeOf } from "./checkout.ts";
import { failsOnUnread, recordAt } from "./kept.ts";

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

/** A worktree is known by its folder's name, and is whose its record says last. One that bionic did not make has no record. */
export async function ownerOf(path: string, store: Store): Promise<Pick<TaskWorktree, "id" | "path" | "agentName">> {
  const id = parseId("worktree", nameIn(path));
  if (!id.ok) throw new Error(`the worktree ${path} has a name that is no id`);
  const last = (await recordAt(worktreeOwner, { worktree: id.value }, store, failsOnUnread)).at(-1);
  return { id: id.value, path, agentName: last?.agentName ?? null };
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
