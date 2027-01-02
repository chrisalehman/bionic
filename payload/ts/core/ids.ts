// What names one thing and no other: an id, a name of bionic's own, a process, and the path made from them. A type here is
// made by its one maker, so a value that has it has passed that maker's check.
import { failed, type Result, succeeded } from "./result.ts";
import type { Timestamp } from "./time.ts";

declare const idOf: unique symbol;
/** An id of one kind of thing. It is text wherever text is asked, and no other kind's id is it. */
export type Id<Kind extends string> = string & { readonly [idOf]: Kind };

/** The ids more than one folder names. A module that alone names a kind writes `Id<"its kind">` itself. */
export type SessionId = Id<"session">;
/** A run is known by its name. */
export type RunName = Id<"run">;
export type AgentId = Id<"agent">;
export type TaskId = Id<"task">;
export type ToolCallId = Id<"tool-call">;
export type DecisionId = Id<"decision">;
export type WorktreeId = Id<"worktree">;

/** It names no text, because the text comes from outside and may be anything. */
export interface IdRefusal {
  readonly of: string;
  readonly why: "empty" | "too-long" | "character" | "form";
}

/** With an ending, an id of this length still fits the 255 bytes a file's name may have. */
const LONGEST = 128;

/**
 * The kinds whose ids are written in one form alone: a commit by the whole name git gives it, and a SHA-256. Without it a branch's
 * name would pass for a commit, and what was shown at one commit would stand for whatever the branch holds later.
 */
const FORMS: ReadonlyMap<string, RegExp> = new Map([["commit", /^(?:[0-9a-f]{40}|[0-9a-f]{64})$/], ["digest", /^[0-9a-f]{64}$/]]);

const CHARACTERS = /^[A-Za-z0-9_-]+$/;
const isId = <Kind extends string>(kind: Kind, text: string): text is Id<Kind> =>
  text.length <= LONGEST && CHARACTERS.test(text) && FORMS.get(kind)?.test(text) !== false;

/**
 * The one maker of an id. It admits letters, digits, `-` and `_`, so an id can be a file's name and never a way out of a
 * folder. An id may begin with `-`: a program that is handed one must be told where its options end.
 */
export function parseId<const Kind extends string>(kind: Kind, text: string): Result<Id<Kind>, IdRefusal> {
  if (isId(kind, text)) return succeeded(text);
  return failed({ of: kind, why: text === "" ? "empty" : text.length > LONGEST ? "too-long" : CHARACTERS.test(text) ? "form" : "character" });
}

/** An id of a form the program itself gives, which has to be one. */
export function named<const Kind extends string>(kind: Kind, text: string): Id<Kind> {
  const id = parseId(kind, text);
  if (!id.ok) throw new Error(`${text} is no name for one ${kind}`);
  return id.value;
}

declare const fixed: unique symbol;
/** A name of bionic's own for a file or a folder, such as `record.jsonl`. */
export type FixedName = string & { readonly [fixed]: true };

const isFixedName = (text: string): text is FixedName => /^[A-Za-z0-9._-]+$/.test(text) && text !== "." && text !== "..";

/** The name itself where it is a literal, and nothing where any part of it is known only while running. */
type Literal<Name extends string> = {} extends Readonly<Record<Name, 1>> ? never : Name;

/** Takes a literal of the source. One that is no name is a fault of the program, so it throws. */
export function fixedName<const Name extends string>(name: Literal<Name>): FixedName {
  const text: string = name;
  if (!isFixedName(text)) throw new Error(`not a fixed name: ${JSON.stringify(text)}`);
  return text;
}

declare const proved: unique symbol;
/** A folder bionic made. Only `system/` makes one, by its proof; nothing else can write this type down. */
export interface OwningFolder<Kind extends string = string> {
  readonly kind: Kind;
  readonly path: string;
  readonly [proved]: true;
}

/** A place under a folder bionic made. With no names it is that folder itself. */
export interface OwnedPath {
  readonly owner: OwningFolder;
  readonly names: readonly (Id<string> | FixedName)[];
}

/** A process. The system gives a number out again, so the moment it started tells it from a later one. */
export interface ProcessIdentity {
  readonly pid: number;
  readonly startedAt: Timestamp;
}
export const isSameProcess = (one: ProcessIdentity, other: ProcessIdentity): boolean => one.pid === other.pid && one.startedAt === other.startedAt;
