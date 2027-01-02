// A change to the store as a value. A pure function returns the changes it wants made; the code that applies them writes each value by
// its format and puts it in its place. A change names its file by ids and never by a path, so what decides knows no folder.
import type { Id } from "../core/ids.ts";
import type { CopiedOut, CopyFormat, DocumentFormat, Format, IdsOf, OneUseFormat, RecordFormat, Rendered, SingleValueFormat } from "./format.ts";

/** The ids that fill in the format's place. */
interface Kept<Of extends Format> {
  readonly format: Of;
  readonly ids: Readonly<Record<string, Id<string>>>;
}

export type Change =
  /** Adds an entry at the end of a record. */
  | (Kept<RecordFormat<unknown>> & { readonly change: "add-entry"; readonly entry: unknown })
  /** Puts a one-use file under its name. Where the name is there already, another one was first. */
  | (Kept<OneUseFormat<unknown>> & { readonly change: "claim-name"; readonly value: unknown })
  | (Kept<SingleValueFormat<unknown>> & { readonly change: "replace-value"; readonly value: unknown })
  /** Afterwards there is no such file. */
  | (Kept<SingleValueFormat<unknown>> & { readonly change: "clear-value" })
  /** Afterwards the folder in which this file lies is gone, with all it holds. */
  | (Kept<RecordFormat<unknown> | SingleValueFormat<unknown>> & { readonly change: "clear-folder" })
  | (Kept<DocumentFormat<unknown>> & { readonly change: "write-document"; readonly document: Rendered<unknown> })
  /** Keeps a document's bytes under their digest. Where they are kept already, nothing changes. */
  | (Kept<CopyFormat> & { readonly change: "keep-copy"; readonly bytes: Uint8Array })
  /** Copies a file as it stands into the run's record folder. */
  | (Kept<(RecordFormat<unknown> | DocumentFormat<unknown>) & CopiedOut> & { readonly change: "copy-out" });

/** What doing a change gave. A name that another one holds is an answer and no error. */
export type ChangeResult =
  | { readonly gave: "done" }
  | { readonly gave: "name-taken" }
  | { readonly gave: "failed"; readonly why: string };

/** Why a change was not made. Null where it was made. */
export const notKept = (result: ChangeResult): string | null => (result.gave === "done" ? null : result.gave === "failed" ? result.why : result.gave);

/** What a pure function of an operation gives: its result, and the changes to make, in order. */
export interface Decided<T> {
  readonly result: T;
  readonly changes: readonly Change[];
}

// The makers are where the compiler holds a value to its format, and the ids to the format's place.

export const addEntry = <T, Kind extends string>(format: RecordFormat<T, Kind>, ids: IdsOf<NoInfer<Kind>>, entry: NoInfer<T>): Change => ({ change: "add-entry", format, ids, entry });
export const claimName = <T, Kind extends string>(format: OneUseFormat<T, Kind>, ids: IdsOf<NoInfer<Kind>>, value: NoInfer<T>): Change => ({ change: "claim-name", format, ids, value });
export const replaceValue = <T, Kind extends string>(format: SingleValueFormat<T, Kind>, ids: IdsOf<NoInfer<Kind>>, value: NoInfer<T>): Change => ({ change: "replace-value", format, ids, value });
export const clearValue = <Kind extends string>(format: SingleValueFormat<unknown, Kind>, ids: IdsOf<NoInfer<Kind>>): Change => ({ change: "clear-value", format, ids });
/** Of a file whose folder is that of one thing, by its id. Any other folder holds what is no one thing's, the whole store above all, so to ask for it is a fault of the program. */
export function clearFolder<Kind extends string>(format: RecordFormat<unknown, Kind> | SingleValueFormat<unknown, Kind>, ids: IdsOf<NoInfer<Kind>>): Change {
  const folder = format.place.names.at(-2);
  if (folder === undefined || typeof folder === "string") throw new Error(`the folder of ${format.name} is that of no one thing`);
  return { change: "clear-folder", format, ids };
}
export const writeDocument = <T, Kind extends string>(format: DocumentFormat<T, Kind>, ids: IdsOf<NoInfer<Kind>>, document: Rendered<NoInfer<T>>): Change => ({ change: "write-document", format, ids, document });
export const keepCopy = (format: CopyFormat, bytes: Uint8Array): Change => ({ change: "keep-copy", format, ids: { digest: format.digestOf(bytes) }, bytes });
export const copyOut = <Kind extends string>(format: (RecordFormat<unknown, Kind> | DocumentFormat<unknown, Kind>) & CopiedOut, ids: IdsOf<NoInfer<Kind>>): Change => ({ change: "copy-out", format, ids });
