// A format, with the one function that reads and the one that writes every format. They alone know how a version is carried, what
// a damaged line is, and that a file that is absent, one that is damaged and one that could not be read are three answers. A
// file's bytes come in and go out as values: nothing here opens a file.
import type { FixedName, Id, OwnedPath, OwningFolder } from "../core/ids.ts";
import { failed, type Result, succeeded } from "../core/result.ts";
import { fitted, inOrder, isObject, type Shape } from "./shape.ts";

// ---- where a kind of file lies

/** The three places of the store, and the folder of a run's documents, where the close-out leaves copies. */
export type StorePlace = "protected-store" | "state-folder" | "home-store" | "record-folder";

/** The part of a path that is the id of one thing, by the kind of the id. */
export interface IdPart<Kind extends string> {
  readonly id: Kind;
}
export const idPart = <const Kind extends string>(id: Kind): IdPart<Kind> => ({ id });

/** The path of every file of one kind: the owning folder it is in, and the names under it. */
export interface Place<Kind extends string = string> {
  readonly in: StorePlace;
  readonly names: readonly (FixedName | IdPart<Kind>)[];
}
/** The ids a place is filled in with, each under the name of its kind. */
export type IdsOf<Kind extends string> = { readonly [One in Kind]: Id<One> };

/** The path of one file. A folder of another kind, or an id that is not there, is a fault of the program, so it throws. */
export function pathOf<Kind extends string>(owner: OwningFolder, place: Place<Kind>, ids: IdsOf<Kind>): OwnedPath {
  if (owner.kind !== place.in) throw new Error(`a file of the ${place.in} has no path in the ${owner.kind}`);
  const names = place.names.map((name) => {
    if (typeof name === "string") return name;
    const found: Id<string> | undefined = ids[name.id];
    if (found === undefined) throw new Error(`no ${name.id} was given for the path`);
    return found;
  });
  return { owner, names };
}

// ---- the formats

interface Named<Kind extends string> {
  /** The format's name, which every object and every line of it carries. */
  readonly name: string;
  readonly place: Place<Kind>;
  /** In the run's record folder, for a kind the close-out copies there. */
  readonly copy?: Place<never>;
}
interface Versioned<T> {
  readonly name: string;
  /** Within one version the shape is closed, so a change of the shape is a new version. */
  readonly version: number;
  readonly shape: Shape<T>;
}
/** One entry to a line, in JSON. Entries are only ever added at the end. `T` is an entry. */
export interface RecordFormat<T, Kind extends string = string> extends Named<Kind>, Versioned<T> {
  readonly form: "record";
}
/** One JSON object, put under a name that must not exist yet. */
export interface OneUseFormat<T, Kind extends string = string> extends Named<Kind>, Versioned<T> {
  readonly form: "one-use-file";
}
/** One JSON object, replaced whole by its one kind of writer. */
export interface SingleValueFormat<T, Kind extends string = string> extends Named<Kind>, Versioned<T> {
  readonly form: "single-value";
}
/** Markdown somebody reads. Its first line is a comment with the format, the version and `T`; the program reads no fact from the rest. */
export interface DocumentFormat<T, Kind extends string = string> extends Named<Kind>, Versioned<T> {
  readonly form: "document";
}
/** The bytes of a document as somebody wrote it. They are compared with the document, so they carry nothing of bionic's: the name vouches for them. */
export interface CopyFormat extends Named<"digest"> {
  readonly form: "copy";
  readonly digestOf: (bytes: Uint8Array) => Id<"digest">;
}
/** What a kind the close-out copies has beside its form. */
export interface CopiedOut {
  readonly copy: Place<never>;
}
export type Format = RecordFormat<unknown> | OneUseFormat<unknown> | SingleValueFormat<unknown> | DocumentFormat<unknown> | CopyFormat;

/** A rendered document: what its first line carries, and the Markdown under it. */
export interface Rendered<T> {
  readonly head: T;
  readonly body: string;
}

// ---- what a reading gives

/** Why a line or a file is not what its format says. A member is named as the format names it, and never by what the file holds. */
export type Damage =
  | { readonly how: "not-text" | "not-json" | "not-this-format" }
  | { readonly how: "wrong-shape"; readonly member: string };
