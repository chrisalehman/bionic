// The sample files of each format: made-up files as they lie on the disk, each named for its format. What a file of one value cannot
// hold at once, such as two answers to one call, stands in more than one file, with a word of its own after the format's name. A test
// that runs over the table of formats takes them from here, so a format without a sample fails and none is passed over.
import { readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { type Id, parseId } from "../../payload/ts/core/ids.ts";
import { failed, type Result, succeeded } from "../../payload/ts/core/result.ts";
import { isObject } from "../../payload/ts/formats/shape.ts";
import { type Contents, type DamagedLine, type Format, type NotRead, read, type Rendered, write } from "../../payload/ts/formats/format.ts";

export interface Sample {
  readonly file: string;
  readonly bytes: Uint8Array;
}

const files: readonly Sample[] = readdirSync(import.meta.dir, { recursive: true, withFileTypes: true })
  .filter((one) => one.isFile() && /\.(jsonl?|md)$/.test(one.name))
  .map((one) => ({ file: one.name, bytes: new Uint8Array(readFileSync(join(one.parentPath, one.name))) }))
  .sort((a, b) => (a.file < b.file ? -1 : 1));

const formatOf = (sample: Sample): string => sample.file.split(".")[0] ?? "";

/** The samples of one format. One that has none is a fault, since no test may pass for want of a file. */
export function samplesOf(format: Format): readonly Sample[] {
  const own = files.filter((one) => formatOf(one) === format.name);
  if (own.length === 0) throw new Error(`no sample of ${format.name} under tests/formats/`);
  return own;
}
export const samplesOfNoFormat = (formats: readonly Format[]): readonly string[] => files.filter((one) => !formats.some(({ name }) => name === formatOf(one))).map(({ file }) => file);

/** What any file holds: its entries where it is a record, and otherwise its one value, or none where there is no file. */
export interface Holds {
  readonly found: boolean;
  readonly values: readonly unknown[];
  readonly damaged: readonly DamagedLine[];
}

/** `read`, for a test that goes over formats of every form. A copy is asked for by the digest of `named`, which stands for its name. */
export function readAny<E>(format: Format, contents: Contents<E>, named: Uint8Array): Result<Holds, E | NotRead> {
  const one = (value: Result<{ readonly found: false } | { readonly found: true; readonly value: unknown }, E | NotRead>): Result<Holds, E | NotRead> =>
    value.ok ? succeeded({ found: value.value.found, values: value.value.found ? [value.value.value] : [], damaged: [] }) : failed(value.error);
  switch (format.form) {
    case "record": {
      const record = read(format, contents);
      return record.ok ? succeeded({ found: record.value.found, values: record.value.entries, damaged: record.value.damaged }) : record;
    }
    case "copy":
      return one(read(format, contents, format.digestOf(named)));
    case "document":
      return one(read(format, contents));
    default:
      return one(read(format, contents));
  }
}

/** A test that builds one value from another asks for its members by name. */
export function objectOf(value: unknown): Readonly<Record<string, unknown>> {
  if (!isObject(value)) throw new Error(`no object: ${JSON.stringify(value)}`);
  return value;
}
export const isRendered = (value: unknown): value is Rendered<unknown> => typeof value === "object" && value !== null && "head" in value && "body" in value && typeof value.body === "string";

/** `write`, for the same tests: the bytes of a whole file, where each entry of a record has a line feed before it. */
export function writeAny(format: Format, values: readonly unknown[]): Uint8Array {
  if (format.form === "record") return bytesOf(values.map((entry) => `\n${write(format, entry)}`).join(""));
  const [value] = values;
  if (format.form === "copy" && value instanceof Uint8Array) return value;
  if (format.form === "document" && isRendered(value)) return bytesOf(write(format, value));
  if (format.form === "one-use-file" || format.form === "single-value") return bytesOf(write(format, value));
  throw new Error(`this is no value of ${format.name}`);
}

export const LINE_FEED = Uint8Array.of(10);
export const joined = (parts: readonly Uint8Array[]): Uint8Array => new Uint8Array(Buffer.concat([...parts]));
export const bytesOf = (text: string): Uint8Array => new TextEncoder().encode(text);
export const textOf = (bytes: Uint8Array): string => new TextDecoder().decode(bytes);

/** The JSON texts of a sample, each with the bytes round it: one to a line of a record, the whole of a file of one value, and the first line of a document. */
export function jsonOf(format: Format, sample: Sample): readonly { readonly json: string; readonly put: (json: string) => Uint8Array }[] {
  const text = textOf(sample.bytes);
  if (format.form === "copy") return [];
  if (format.form === "document") {
    const json = text.slice("<!-- ".length, text.indexOf(" -->\n"));
    return [{ json, put: (other) => bytesOf(text.replace(json, () => other)) }];
  }
  if (format.form !== "record") return [{ json: text, put: bytesOf }];
  const lines = text.split("\n");
  return lines.flatMap((json, index) => (json === "" ? [] : [{ json, put: (other: string): Uint8Array => bytesOf(lines.with(index, other).join("\n")) }]));
}

/** An id a case is built from. One that is none is a fault of the case. */
export function idOf<const Kind extends string>(kind: Kind, text: string): Id<Kind> {
  const id = parseId(kind, text);
  if (!id.ok) throw new Error(`this case is built from no ${kind} id: ${text}`);
  return id.value;
}
