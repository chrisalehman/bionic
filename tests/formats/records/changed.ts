// A record's sample with one of its lines changed: what is then no longer read, and which line is named as damaged. A test of one
// record says with it what an entry must hold, and proves beside it that the same change reads where the member is as it must be.
import { succeeded } from "../../../payload/ts/core/result.ts";
import { type DamagedLine, read, type RecordFormat, type RecordRead } from "../../../payload/ts/formats/format.ts";
import { jsonOf, objectOf, samplesOf } from "../samples.ts";

export type Line = Readonly<Record<string, unknown>>;
export interface Changed<T> {
  /** The entries that are no longer read. */
  readonly lost: readonly T[];
  readonly damaged: readonly DamagedLine[];
}

/** What a record holds. One that gives an error is a fault of the case. */
export function held<T>(format: RecordFormat<T>, bytes: Uint8Array): RecordRead<T> {
  const record = read(format, succeeded(bytes));
  if (!record.ok) throw new Error(`no record: ${JSON.stringify(record.error)}`);
  return record.value;
}

/** Each entry of a sample has an empty line before it. */
export const lineOf = (index: number): number => 2 * index + 2;

/** The one sample of a record, its entries, and the reading of it with one entry changed. */
export function sampleOf<T>(format: RecordFormat<T>): { readonly bytes: Uint8Array; readonly entries: readonly T[]; readonly without: (index: number, change: (line: Line) => unknown) => Changed<T> } {
  const [sample, another] = samplesOf(format);
  if (sample === undefined || another !== undefined) throw new Error(`${format.name} has another number of samples than one`);
  const { entries } = held(format, sample.bytes);
  const lines = jsonOf(format, sample);
  return {
    bytes: sample.bytes,
    entries,
    without: (index, change) => {
      const line = lines[index];
      if (line === undefined) throw new Error(`the sample has no entry ${index}`);
      const record = held(format, line.put(JSON.stringify(change(objectOf(JSON.parse(line.json) as unknown)))));
      const kept = new Set(record.entries.map((entry) => JSON.stringify(entry)));
      return { lost: entries.filter((entry) => !kept.has(JSON.stringify(entry))), damaged: record.damaged };
    },
  };
}
export const lostAt = <T>(index: number, whole: T, member: string): Changed<T> => ({ lost: [whole], damaged: [{ line: lineOf(index), how: "wrong-shape", member }] });

/** The entry of a line with one member set, or left out where it is undefined. */
export const withMember = (name: string, value: unknown) => (line: Line): unknown => ({ ...line, entry: { ...objectOf(line["entry"]), [name]: value } });
/** The same of a member that stands beside the entry. */
export const withHead = (name: string, value: unknown) => (line: Line): unknown => ({ ...line, [name]: value });