/** A line without its line end was cut short. No entry is read from it, even where what is there would be one. */
export type DamagedLine = { readonly line: number } & (Damage | { readonly how: "no-line-end" });

/** What a record holds. The damaged lines are listed and never passed over in silence; whether they matter is for whoever asked. */
export interface RecordRead<T> {
  readonly found: boolean;
  readonly entries: readonly T[];
  readonly damaged: readonly DamagedLine[];
}
/** What a file of one value holds. Only an absent file holds nothing. */
export type ValueRead<T> = { readonly found: false } | { readonly found: true; readonly value: T };

/** The file is of a version this program does not know. It is not read as if it were known, and nothing is written to it. */
export interface UnknownVersion {
  readonly why: "unknown-version";
  readonly format: string;
  readonly version: number;
  /** The line of a record it stands in, and null for a file of one value. */
  readonly line: number | null;
  readonly knows: readonly number[];
}
/** `cut-short`: the file ends before its value does, as an empty one does. `not-its-name`: a copy's bytes do not give its name. */
export type DamagedFile = { readonly why: "damaged"; readonly format: string } & (Damage | { readonly how: "cut-short" | "not-its-name" });
export type NotRead = UnknownVersion | DamagedFile;

/** A file's bytes, null where there is no such file, or why the system could not read it. */
export type Contents<E> = Result<Uint8Array | null, E>;

// ---- reading

const LINE_FEED = 10;
/** A byte order mark is kept, so that a file that has one is no JSON. */
const utf8 = new TextDecoder("utf-8", { fatal: true, ignoreBOM: true });

/** What a parser that throws gives, and null where it throws. */
function attempt<T>(parse: () => T): { readonly given: T } | null {
  try {
    return { given: parse() };
  } catch {
    return null;
  }
}

/** One JSON text of a format: the value it carries, less the format's name and version. */
function readObject<T>(format: Versioned<T>, bytes: Uint8Array): Result<T, Damage | { readonly how: "unknown-version"; readonly version: number }> {
  const text = attempt(() => utf8.decode(bytes));
  if (text === null) return failed({ how: "not-text" });
  const json = attempt((): unknown => JSON.parse(text.given));
  if (json === null) return failed({ how: "not-json" });
  if (!isObject(json.given) || json.given["format"] !== format.name) return failed({ how: "not-this-format" });
  const { format: _, version, ...rest } = json.given;
  if (typeof version !== "number" || !Number.isSafeInteger(version) || version < 1) return failed({ how: "wrong-shape", member: "version" });
  if (version !== format.version) return failed({ how: "unknown-version", version });
  const value = fitted(format.shape, rest);
  return value.ok ? value : failed({ how: "wrong-shape", member: value.error.member });
}

const unknownVersion = (format: Versioned<unknown>, version: number, line: number | null): UnknownVersion =>
  ({ why: "unknown-version", format: format.name, version, line, knows: [format.version] });

function readRecord<T>(format: RecordFormat<T>, bytes: Uint8Array): Result<RecordRead<T>, NotRead> {
  const entries: T[] = [];
  const damaged: DamagedLine[] = [];
  for (let from = 0, line = 1; from < bytes.length; line += 1) {
    const end = bytes.indexOf(LINE_FEED, from);
    if (end === -1) {
      damaged.push({ line, how: "no-line-end" });
      break;
    }
    // A writer puts a line feed before its entry too, so that a line another one left cut short does not spoil it. Hence the empty lines.
    if (end > from) {
      const entry = readObject(format, bytes.subarray(from, end));
      if (entry.ok) entries.push(entry.value);
      else if (entry.error.how === "unknown-version") return failed(unknownVersion(format, entry.error.version, line));
      else damaged.push({ line, ...entry.error });
    }
    from = end + 1;
  }
  return succeeded({ found: true, entries, damaged });
}

const damagedFile = (format: Versioned<unknown>, damage: Damage | { readonly how: "cut-short" }): Result<never, NotRead> =>
  failed({ why: "damaged", format: format.name, ...damage });

function readValue<T>(format: Versioned<T>, bytes: Uint8Array): Result<T, NotRead> {
  if (bytes.length === 0) return damagedFile(format, { how: "cut-short" });
  const value = readObject(format, bytes);
  if (value.ok) return value;
  return value.error.how === "unknown-version" ? failed(unknownVersion(format, value.error.version, null)) : damagedFile(format, value.error);
}

