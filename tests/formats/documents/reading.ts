// What the tests of a person's documents and of the configuration share: a text read as the file it would be, and lines as the shell prints them.
import { type Result, succeeded } from "../../../payload/ts/core/result.ts";
import { type Configuration, readConfiguration } from "../../../payload/ts/formats/documents/configuration.ts";
import { readWrittenDocument, type WrittenDocument } from "../../../payload/ts/formats/documents/written-document.ts";
import type { ValueRead } from "../../../payload/ts/formats/format.ts";
import { bytesOf } from "../samples.ts";

/** The value of a file that is there and can be read. */
function valueOf<T>(reading: Result<ValueRead<T>, unknown>): T {
  if (!reading.ok || !reading.value.found) throw new Error(`nothing was read: ${JSON.stringify(reading)}`);
  return reading.value.value;
}
export const documentOf = (text: string): WrittenDocument => valueOf(readWrittenDocument(succeeded(bytesOf(text))));
export const configurationOf = (text: string): Configuration => valueOf(readConfiguration(succeeded(bytesOf(text))));

export const printed = (lines: readonly string[]): string => lines.map((line) => `${line}\n`).join("");
