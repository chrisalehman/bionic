// A file that could not be read, or is damaged, is never taken for one that holds nothing. The section runs over every line of the
// table of formats, on the samples under formats/.
import "./preload.ts";
import { describe, expect, test } from "bun:test";
import { failed, succeeded } from "../payload/ts/core/result.ts";
import type { Format } from "../payload/ts/formats/format.ts";
import { formats } from "../payload/ts/formats/table.ts";
import { bytesOf, joined, LINE_FEED, readAny, samplesOf } from "./formats/samples.ts";

const EMPTY = new Uint8Array();
/** What an empty file is, by its form. Only a record may be empty: each other kind is written whole or not at all. */
const EMPTY_IS = { "record": null, "one-use-file": "cut-short", "single-value": "cut-short", "document": "cut-short", "copy": "not-its-name" } as const satisfies Record<Format["form"], string | null>;

describe("UNREAD", () => {
  test("the table has its formats, and each form that an empty file is told for is there", () => {
    expect(new Set(formats.map(({ form }) => form))).toEqual(new Set(["record", "one-use-file", "single-value", "document", "copy"]));
  });

  for (const format of formats) {
    const samples = samplesOf(format);

    test(`${format.name}: unreadable, absent and empty are three answers, and the unreadable one says why`, () => {
      for (const { bytes } of samples) {
        const unreadable = { why: "unreadable", detail: "permission denied" };
        expect(readAny(format, failed(unreadable), bytes)).toEqual({ ok: false, error: unreadable });
        expect(readAny(format, succeeded(null), bytes)).toEqual({ ok: true, value: { found: false, values: [], damaged: [] } });
        const empty = readAny(format, succeeded(EMPTY), bytes);
        if (format.form === "record") expect(empty).toEqual({ ok: true, value: { found: true, values: [], damaged: [] } });
        else expect(empty).toEqual({ ok: false, error: { why: "damaged", format: format.name, how: EMPTY_IS[format.form] } });
      }
    });

    test(`${format.name}: a file cut short at any byte gives an error, or what it does hold with the cut line listed`, () => {
      for (const { bytes } of samples) {
        const whole = readAny(format, succeeded(bytes), bytes);
        if (!whole.ok) throw new Error("the sample does not read");
        // Under a document's first line no byte is missed, because no fact is read from there.
        const last = format.form === "document" ? bytes.indexOf(10) + 1 : bytes.length;
        // Each record is cut in its first lines, and in each place of them.
        const ends = Array.from({ length: Math.min(last, 3000) }, (_, index) => index).slice(1);
        let errors = 0;
        for (const end of ends) {
          const cut = readAny(format, succeeded(bytes.slice(0, end)), bytes);
          if (format.form !== "record") {
            errors += cut.ok ? 0 : 1;
            // Without its last line feed a value is still whole.
            if (cut.ok) expect([end, cut]).toEqual([bytes.length - 1, whole]);
            continue;
          }
          if (!cut.ok) throw new Error(`a record cut at ${end} gives an error`);
          const before = bytes.slice(0, end);
          const midLine = before.at(-1) !== 10;
          const lines = before.filter((byte) => byte === 10).length;
          expect(cut.value.values).toEqual(whole.value.values.slice(0, cut.value.values.length));
          expect(cut.value.values.length).toBe(Math.floor(lines / 2));
          expect(cut.value.damaged).toEqual(midLine ? [{ line: lines + 1, how: "no-line-end" }] : []);
          errors += midLine ? 1 : 0;
        }
        expect(errors).toBeGreaterThan(5);
      }
    });

    test(`${format.name}: damage is an error that says its kind, or is listed by its line beside every entry that is whole`, () => {
      const damages = [
        { text: bytesOf("{\"format\":"), how: "not-json" },
        { text: bytesOf("\ufeff{}"), how: "not-json" },
        { text: Uint8Array.of(0x7b, 0xff, 0x7d), how: "not-text" },
        { text: bytesOf("[]"), how: "not-this-format" },
        { text: bytesOf("null"), how: "not-this-format" },
        { text: bytesOf("{}"), how: "not-this-format" },
        { text: bytesOf("{\"format\":\"another\",\"version\":1}"), how: "not-this-format" },
      ] as const;
      for (const { bytes } of samples) {
        const whole = readAny(format, succeeded(bytes), bytes);
        if (!whole.ok) throw new Error("the sample does not read");
        for (const { text, how } of damages) {
          if (format.form === "record") {
            // A writer that was stopped leaves its line without an end, and the next writer's line feed ends it.
            const held = readAny(format, succeeded(joined([bytes, text, LINE_FEED, bytes])), bytes);
            const line = bytes.filter((byte) => byte === 10).length + 1;
            expect(held).toEqual({ ok: true, value: { found: true, values: [...whole.value.values, ...whole.value.values], damaged: [{ line, how }] } });
            continue;
          }
          const damaged = format.form === "document" ? joined([bytesOf("<!-- "), text, bytesOf(" -->\n# T4\n")]) : text;
          expect(readAny(format, succeeded(damaged), bytes)).toEqual({ ok: false, error: { why: "damaged", format: format.name, how: format.form === "copy" ? "not-its-name" : how } });
        }
        if (format.form === "document") {
          expect(readAny(format, succeeded(bytesOf("# T4\n")), bytes)).toEqual({ ok: false, error: { why: "damaged", format: format.name, how: "not-this-format" } });
        }
      }
    });
  }

  test("one byte that is no text spoils its own line, which is listed, and is not read as another character", () => {
    for (const format of formats.filter(({ form }) => form === "record")) {
      for (const { bytes } of samplesOf(format)) {
        const whole = readAny(format, succeeded(bytes), bytes);
        if (!whole.ok) throw new Error("the sample does not read");
        // The last letter of the second entry that stands in quotes, so that with any other character there the line is still JSON.
        const end = bytes.indexOf(10, bytes.indexOf(10, bytes.indexOf(10, 1) + 1) + 1);
        const broken = bytes.with(bytes.lastIndexOf(0x22, end) - 1, 0xff);
        expect(readAny(format, succeeded(broken), bytes)).toEqual({ ok: true, value: { found: true, values: whole.value.values.filter((_, index) => index !== 1), damaged: [{ line: 4, how: "not-text" }] } });
      }
    }
  });
});
