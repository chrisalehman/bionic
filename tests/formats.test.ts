// The formats of the store, each held to its samples: every file says its format and version, what is written comes back equal, and a
// program that is not bionic can read it. Each section runs over every line of the table of formats, so a format with no sample fails.
import "./preload.ts";
import { describe, expect, expectTypeOf, test } from "bun:test";
import { spawnSync } from "node:child_process";
import { mkdtempSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { fixedName, type Id, type OwningFolder } from "../payload/ts/core/ids.ts";
import type { MaskedText } from "../payload/ts/core/mask.ts";
import { failed, type Result, succeeded } from "../payload/ts/core/result.ts";
import { addEntry, type Change, claimName, clearFolder, clearValue, copyOut, keepCopy, replaceValue, writeDocument } from "../payload/ts/formats/change.ts";
import { toolCallClaim } from "../payload/ts/formats/claims/tool-call-claim.ts";
import { documentCopy } from "../payload/ts/formats/claims/document-copy.ts";
import { renderedDocument } from "../payload/ts/formats/documents/rendered-document.ts";
import { type Damage, type Format, type NotRead, pathOf, type Place, read, write } from "../payload/ts/formats/format.ts";
import { admissionRecord } from "../payload/ts/formats/home-store/admission-record.ts";
import { machineSettings } from "../payload/ts/formats/home-store/machine-settings.ts";
import { turnRequest } from "../payload/ts/formats/home-store/turn-request.ts";
import { type RunEntry, runRecord } from "../payload/ts/formats/records/run-record.ts";
import type { TestRunEntry } from "../payload/ts/formats/records/test-runs.ts";
import { sessionRecord } from "../payload/ts/formats/records/session-record.ts";
import { addedListOf, addedOrNull, completed, fitted, isList, isObject, listOf, members, membersOf, orNull, type Plan, type Plans, text } from "../payload/ts/formats/shape.ts";
import { formats } from "../payload/ts/formats/table.ts";
import { bytesOf, type Holds, idOf, isRendered, jsonOf, objectOf, readAny, samplesOf, samplesOfNoFormat, type Sample, textOf, writeAny } from "./formats/samples.ts";

type Json = Record<string, unknown>;
const parsed = (json: string): Json => ({ ...objectOf(JSON.parse(json) as unknown) });
const readBack = (format: Format, bytes: Uint8Array, sample: Sample) => readAny(format, succeeded(bytes), sample.bytes);
/** The values of a sample. One that does not read whole is a fault. */
function valuesOf(format: Format, sample: Sample): readonly unknown[] {
  const holds = readBack(format, sample.bytes, sample);
  expect(holds).toMatchObject({ ok: true, value: { found: true, damaged: [] } });
  return holds.ok ? holds.value.values : [];
}
/**
 * What a file gives where the object at `index` is damaged, and all it gives: for a record every other entry, with the line of the
 * damaged one named, and for any other kind an error. No value comes out of what is damaged.
 */
function damagedAt(format: Format, values: readonly unknown[], index: number, damage: Damage): Result<Holds, NotRead> {
  if (format.form !== "record") return failed({ why: "damaged", format: format.name, ...damage });
  // Each entry of a sample has an empty line before it.
  return succeeded({ found: true, values: values.filter((_, at) => at !== index), damaged: [{ line: 2 * index + 2, ...damage }] });
}
/**
 * The parts of a sample that are broken one at a time. A long record is taken as one of three entries round each of its own, for each part
 * of each entry is broken in several ways, and every one of those is read with all that stands beside it.
 */
function partsOf(format: Format, sample: Sample): readonly { readonly of: Sample; readonly index: number }[] {
  const all = jsonOf(format, sample);
  if (format.form !== "record") return all.map((_, index) => ({ of: sample, index }));
  return all.map((_, index) => {
    const from = Math.max(0, index - 1);
    return { of: { ...sample, bytes: bytesOf(all.slice(from, index + 2).map(({ json }) => `\n${json}\n`).join("")) }, index: index - from };
  });
}
/** The formats that carry a version, which are all but the copy. */
const versioned = formats.filter((format) => format.form !== "copy");

describe("VERSION", () => {
  test("the kind that carries no version is the copy of a document, and it is the one", () => {
    expect(formats.filter((format) => format.form === "copy").map(({ name }) => name)).toEqual(["document-copy"]);
  });

  for (const format of versioned) {
    test(`${format.name}: every object and every line begins with the format's name and its version`, () => {
      for (const sample of samplesOf(format)) {
        const all = jsonOf(format, sample);
        expect(all.length).toBeGreaterThan(0);
        for (const { json } of all) expect(Object.entries(parsed(json)).slice(0, 2)).toEqual([["format", format.name], ["version", format.version]]);
      }
    });

    test(`${format.name}: a version it does not know is an error that names the format and the version`, () => {
      for (const sample of samplesOf(format)) {
        for (const { json, put } of jsonOf(format, sample)) {
          // With a shape of its own, as a later version would have.
          for (const later of [{ ...parsed(json), version: 2 }, { format: format.name, version: 7, other: [1] }]) {
            const bytes = put(JSON.stringify(later));
            const line = format.form === "record" ? textOf(bytes).split("\n").indexOf(JSON.stringify(later)) + 1 : null;
            expect(readBack(format, bytes, sample)).toEqual({ ok: false, error: { why: "unknown-version", format: format.name, version: later.version, line, knows: [1] } });
          }
        }
      }
    });

    test(`${format.name}: what is no version is damage and no unknown version`, () => {
      for (const version of [0, -1, 1.5, "1", "2", null]) {
        for (const sample of samplesOf(format)) {
          const values = valuesOf(format, sample);
          for (const [index, { json, put }] of jsonOf(format, sample).entries()) {
            expect(readBack(format, put(JSON.stringify({ ...parsed(json), version })), sample)).toEqual(damagedAt(format, values, index, { how: "wrong-shape", member: "version" }));
          }
        }
      }
    });
  }
});

// ---- what a shape names, and what a value reaches of it

const isTwo = (plan: Plan): plan is Extract<Plan, { readonly is: "members" | "variants" }> => plan.is === "members" || plan.is === "variants";
/** One thing a value may have or lack: a word, a null or something in its place, an item of a list, a variant. `at` is for whoever reads the failure. */
interface Choice {
  readonly plan: Plan;
  readonly what: string;
  readonly at: string;
}

/** Every choice a plan leaves. The members of an object are none, because each is always there. */
function choicesOf(plan: Plan, at: string): readonly Choice[] {
  const of = (what: string): Choice => ({ plan, what, at });
  const within = (members: Plans, under: string): readonly Choice[] => Object.entries(members).flatMap(([name, part]) => choicesOf(part, `${under}.${name}`));
  switch (plan.is) {
    case "one": return [];
    case "word": return plan.words.map(of);
    case "or-null": return [of("null"), of("a value"), ...choicesOf(plan.plan, at)];
    case "list": return [of("an item"), ...choicesOf(plan.plan, `${at}[]`)];
    case "members": return within(plan.members, at);
    case "variants": return Object.entries(plan.variants).flatMap(([word, members]) => [of(word), ...within(members, `${at}<${word}>`)]);
  }
}
/** What one value has of them. */
function taken(plan: Plan, value: unknown): readonly Omit<Choice, "at">[] {
  if (plan.is === "word") return [{ plan, what: String(value) }];
  if (plan.is === "or-null") return value === null ? [{ plan, what: "null" }] : [{ plan, what: "a value" }, ...taken(plan.plan, value)];
  if (plan.is === "list" && isList(value)) return value.flatMap((item) => [{ plan, what: "an item" }, ...taken(plan.plan, item)]);
  if (!isTwo(plan) || !isObject(value)) return [];
  const members = plan.is === "members" ? plan.members : plan.variants[String(value[plan.by])] ?? {};
  return [...(plan.is === "variants" ? [{ plan, what: String(value[plan.by]) }] : []), ...Object.entries(members).flatMap(([name, part]) => taken(part, value[name]))];
}

/** Each way one part of a value can be wrong, and the place the reading must name for it. */
function faultsIn(plan: Plan, value: unknown, at: string): readonly { readonly wrong: unknown; readonly member: string }[] {
  // Null is no fault here.
  if (plan.is === "or-null") return value === null ? [{ wrong: true, member: at }] : faultsIn(plan.plan, value, at).filter(({ wrong }) => wrong !== null);
  if (plan.is === "list" && isList(value)) {
    return [{ wrong: "no list", member: at }, ...value.flatMap((item, index) => faultsIn(plan.plan, item, `${at}[${index}]`).map(({ wrong, member }) => ({ wrong: value.with(index, wrong), member })))];
  }
  if (isTwo(plan) && isObject(value)) {
    const named = (name: string): string => (at === "" ? name : `${at}.${name}`);
    return [
      ...(at === "" ? [] : [{ wrong: null, member: at }, { wrong: [value], member: at }]),
      { wrong: { ...value, unnamed: 1 }, member: named("?") },
      // A member of this name is one of the value's own in JSON, and sets nothing but it.
      { wrong: JSON.parse(`${JSON.stringify(value).slice(0, -1)}${Object.keys(value).length === 0 ? "" : ","}"__proto__":{}}`) as unknown, member: named("?") },
      ...Object.entries(membersOf(plan, value) ?? {}).flatMap(([name, part]) => {
        const { [name]: _, ...without } = value;
        // A member added after its format had entries is no fault where it is lacking; ADDED-LATER holds which those are.
        const lacking = part.addedLater === true ? [] : [{ wrong: without, member: named(name) }];
        return [...lacking, ...faultsIn(part, value[name], named(name)).map(({ wrong, member }) => ({ wrong: { ...value, [name]: wrong }, member }))];
      }),
    ];
  }
  // An object is no text, no figure, no flag and no word, and the texts below are no id, no timestamp, no path and no word of a list.
  const narrow = plan.is === "word" || (plan.is === "one" && !["text"].includes(plan.of));
  return [{ wrong: { a: 1 }, member: at }, ...(narrow ? [{ wrong: "", member: at }, { wrong: "../a b", member: at }, { wrong: -1, member: at }] : [])];
}

const backwards = (value: unknown): unknown =>
  isList(value) ? value.map(backwards) : isObject(value) ? Object.fromEntries(Object.entries(value).reverse().map(([name, part]) => [name, backwards(part)])) : value;

/** The members a plan marks as added later, each by its place, with the words of the variants it stands under. */
function addedIn(plan: Plan, at: string): readonly string[] {
  const here = plan.addedLater === true ? [at] : [];
  const within = (members: Plans, under: string): readonly string[] => Object.entries(members).flatMap(([name, part]) => addedIn(part, `${under}.${name}`));
  switch (plan.is) {
    case "one":
    case "word": return here;
    case "or-null":
    case "list": return [...here, ...addedIn(plan.plan, at)];
    case "members": return [...here, ...within(plan.members, at)];
    case "variants": return [...here, ...Object.entries(plan.variants).flatMap(([word, members]) => within(members, `${at}<${word}>`))];
  }
}

describe("ADDED-LATER", () => {
  test("what was read is completed wherever a marked member stands, under a list and a null too, and no unmarked member is", () => {
    const shape = listOf(orNull(members({ held: addedOrNull(text), all: addedListOf(text), asked: text, none: orNull(text) })));
    expect(completed(shape, [{ asked: "a" }, null])).toEqual([{ asked: "a", held: null, all: [] }, null]);
    // What is there stays, a member of another name stays, and a value of another sort is left for the asking.
    expect(completed(shape, [{ held: "h", all: ["x"], other: 1 }, 7])).toEqual([{ held: "h", all: ["x"], other: 1 }, 7]);
    expect(completed(shape, "no list")).toBe("no list");
    expect(fitted(shape, completed(shape, [{ held: null, all: [], none: null }]))).toEqual(failed({ member: "[0].asked" }));
    expect(fitted(shape, completed(shape, [{ held: null, all: [], asked: "a" }]))).toEqual(failed({ member: "[0].none" }));
  });

  // Every other member of every format is required, and a mark set on one more would let a damaged line be read as a whole one.
  test("the members that may be lacking are the ones a record gained after it had entries, and no other", () => {
    expect(formats.flatMap((format) => (format.form === "copy" ? [] : addedIn(format.shape, format.name)))).toEqual([
      "run-record.entry<approval-given>.commit", "run-record.entry<approval-given>.number", "run-record.entry<decision-put>.whole", "run-record.entry<decision-ruled>.settled", "run-record.entry<instruction-given>.agent", "run-record.entry<instruction-given>.own",
      "run-record.entry<instruction-ended>.home", "run-record.entry<instruction-ended>.direction",
      "run-record.entry<standing-permission-given>.words", "run-record.entry<allowance-raised>.adds", "run-record.entry<criterion-test-changed>.why",
      "run-record.entry<open-question-asked>.about", "run-record.entry<open-question-closed>.reason", "run-record.entry<open-question-closed>.direction", "run-record.entry<landing-returned>.direction",
      "run-record.entry<evidence-recorded>.failed", "run-record.entry<walk-recorded>.environments", "run-record.entry<opinion-given>.reason", "run-record.entry<opinion-given>.stands", "run-record.entry<manual-action>.direction",
      "session-record.entry<refused>.action", "session-record.entry<refused>.said",
      "test-runs.entry<test-run-intended>.typed", "monitor-pass.failed",
      "admission-record.entry<room-seen>.cores",
    ]);
  });
});

describe("ROUND", () => {
  test("every sample is of a format of the table", () => {
    expect(formats.length).toBe(23);
    expect(samplesOfNoFormat(formats)).toEqual([]);
  });

  for (const format of formats) {
    test(`${format.name}: what is written is read back equal, and is the sample's bytes`, () => {
      for (const sample of samplesOf(format)) {
        const values = valuesOf(format, sample);
        expect(values.length).toBeGreaterThan(0);
        const written = writeAny(format, values);
        expect(textOf(written)).toBe(textOf(sample.bytes));
        expect(valuesOf(format, { ...sample, bytes: written })).toEqual(values);
      }
    });
  }

  for (const format of versioned) {
    test(`${format.name}: its samples reach every member and every variant it has`, () => {
      const values = samplesOf(format).flatMap((sample) => valuesOf(format, sample)).map((value) => (format.form === "document" && isRendered(value) ? value.head : value));
      // A part that several members share, such as how the principal said something, is one plan, and is reached once for all of them.
      const all = values.flatMap((value) => taken(format.shape, value));
      expect(choicesOf(format.shape, "").filter(({ plan, what }) => !all.some((one) => one.plan === plan && one.what === what)).map(({ at, what }) => `${at} ${what}`)).toEqual([]);
    });

    test(`${format.name}: a part that is missing, of another sort or not named by the format is refused with its place and its line, and gives no value`, () => {
      let tried = 0;
      for (const { of: sample, index } of samplesOf(format).flatMap((one) => partsOf(format, one))) {
        const { json, put } = jsonOf(format, sample)[index] ?? { json: "{}", put: bytesOf };
        const values = valuesOf(format, sample);
        const { format: name, version, ...value } = parsed(json);
        for (const { wrong, member } of faultsIn(format.shape, value, "")) {
          // The head goes before the text and not into the object, so that a member named `__proto__` stays one.
          const broken = JSON.stringify(wrong);
          const held = readBack(format, put(`${JSON.stringify({ format: name, version }).slice(0, -1)}${broken === "{}" ? "" : ","}${broken.slice(1)}`), sample);
          tried += 1;
          expect(held).toEqual(damagedAt(format, values, index, { how: "wrong-shape", member }));
        }
      }
      expect(tried).toBeGreaterThan(2);
    });

    test(`${format.name}: a value of another shape is not written, and the order its members were given in is not kept`, () => {
      for (const sample of samplesOf(format)) {
        const values = valuesOf(format, sample);
        const broken = values.map((value) => (isRendered(value) && format.form === "document" ? { head: { ...objectOf(value.head), unnamed: 1 }, body: "" } : { ...objectOf(value), unnamed: 1 }));
        expect(() => writeAny(format, broken)).toThrow(`no ${format.name}: its member ? is not as the format says`);
        expect(textOf(writeAny(format, values.map(backwards)))).toBe(textOf(sample.bytes));
      }
    });
  }

  test("text comes back as it was, whatever characters it holds", () => {
    const said = ["", "a|b\tc", "one\ntwo\r\nthree", "“quoted” \"plain\" \\ 日本 🏦", "\u0000\u001f\u2028\u2029", "\ud83c", "{\"format\":\"run-record\"}"];
    for (const words of said) {
      const entry: RunEntry = { ...anEntry, entry: { kind: "manual-action", action: words, reason: words, direction: null } };
      const line = write(runRecord, entry);
      expect([line.indexOf("\n"), line.includes("\r")]).toEqual([line.length - 1, false]);
      expect(read(runRecord, succeeded(bytesOf(line)))).toEqual({ ok: true, value: { found: true, entries: [entry], damaged: [] } });
    }
  });

  test("a value is typed by its format, so the compiler holds each member", () => {
    expectTypeOf<Extract<RunEntry["entry"], { kind: "task-ready" }>>().toEqualTypeOf<{ readonly kind: "task-ready"; readonly task: Id<"task">; readonly commit: Id<"commit"> }>();
    // A command is kept only with its secrets covered.
    expectTypeOf<string>().not.toExtend<Extract<RunEntry["entry"], { kind: "action-permitted" }>["command"]>();
    expectTypeOf<Extract<TestRunEntry["entry"], { kind: "test-run-intended" }>["command"]>().toEqualTypeOf<MaskedText>();
    expectTypeOf<Extract<TestRunEntry["entry"], { kind: "test-run-reported" }>["ran"]>().toEqualTypeOf<MaskedText>();
    expectTypeOf<RunEntry["call"]>().toEqualTypeOf<Id<"tool-call"> | null>();
    expectTypeOf<{ readonly kind: "task-ready"; readonly task: Id<"commit">; readonly commit: Id<"commit"> }>().not.toExtend<RunEntry["entry"]>();
    expectTypeOf<{ readonly kind: "step-taken" }>().not.toExtend<RunEntry["entry"]>();
  });
});

/** What the run's record of the samples holds first. */
const [anEntry] = ((): readonly [RunEntry] => {
  const [sample] = samplesOf(runRecord);
  const record = read(runRecord, succeeded(sample?.bytes ?? null));
  const first = record.ok ? record.value.entries[0] : undefined;
  if (first === undefined) throw new Error("the sample of the run's record holds no entry");
  return [first];
})();

describe("READABLE", () => {
  const folder = mkdtempSync(join(tmpdir(), "formats-"));
  /** What a program of the system makes of a file, by its path. */
  function shown(program: string, options: readonly string[], sample: Sample): string {
    const path = join(folder, sample.file);
    writeFileSync(path, sample.bytes);
    const run = spawnSync(program, [...options, path], { encoding: "utf8", env: { PATH: "/usr/bin:/bin", LC_ALL: "en_US.UTF-8" } });
    if (run.status !== 0) throw new Error(`${program} ended with ${run.status}: ${run.stderr}`);
    return run.stdout;
  }

  for (const format of formats) {
    test(`${format.name}: a program of the system, which is neither bionic nor Bun, reads it whole`, () => {
      for (const sample of samplesOf(format)) {
        const values = valuesOf(format, sample);
        if (format.form === "copy") {
          expect(shown("/usr/bin/shasum", ["-a", "256"], sample).split(" ")[0]).toBe(format.digestOf(sample.bytes));
          expect(shown("/bin/cat", [], sample)).toBe(textOf(sample.bytes));
        } else if (format.form === "document") {
          const [value] = values;
          if (!isRendered(value)) throw new Error("no document");
          expect(shown("/usr/bin/sed", ["1d"], sample)).toBe(value.body);
          expect(shown("/usr/bin/sed", ["-n", "1s/^<!-- \\(.*\\) -->$/\\1/p"], sample)).toBe(`${JSON.stringify({ format: format.name, version: format.version, ...objectOf(value.head) })}\n`);
        } else {
          const seen = JSON.parse(shown("/usr/bin/jq", ["--slurp", "--compact-output", "."], sample)) as unknown;
          expect(seen).toEqual(values.map((value) => ({ format: format.name, version: format.version, ...objectOf(value) })));
        }
      }
    });
  }
});

describe("TABLE", () => {
  const shownPlace = (place: Place): string => `${place.in}:${place.names.map((name) => (typeof name === "string" ? name : `<${name.id}>`)).join("/")}`;

  test("no two kinds share a name or a place", () => {
    const names = formats.map(({ name }) => name);
    const places = [...formats.map(({ place }) => place), ...formats.flatMap((format) => (format.copy === undefined ? [] : [format.copy]))].map(shownPlace);
    expect([new Set(names).size, new Set(places).size]).toEqual([names.length, names.length + 2]);
  });

  test("a place in the store names what a session, a run or another thing is of by its id", () => {
    expect(formats.map(({ place }) => shownPlace(place)).filter((place) => !place.startsWith("protected-store:"))).toEqual([
      "state-folder:runs/<run>/<document>/document.md", "state-folder:sessions/<session>/monitor.json", "state-folder:sessions/<session>/turn-request.json",
      "home-store:admission/record.jsonl", "home-store:admission/cores-in-use.json", "home-store:admission/costs.jsonl", "home-store:settings.json", "home-store:sessions/<session>/processes.jsonl",
    ]);
    expect(formats.flatMap((format) => (format.copy === undefined ? [] : [shownPlace(format.copy)]))).toEqual(["record-folder:record.jsonl", "record-folder:continuation.md"]);
  });

  test("the path of a file is made from its owning folder and its ids, and from no folder of another kind", () => {
    // `system/` alone proves a folder is bionic's. Here none is there, and a value with its members stands for one.
    const isFolder = (one: unknown): one is OwningFolder => isObject(one);
    const folderOf = (kind: string): OwningFolder => {
      const folder = { kind, path: "/home/sample" };
      if (!isFolder(folder)) throw new Error("no folder");
      return folder;
    };
    const run = idOf("run", "wave-02");
    expect(pathOf(folderOf("protected-store"), runRecord.place, { run }).names).toEqual([fixedName("runs"), run, fixedName("record.jsonl")]);
    expect(() => pathOf(folderOf("state-folder"), runRecord.place, { run })).toThrow("a file of the protected-store has no path in the state-folder");
    const place: Place = runRecord.place;
    expect(() => pathOf(folderOf("protected-store"), place, {})).toThrow("no run was given for the path");
  });
});

describe("CHANGE", () => {
  const [run, session, call] = [idOf("run", "wave-02"), idOf("session", "s1"), idOf("tool-call", "toolu_1")];
  const claimed = { at: anEntry.at, core: anEntry.core, session };

  test("a change is a value that names a format, the ids of its file and what it is to hold, and no path", () => {
    const changes: readonly Change[] = [
      addEntry(runRecord, { run }, anEntry),
      claimName(toolCallClaim, { "tool-call": call }, claimed),
      replaceValue(turnRequest, { session }, { at: anEntry.at }),
      clearValue(turnRequest, { session }),
      clearFolder(turnRequest, { session }),
      writeDocument(renderedDocument, { run, document: idOf("document", "brief-T4") }, { head: { document: "brief" }, body: "# T4\n" }),
      keepCopy(documentCopy, bytesOf("")),
      copyOut(runRecord, { run }),
    ];
    expect(changes.map(({ change, format, ids }) => [change, format.name, ids])).toEqual([
      ["add-entry", "run-record", { run }],
      ["claim-name", "tool-call-claim", { "tool-call": call }],
      ["replace-value", "turn-request", { session }],
      ["clear-value", "turn-request", { session }],
      ["clear-folder", "turn-request", { session }],
      ["write-document", "rendered-document", { run, document: idOf("document", "brief-T4") }],
      // The SHA-256 of no bytes, as its standard gives it.
      ["keep-copy", "document-copy", { digest: idOf("digest", "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855") }],
      ["copy-out", "run-record", { run }],
    ]);
  });

  test("only the folder of one thing can be asked to go: one that lies in the store itself, or in a folder of all, has none", () => {
    expect(() => clearFolder(machineSettings, {})).toThrow("the folder of machine-settings is that of no one thing");
    expect(() => clearFolder(admissionRecord, {})).toThrow("the folder of admission-record is that of no one thing");
  });

  test("whoever applies a change has what it writes and where, from the change alone", () => {
    const change = addEntry(runRecord, { run }, anEntry);
    if (change.change !== "add-entry") throw new Error("another change");
    expect(write(change.format, change.entry)).toEqual(write(runRecord, anEntry));
    expect(change.format.place).toBe(runRecord.place);
  });

  test("the compiler holds a change to its format: the form, the value and the ids", () => {
    type Adding = Parameters<typeof addEntry<RunEntry, "run">>;
    expectTypeOf(toolCallClaim).not.toExtend<Adding[0]>();
    expectTypeOf<{ readonly run: Id<"session"> }>().not.toExtend<Adding[1]>();
    expectTypeOf<{}>().not.toExtend<Adding[1]>();
    expectTypeOf<{ readonly run: Id<"run"> }>().toExtend<Adding[1]>();
    expectTypeOf<RunEntry>().toExtend<Adding[2]>();
    expectTypeOf<Omit<RunEntry, "core">>().not.toExtend<Adding[2]>();
    expectTypeOf(runRecord).not.toExtend<Parameters<typeof claimName<RunEntry, "run">>[0]>();
    // Nothing is copied out but what its format says is.
    expectTypeOf(sessionRecord).not.toExtend<Parameters<typeof copyOut<"session">>[0]>();
  });
});