/** What stands round the head of a rendered document, so that what shows the Markdown does not show it. */
const COMMENT = { opens: "<!-- ", closes: " -->" } as const;

function readDocument<T>(format: DocumentFormat<T>, bytes: Uint8Array): Result<Rendered<T>, NotRead> {
  const end = bytes.indexOf(LINE_FEED);
  if (end === -1) return damagedFile(format, { how: "cut-short" });
  const text = attempt(() => ({ line: utf8.decode(bytes.subarray(0, end)), body: utf8.decode(bytes.subarray(end + 1)) }));
  if (text === null) return damagedFile(format, { how: "not-text" });
  const { line, body } = text.given;
  if (!line.startsWith(COMMENT.opens) || !line.endsWith(COMMENT.closes)) return damagedFile(format, { how: "not-this-format" });
  const head = readValue(format, bytes.subarray(COMMENT.opens.length, end - COMMENT.closes.length));
  return head.ok ? succeeded({ head: head.value, body }) : head;
}

/**
 * Reads a file of any format. The system's own error goes through as it came, so that a file that could not be read is never
 * taken for one that holds nothing. A copy is asked for by its digest, because only its name says what it should hold.
 */
export function read<T, E>(format: RecordFormat<T>, contents: Contents<E>): Result<RecordRead<T>, E | NotRead>;
export function read<T, E>(format: OneUseFormat<T> | SingleValueFormat<T>, contents: Contents<E>): Result<ValueRead<T>, E | NotRead>;
export function read<T, E>(format: DocumentFormat<T>, contents: Contents<E>): Result<ValueRead<Rendered<T>>, E | NotRead>;
export function read<E>(format: CopyFormat, contents: Contents<E>, digest: Id<"digest">): Result<ValueRead<Uint8Array>, E | NotRead>;
export function read(format: Format, contents: Contents<unknown>, digest?: Id<"digest">): Result<unknown, unknown> {
  if (!contents.ok) return contents;
  const bytes = contents.value;
  if (bytes === null) return succeeded(format.form === "record" ? { found: false, entries: [], damaged: [] } : { found: false });
  if (format.form === "record") return readRecord(format, bytes);
  const value = format.form === "document" ? readDocument(format, bytes)
    : format.form !== "copy" ? readValue(format, bytes)
    : format.digestOf(bytes) === digest ? succeeded(bytes)
    : failed({ why: "damaged", format: format.name, how: "not-its-name" });
  return value.ok ? succeeded({ found: true, value: value.value }) : value;
}

// ---- writing

/** The object that is kept: the format and the version, then the members in their order. A value its format does not take is a fault of the program, so it throws. */
function kept(format: Versioned<unknown>, value: unknown): object {
  const fit = fitted(format.shape, value);
  if (!fit.ok) throw new Error(`no ${format.name}: ${fit.error.member === "" ? "the value" : `its member ${fit.error.member}`} is not as the format says`);
  return Object.assign({ format: format.name, version: format.version }, inOrder(format.shape, value));
}
const bytesOf = (text: string): Uint8Array => new TextEncoder().encode(text);

/** The bytes of a file of any format. For a record they are one entry without a line feed: whoever adds it puts one before it and one after. */
export function write<T>(format: RecordFormat<T> | OneUseFormat<T> | SingleValueFormat<T>, value: NoInfer<T>): Uint8Array;
export function write<T>(format: DocumentFormat<T>, value: Rendered<NoInfer<T>>): Uint8Array;
export function write(format: CopyFormat, value: Uint8Array): Uint8Array;
export function write(format: Format, value: unknown): Uint8Array {
  if (format.form === "record") return bytesOf(JSON.stringify(kept(format, value)));
  if (format.form === "one-use-file" || format.form === "single-value") return bytesOf(`${JSON.stringify(kept(format, value), null, 2)}\n`);
  if (format.form === "document" && isObject(value) && typeof value["body"] === "string") {
    return bytesOf(`${COMMENT.opens}${JSON.stringify(kept(format, value["head"]))}${COMMENT.closes}\n${value["body"]}`);
  }
  if (format.form === "copy" && value instanceof Uint8Array) return value;
  throw new Error(`no ${format.name}: the value is not as the format says`);
}
