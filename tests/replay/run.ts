// The replay: each recorded call of 2.x is put to the new program through the stub of Claude Code, in a world put back as it was before
// the call, at the recorded second, and its decision and its rule are held to the shell's. A core keeps nothing of a call but what it
// writes, and the world is put back before each, so the calls that would start the same core are put to one. A recording that cannot be
// read ends the replay, and no call is passed over.
import { existsSync, readdirSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { allRules } from "../../payload/ts/domain/declared.ts";
import { type Lists, readLists } from "../../tools/ts/place-lists.ts";
import { FINAL_BUILD } from "../../tools/ts/recorded.ts";
import { recordingsOf, rowsOf } from "../../tools/ts/record.ts";
import { ROOT } from "../../tools/ts/sandbox.ts";
import { findPlaces, lineOf, type Place } from "../../tools/ts/shell-places.ts";
import { contentsOf, lines } from "../record/recordings.ts";
import { SHIPPED } from "../start/planted.ts";
import type { Heard } from "../stub/claude-code.ts";
import { readAnswer } from "../stub/answer.ts";
import { isList, isObject, isText, parsed } from "../stub/json.ts";
import type { RecordedCall } from "./convert.ts";
import type { Did, Done, Work } from "./lane.ts";

export const RECORDINGS = recordingsOf(ROOT, FINAL_BUILD);
/** Whether this machine has the recordings, which hold private data and so are in no repository. */
export const isRecorded = existsSync(join(RECORDINGS, "calls"));
/** What a test that needs them adds to its name where it does not run. */
export const NOT_RUN = isRecorded ? "" : " -- did not run, because this machine has no recordings";
/** The shell's two scripts whose calls are replayed, each with the event it heard. */
const REPLAYED: ReadonlyMap<string, string> = new Map([["hooks/bash-walls.sh", "before a shell command"], ["hooks/canonical-sdlc-governing-skill.sh", "before a file write"]]);
/** The other scripts of the shell that decide, whose calls are not replayed yet. */
export const NOT_YET: ReadonlyMap<string, string> = new Map([
  ["hooks/dispatch-preflight.sh", "before an agent's start"], ["hooks/permission-answer.sh", "a permission request"], ["hooks/stop.sh", "the end of a turn and the stop of an agent"],
]);

// ---- an answer

export type Decision = Heard["decision"];
/** What carries a sentence of the shell into the new program, as the lists of its places say it. */
export type Carrier = { readonly by: "rule"; readonly rule: string } | { readonly by: "difference"; readonly number: number } | { readonly by: "no-rule"; readonly reason: string };
/** What a text of the shell rests on. */
interface Carried {
  readonly carriers: readonly Carrier[];
  /** The rules that only the words around the heading of a difference are of. They carry nothing, and are told where the answer is excused. */
  readonly beside: readonly string[];
}
/** The shell's answer, with what carries it. */
export interface Before extends Carried {
  readonly decision: Decision;
}
export interface Now {
  readonly decision: Decision;
  /** The rules that refused, or those that asked where none did. */
  readonly rules: readonly string[];
  /** Why no rule was asked, where the answer came from no rule: a core that cannot run, a handler that failed, or a time that ran out. */
  readonly fault: string | null;
}
/** How the two answers stand to each other. Where they are not the same it is said what differs, and no word of the call. */
export type Found = { readonly is: "same" } | { readonly is: "difference"; readonly numbers: readonly number[]; readonly what: string } | { readonly is: "failing"; readonly what: string };
export interface Call {
  /** The test file and the number in it. */
  readonly test: string;
  readonly n: number;
  readonly event: string;
}
export type Outcome = Call & ({ readonly is: "not-carried"; readonly why: string } | (Found & {
  readonly before: Before;
  readonly now: Now;
  /** How long the last answer took. */
  readonly ms: number;
  /** How often its time ran out. */
  readonly late: number;
}));

/** By which rule each of these differences makes the new program stricter than the shell. What another rule refuses or asks about is none of the difference's. */
export const STRICTER_BY: ReadonlyMap<string, number> = new Map([["directing-call-asks", 21], ["commit-is-judged-by-a-sound-plan", 12], ["head-has-its-settings", 1]]);
/** An answer is stricter than another only where its decision ranks higher. */
const STRICTNESS: Readonly<Record<Decision, number>> = { none: 0, allowed: 0, asked: 1, refused: 2 };

const shown = (decision: Decision, by: readonly string[]): string => `${decision}${by.length === 0 ? "" : ` by ${[...by].sort().join(", ")}`}`;

/** The rules that by their own declaration neither refuse nor ask. A name that no rule declares is not among them. */
const ONLY_TELLING: ReadonlySet<string> = new Set(allRules.filter(({ says }) => says !== "refuse" && says !== "ask").map(({ name }) => name));

/**
 * Two answers are the same where they decide the same by one rule. A difference excuses an answer only where it alone carries the shell's:
 * what a rule refuses or asks too is still refused or asked. An answer that got stricter is excused by the one difference its call is
 * listed with, where nothing but that difference's rule gave it. An answer that came from no rule is none, and nothing excuses it.
 */
export function compared(before: Before, now: Now, listedWith: number | null = null): Found {
  const rules = before.carriers.flatMap((one) => (one.by === "rule" ? [one.rule] : []));
  if (now.fault === null && before.decision === now.decision && (now.decision === "none" || now.rules.some((rule) => rules.includes(rule)))) return { is: "same" };
  const numbers = [...new Set(before.carriers.flatMap((one) => (one.by === "difference" ? [one.number] : [])))];
  if (now.fault === null && numbers.length > 0 && rules.every((rule) => ONLY_TELLING.has(rule))) {
    const beside = before.beside.length === 0 ? "" : `, beside ${[...before.beside].sort().join(", ")}`;
    return { is: "difference", numbers, what: `${shown(before.decision, [...numbers.map((number) => `difference ${String(number)}`), ...rules])}${beside} -> ${shown(now.decision, now.rules)}` };
  }
  const what = `${shown(before.decision, rules)} -> ${shown(now.decision, now.fault === null ? now.rules : [`no rule: ${now.fault}`])}`;
  if (listedWith !== null && now.fault === null && STRICTNESS[now.decision] > STRICTNESS[before.decision] && now.rules.length > 0 && now.rules.every((rule) => STRICTER_BY.get(rule) === listedWith)) {
    return { is: "difference", numbers: [listedWith], what: `${what}, difference ${String(listedWith)}` };
  }
  return { is: "failing", what };
}

// ---- a sentence of the shell

interface Said {
  readonly carrier: Carrier;
  /** What stands in it between what the shell puts in, all of it. */
  readonly parts: readonly string[];
  /** Each text between quotes that can be the whole of a heading. */
  readonly headings: readonly RegExp[];
}
const oneLine = (text: string): string => text.replace(/\s+/g, " ").trim();
/** What stands for something the shell or `printf` puts in. */
const FILLED = "\u0000";
/** The texts of a place as they come out: those between quotes, where there are any, else the whole. */
function textsOf({ said }: Place): readonly string[] {
  // What is put in by another command may hold quotes of its own, and so goes first.
  let plain = said;
  for (let before = ""; before !== plain;) [before, plain] = [plain, plain.replace(/\$\([^()]*\)/g, FILLED)];
  const quoted = [...plain.matchAll(/"((?:[^"\\]|\\[^])*)"|'([^']*)'/g)].map((one) => one[1] ?? one[2] ?? "");
  return (quoted.length === 0 ? [plain] : quoted).map((text) => text.replace(/\$\{[^{}]*\}|\$\w+|\$[@*#?]|%[-.\d]*[a-z]|…|\\[nt]/g, FILLED).replace(/\\(.)/g, "$1"));
}
const isTelling = (part: string): boolean => /[a-z]{2,} [a-z]{2,}/i.test(part) && part.length > 8;
const partsOf = (texts: readonly string[]): readonly string[] => texts.flatMap((text) => text.split(FILLED)).map(oneLine).filter(isTelling);
/** What a refusal of the shell's says it refuses for: `bionic: push refused — <this> (<what to do>)`. */
const headingIn = (line: string): string | undefined => /^bionic: [\w-]+ refused — (.*) \([^()]*\)$/.exec(line.trim())?.[1];
/** The headings a place can give: a text of its own that another function puts into the line, or what such a line it prints itself says. */
const headingsOf = (texts: readonly string[]): readonly RegExp[] => texts.map(oneLine).map((text) => headingIn(text.replace(/\0$/, "")) ?? text).filter((text) => text.split(FILLED).some((part) => isTelling(oneLine(part))))
  .map((text) => new RegExp(`^${text.split(FILLED).map((part) => RegExp.escape(part)).join(".*")}$`));
function carrierOf(text: string): Carrier {
  // A place whose tool is still to be written names nothing yet, so it carries nothing.
  if (text === "") return { by: "no-rule", reason: "what carries it is not written yet" };
  const number = /^difference (\d+)$/.exec(text)?.[1];
  if (number !== undefined) return { by: "difference", number: Number(number) };
  return text.startsWith("no-rule ") ? { by: "no-rule", reason: text.slice("no-rule ".length) } : { by: "rule", rule: text };
}
/** Gives what carries a refusal or a question of the shell. */
function sentences(lists: Lists): (text: string) => Carried {
  const carried = new Map([...lists.values()].flat().map((line) => line.split("\t")).map((cells) => [cells.slice(0, 5).join("\t"), cells[5] ?? ""]));
  const all = findPlaces().filter(({ kind }) => kind !== "tells").flatMap((place): readonly Said[] => {
    const texts = textsOf(place);
    const parts = partsOf(texts);
    const by = carried.get(lineOf(place).split("\t").slice(0, 5).join("\t"));
    if (by === undefined) throw new Error(`no list says what carries ${place.file}:${String(place.line)}`);
    return parts.length === 0 ? [] : [{ carrier: carrierOf(by), parts, headings: headingsOf(texts) }];
  });
  return (text) => {
    const line = oneLine(text);
    // A long refusal is cut short, or says in another way what it met. Its heading is whole and is the one place's.
    const said = text.split("\n").flatMap((one) => headingIn(one) ?? []);
    const headed = all.filter(({ headings }) => said.some((one) => headings.some((heading) => heading.test(one)))).map(({ carrier }) => carrier);
    const told = all.filter(({ parts }) => parts.every((part) => line.includes(part))).map(({ carrier }) => carrier);
    // What a refusal is for stands in its heading. Of the words around it, no difference is why a rule refused, and no rule why a
    // difference did.
    const isHeadedBy = (what: Carrier["by"]): boolean => headed.some(({ by }) => by === what);
    const other = isHeadedBy("rule") ? "difference" : isHeadedBy("difference") ? "rule" : null;
    const carriers = [...new Map([...headed, ...told.filter(({ by }) => by !== other)].map((one) => [JSON.stringify(one), one])).values()];
    return { carriers, beside: [...new Set(told.flatMap((one) => (one.by === "rule" && other === "rule" ? [one.rule] : [])))] };
  };
}

let places: ReturnType<typeof sentences> | undefined;
/** The sentences of the released shell, whose every place is found once: git is asked for each of its files. */
export const ofTheShell = (): ReturnType<typeof sentences> => (places ??= sentences(readLists()));

// ---- a recording

interface Recorded extends RecordedCall {
  readonly commit: string;
  readonly code?: number | null;
  readonly out: { readonly id?: string };
  readonly err: { readonly kind: string; readonly id?: string };
  readonly changed?: unknown;
}
const isContent = (one: unknown): boolean => isObject(one) && isText(one["kind"]) && ((one["id"] ?? null) === null || isText(one["id"]));
/** Reads a line of a recording. One that is not in its form ends the replay, and is named by its place alone. */
function recordedIn(line: string, place: string): Recorded {
  const one = parsed(line);
  if (!isCall(one)) throw new Error(`the recording cannot be read at ${place}`);
  return one;
}
const isCall = (one: unknown): one is Recorded => isObject(one) && ["commit", "test", "door", "cwd", "before"].every((name) => isText(one[name])) && ["n", "clock"].every((name) => typeof one[name] === "number")
    && isList(one["args"]) && isObject(one["env"]) && ["stdin", "out", "err"].every((name) => isContent(one[name])) && ("code" in one || "signal" in one);

/** What Claude Code made of the shell's answer: a script that ended with 2 refused, and one that ended well said what it printed. */
function answered(call: Recorded, text: (id: string | undefined) => string, carried: (said: string) => Carried): Before {
  if (call.changed !== undefined) throw new Error(`a changed copy of the script answered ${call.test} ${String(call.n)}`);
  if (call.code === 2) return { decision: "refused", ...carried(text(call.err.kind === "out" ? call.out.id : call.err.id)) };
  if (call.code !== 0) throw new Error(`the script did not end in ${call.test} ${String(call.n)}`);
  const said = readAnswer("PreToolUse", text(call.out.id));
  return said === null || said.reason === null ? { decision: said?.decision ?? "none", carriers: [], beside: [] } : { decision: said.decision, ...carried(said.reason) };
}

// ---- the whole

export interface Replay {
  readonly recordings?: string;
  readonly plugin?: string;
  /** The calls that are put to it. The rest is read all the same. */
  readonly only?: (call: Call) => boolean;
  /** The calls a difference excuses, as they are listed. */
  readonly excused?: Rows;
}
/** How many lanes there are, each with one core at a time. */
const AT_ONCE = 8;
/** The calls of one test file are put to the core one after the other in one folder, this many at most. */
const IN_ONE_FOLDER = 25;

/** Starts a lane, and gives what hands it work. */
function laneOf(): { readonly run: (work: Work) => Promise<readonly Did[]>; readonly end: () => void } {
  const lane = new Worker(new URL("./lane.ts", import.meta.url).href);
  return {
    end: () => { lane.terminate(); },
    run: async (work) => {
      const done = await new Promise<Done>((resolve, reject) => {
        lane.onmessage = ({ data }: MessageEvent<Done>) => { resolve(data); };
        lane.onerror = ({ message }) => { reject(new Error(`a lane of the replay ended: ${message}`)); };
        lane.postMessage(work);
      });
      if ("failed" in done) throw new Error(done.failed);
      return done.did;
    },
  };
}

/** Replays the calls of a recording, and gives what came of each in the order of the files. */
export async function replay({ recordings = RECORDINGS, plugin = SHIPPED, only = () => true, excused = EXCUSED }: Replay = {}): Promise<readonly Outcome[]> {
  const contents = contentsOf(recordings);
  const listedWith = new Map(excused.map(([test = "", n = "", , what = ""]) => [nameOf(test, n), /, difference (\d+)$/.exec(what)?.[1]]));
  const text = (id: string | undefined): string => (id === undefined ? "" : Buffer.from(contents.read(id)).toString());
  const files = readdirSync(join(recordings, "calls")).sort();
  if (files.length === 0) throw new Error("the recording holds no call");

  interface Put { readonly at: number; readonly call: Call; readonly recorded: Recorded; readonly line: string }
  const work: (readonly Put[])[] = [];
  let count = 0;
  for (const file of files) {
    const puts = lines(join(recordings, "calls", file)).flatMap((line, at): readonly Put[] => {
      const recorded = recordedIn(line, `${file}:${String(at + 1)}`);
      const event = REPLAYED.get(recorded.door);
      const call: Call = { test: recorded.test, n: recorded.n, event: event ?? "" };
      return event === undefined || !only(call) ? [] : [{ at: count++, call, recorded, line }];
    });
    for (let from = 0; from < puts.length; from += IN_ONE_FOLDER) work.push(puts.slice(from, from + IN_ONE_FOLDER));
  }

  const outcomes: (Outcome | undefined)[] = Array.from({ length: count });
  // The long ones first, so that none is left over at the end.
  const waiting = work.toSorted((a, b) => b.length - a.length).values();
  let isOver = false;
  async function keepBusy(): Promise<void> {
    const lane = laneOf();
    try {
      for (const puts of waiting) {
        const did = await lane.run({ recordings, plugin, calls: puts.map(({ line }) => line) });
        for (const [nth, { at, call, recorded }] of puts.entries()) {
          const one = did[nth];
          if (one === undefined) throw new Error(`nothing came of ${call.test} ${String(call.n)}`);
          if (one.is === "no-decision") continue;
          if (one.is === "not-carried") { outcomes[at] = { ...call, ...one }; continue; }
          const { now, ms, late } = one;
          const before = answered(recorded, text, ofTheShell());
          const number = listedWith.get(nameOf(call.test, call.n));
          outcomes[at] = { ...call, ...compared(before, now, number === undefined ? null : Number(number)), before, now, ms, late };
        }
        if (isOver) return;
      }
    } catch (error) {
      isOver = true;
      throw error;
    } finally {
      lane.end();
    }
  }
  // All of them have ended before the first failure is told, so that none works on behind it.
  const ends = await Promise.allSettled(Array.from({ length: Math.min(AT_ONCE, work.length) }, keepBusy));
  for (const end of ends) if (end.status === "rejected") throw end.reason;
  return outcomes.flatMap((one) => one ?? []);
}

/** How many calls there are of each deciding event that is not replayed yet. */
export function notReplayed(recordings: string = RECORDINGS): ReadonlyMap<string, number> {
  const doors = readdirSync(join(recordings, "calls")).flatMap((file) => lines(join(recordings, "calls", file)).map((line, at) => recordedIn(line, `${file}:${String(at + 1)}`).door));
  return new Map([...NOT_YET].map(([door, event]) => [event, doors.filter((one) => one === door).length]));
}

async function replayedWhole(): Promise<readonly Outcome[]> {
  const outcomes = await replay();
  writeFileSync(join(process.env["BIONIC_SANDBOX_KEEP"] ?? "", "replayed.jsonl"), outcomes.map((one) => `${JSON.stringify(one)}\n`).join(""));
  return outcomes;
}
const begun: Promise<readonly Outcome[]>[] = [];
/** What came of every recorded call. Bun keeps this file from one test file to the next, so the sections share one replay. */
export function recorded(): Promise<readonly Outcome[]> {
  const [first = replayedWhole()] = begun;
  if (begun.length === 0) begun.push(first);
  return first;
}

export function countsOf(outcomes: readonly Outcome[]): ReadonlyMap<Outcome["is"], number> {
  const counts = new Map<Outcome["is"], number>();
  for (const { is } of outcomes) counts.set(is, (counts.get(is) ?? 0) + 1);
  return counts;
}

/** The line that sums up a replay. It tells how often a time ran out, for a call that is put again would hide a program that got slow. */
export function summed(outcomes: readonly Outcome[], waiting: ReadonlyMap<string, number>): string {
  const all = (counts: ReadonlyMap<string, number>): string => [...counts].map(([name, count]) => `${name} ${String(count)}`).join(", ");
  const late = outcomes.flatMap((one) => ("late" in one && one.late > 0 ? [one.late] : []));
  return `replayed: ${all(countsOf(outcomes))}; time ran out ${String(late.reduce((sum, times) => sum + times, 0))} times, in ${String(late.length)} calls; not yet replayed: ${all(waiting)}`;
}

/** The calls that fail, as they are listed: the test file, the number in it, the event that owes the call, and what differs. */
export const OWED = rowsOf(join(ROOT, "tests/replay/failing.tsv"));
/** The calls that a difference excuses, listed in the same way: one that is answered otherwise than it was is seen by it. */
export const EXCUSED = rowsOf(join(ROOT, "tests/replay/excused.tsv"));
const SAID_OF = { failing: ["fails", "does not fail"], difference: ["differs", "does not differ"] } as const;
type Rows = readonly (readonly string[])[];
const nameOf = (test: string, n: string | number): string => `${test} ${String(n)}`;
/** What is wrong between the calls of a class and their list. */
export function unlisted(outcomes: readonly Outcome[], rows: Rows, of: keyof typeof SAID_OF = "failing"): readonly string[] {
  const [does, doesNot] = SAID_OF[of];
  const found = new Map(outcomes.flatMap((one) => ("what" in one && one.is === of ? [[nameOf(one.test, one.n), one.what] as const] : [])));
  const listed = new Map(rows.map(([test = "", n = "", , what = ""]) => [nameOf(test, n), what]));
  const names = rows.map(([test = "", n = ""]) => nameOf(test, n));
  return [
    ...names.filter((name, at) => names.indexOf(name) !== at).map((name) => `${name}: is listed twice`),
    ...[...found].flatMap(([name, what]) => (listed.get(name) === what ? [] : [`${name}: ${does} ${listed.has(name) ? "otherwise than it is listed" : "and is not listed"}: ${what}`])),
    ...[...listed.keys()].filter((name) => !found.has(name)).map((name) => `${name}: ${doesNot}, so its line goes`),
  ];
}
