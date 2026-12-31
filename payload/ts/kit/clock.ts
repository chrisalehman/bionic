// The one clock. Every reading of now comes through `now`, so the judge's one variable moves all: BIONIC_CLOCK_EPOCH is the
// second this program's clock starts at, and it runs on from there.
import { Buffer } from "node:buffer";
import { readFileSync } from "node:fs";
import { performance } from "node:perf_hooks";
import type { Answer, Shell } from "../shapes.ts";
import { atLeast } from "./codes.ts";
import { decode, encode } from "./text.ts";

/** `date +%s`: now, in whole seconds. It does not obey BIONIC_NOW_EPOCH. */
export function now(st: Shell): number {
  const pin = clockPin(st);
  return pin === undefined ? Math.floor(Date.now() / 1000) : pin + Math.floor(performance.now() / 1000);
}
function clockPin(st: Shell): number | undefined {
  const pin = st.env["BIONIC_CLOCK_EPOCH"] ?? "";
  return DIGITS.test(pin) ? Number(pin) : undefined;
}
const DIGITS = /^[0-9]+$/;

/** Now where the shell's own pin is obeyed: BIONIC_NOW_EPOCH when it is digits, as it was written, else `now`. */
export function pinnedNow(st: Shell): string {
  const pin = st.env["BIONIC_NOW_EPOCH"] ?? "";
  return DIGITS.test(pin) ? pin : String(now(st));
}

/**
 * `date -u -r <at> +<form>`, `TZ=UTC0 printf '%(…)T'`: a time as text, without the newline, in the shell's own form, as
 * `%Y-%m-%dT%H:%MZ`. bash prints one itself from 4.2 on, where -1 is now, -2 the start of the program, and a time no
 * calendar holds is 0; `date` gives status 1 for that. A number of seconds past 2^53 is exact only as a bigint.
 */
export function utcText(st: Shell, at: number | bigint, form: string): Answer<0 | 1> {
  return written(st, at, form, () => UTC);
}
/** The same in the zone of `TZ`, or the machine's: `date -r <at> +<form>`. The names of days are the locale's. */
export function localText(st: Shell, at: number | bigint, form: string): Answer<0 | 1> {
  return written(st, at, form, (time) => zoneAt(st.env["TZ"], time));
}
/** How many seconds the zone of `TZ`, or the machine's, is ahead of UTC at a time: `timegm(localtime($at)) - $at` in perl. */
export function zoneOffset(st: Shell, at: number): number {
  return zoneAt(st.env["TZ"], BigInt(at)).offset;
}

/** `$SECONDS`: whole seconds since this program began, counted as bash does, from one second of the clock to another. */
export function seconds(st: Shell): number {
  return now(st) - (clockPin(st) ?? Math.floor(performance.timeOrigin / 1000));
}

// ---- a time as text

/** The marks the shell's own forms hold. Another is a fault of the program, so that none is printed wrong. */
function written(st: Shell, at: number | bigint, form: string, zoneOf: (time: bigint) => Zone): Answer<0 | 1> {
  if (typeof at === "number" && !Number.isInteger(at)) return { out: "", rc: 1 };
  let time = BigInt(at);
  if (BigInt.asIntN(64, time) !== time) return { out: "", rc: 1 };
  const byBash = atLeast(st.bash, 4, 2);
  if (byBash && time === -1n) time = BigInt(now(st));
  if (byBash && time === -2n) time = BigInt(now(st) - seconds(st));
  const zone = zoneOf(time);
  const wall = time + BigInt(zone.offset);
  const inDay = Number(modulo(wall, BigInt(DAY)));
  const days = Number((wall - BigInt(inDay)) / BigInt(DAY));
  const [year, month, day] = civil(days);
  // The system counts years from 1900 and holds that number in 32 bits.
  if (Math.abs(year - 1900 + 0.5) > 2 ** 31) return byBash ? written(st, 0, form, zoneOf) : { out: "", rc: 1 };
  const [hour, minute, second] = [Math.floor(inDay / 3600), Math.floor(inDay / 60) % 60, inDay % 60];
  const mark = (name: string): string | number => {
    switch (name) {
      case "Y": return year < 0 ? `-${String(-year).padStart(3, "0")}` : String(year).padStart(4, "0");
      case "m": return month;
      case "d": return day;
      case "H": return hour;
      case "I": return ((hour + 11) % 12) + 1;
      case "M": return minute;
      case "S": return second;
      case "p": return names(st).halves[hour < 12 ? 0 : 1] ?? "";
      case "A": return names(st).days[weekday(days)] ?? "";
      case "Z": return zone.name;
      case "s": return year < 1900 ? "-1" : String(time); // the system cannot count back to a year before 1900
      case "%": return "%";
      default: throw new Error(`the kit's clock does not write '%${name}'`);
    }
  };
  const out = form.replace(/%(-?)(.?)/gsu, (_, bare: string, name: string) => {
    const said = mark(name);
    return typeof said === "string" ? said : bare === "" ? two(said) : String(said);
  });
  const size = encode(out).length;
  if (size > 1023) throw new Error("the kit's clock writes no time of more than 1023 bytes"); // `date` cuts it
  return { out: byBash && size > 127 ? "" : out, rc: 0 }; // bash has no room for more, and prints nothing
}
const DAY = 86400;
/** What is left of a division, never below 0. */
function modulo(n: bigint, by: bigint): bigint {
  return ((n % by) + by) % by;
}
function two(n: number): string {
  return String(n).padStart(2, "0");
}
/** 0 is Sunday. Day 0, the first of January 1970, was a Thursday. */
function weekday(days: number): number {
  return (((days + 4) % 7) + 7) % 7;
}
/** The year, month and day of a day counted from the first of January 1970, in the calendar of today: 146,097 days are 400 years. */
function civil(days: number): readonly [number, number, number] {
  const from = days + 719468; // counted from the first of March of year 0, so that a leap day ends its year
  const era = Math.floor(from / 146097);
  const inEra = from - era * 146097;
  const yearOfEra = Math.floor((inEra - Math.floor(inEra / 1460) + Math.floor(inEra / 36524) - Math.floor(inEra / 146096)) / 365);
  const inYear = inEra - (365 * yearOfEra + Math.floor(yearOfEra / 4) - Math.floor(yearOfEra / 100));
  const fromMarch = Math.floor((5 * inYear + 2) / 153);
  const month = fromMarch < 10 ? fromMarch + 3 : fromMarch - 9;
  return [yearOfEra + era * 400 + (month <= 2 ? 1 : 0), month, inYear - Math.floor((153 * fromMarch + 2) / 5) + 1];
}
/** The day a year began on, counted from the first of January 1970. */
function yearDay(year: number): number {
  const before = year - 1;
  return before * 365 + Math.floor(before / 4) - Math.floor(before / 100) + Math.floor(before / 400) - 719162;
}

/**
 * The names of days and of the halves of the day. macOS keeps a locale's in a file of lines, days from line 32 and halves
 * from line 42. Where there is none, as in `C`, they are English. bash prints a time itself from 4.2 on, by its own names
 * of the locale too; before that `date` does, which sees the exported ones.
 */
function names(st: Shell): { readonly days: readonly string[]; readonly halves: readonly string[] } {
  const own = atLeast(st.bash, 4, 2) ? st.ownLocale : {};
  const locale = own.LC_ALL || st.env["LC_ALL"] || st.env["LC_TIME"] || own.LANG || st.env["LANG"] || "C";
  try {
    if (locale.includes("/")) throw new Error("no locale");
    const lines = decode(readFileSync(`/usr/share/locale/${locale}/LC_TIME`)).split("\n");
    return { days: lines.slice(31, 38), halves: lines.slice(41, 43) };
  } catch {
    return { days: ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"], halves: ["AM", "PM"] };
  }
}

// ---- the zone. The system's own files are read, since only they hold the short names `%Z` prints.

interface Zone {
  /** Seconds east of UTC. */
  readonly offset: number;
  readonly name: string;
}
const UTC: Zone = { offset: 0, name: "UTC" };
const ZONES = "/usr/share/zoneinfo";

/** The zone in force at a time: `TZ` names a file or is a rule itself, but for one after `:`; unset, it is the machine's; empty or unreadable, UTC. */
function zoneAt(tz: string | undefined, at: bigint): Zone {
  if (tz === "") return UTC;
  const name = (tz ?? "/etc/localtime").replace(/^:/, "");
  const file = zoneFile(name.startsWith("/") ? name : `${ZONES}/${name}`);
  if (file === undefined) return (name === tz ? byRule(name, at, false) : undefined) ?? UTC;
  const last = file.changes.findLast((change) => change.at <= at);
  return (last === file.changes.at(-1) ? byRule(file.rule, at, true) : undefined) ?? last?.to ?? file.first;
}

/** RFC 8536: a first part with times of 4 bytes, the same again with 8, and at the end the rule for every later time. `first` holds before the first change. */
function zoneFile(path: string): { readonly changes: readonly { readonly at: bigint; readonly to: Zone; readonly summer: boolean }[]; readonly first: Zone; readonly rule: string } | undefined {
  let file: Buffer;
  try {
    file = readFileSync(path);
  } catch {
    return undefined;
  }
  if (file.subarray(0, 4).toString("latin1") !== "TZif") return undefined;
  const view = new DataView(file.buffer, file.byteOffset, file.byteLength);
  const part = (from: number, wide: number) => {
    const [utc = 0, standard = 0, leaps = 0, times = 0, types = 0, chars = 0] = [20, 24, 28, 32, 36, 40].map((i) => view.getUint32(from + i));
    const kinds = from + 44 + times * wide;
    const zones = kinds + times;
    const texts = zones + types * 6;
    return { from: from + 44, times, kinds, zones, types, texts, end: texts + chars + leaps * (wide + 4) + standard + utc };
  };
  const { from, times, kinds, zones, types, texts, end } = part(part(0, 4).end, 8);
  const text = (start: number): string => decode(file.subarray(start, file.indexOf(0, start)));
  const every = Array.from({ length: types }, (_, i) => {
    const at = zones + i * 6;
    return { to: { offset: view.getInt32(at), name: text(texts + view.getUint8(at + 5)) }, summer: view.getUint8(at + 4) !== 0 };
  });
  const kind = (i: number) => every[i] ?? { to: UTC, summer: false };
  return {
    changes: Array.from({ length: times }, (_, i) => ({ at: view.getBigInt64(from + i * 8), ...kind(view.getUint8(kinds + i)) })),
    first: (every.find((one) => !one.summer) ?? kind(0)).to, rule: decode(file.subarray(end)).trim(),
  };
}

const NAME = "(<[^>]*>|(?!<)[^\\d,+-]*)";
const END = "(?![\\d:])";
const TIME = `0*(?:16[0-7]|1[0-5]\\d|\\d?\\d)(?:${END}|:0*[0-5]?\\d(?:${END}|:0*(?:60|[0-5]?\\d)(?!\\d)))`;
const ON = "(J0*(?:36[0-5]|3[0-5]\\d|[12]\\d\\d|[1-9]\\d?)|0*(?:36[0-5]|3[0-5]\\d|[12]?\\d?\\d)|M0*(?:1[0-2]|[1-9])\\.0*[1-5]\\.0*[0-6])";
const RULE = new RegExp(`^${NAME}([+-]?${TIME})(?:(?=.)${NAME}([+-]?${TIME})?(?:,${ON}(?:/(${TIME}))?,${ON}(?:/(${TIME}))?)?)?$`);

/** A zone written as a rule, `PST8PDT,M3.2.0,M11.1.0` or `<+03>-3`, that ends a file or stands alone: hours are counted west. Undefined for a text that is none to the system. */
function byRule(rule: string, at: bigint, file: boolean): Zone | undefined {
  const found = RULE.exec(rule);
  if (found === null) return undefined;
  const [, name = "", west = "0", summer, summerWest, first, firstTime = "2", last, lastTime = "2"] = found;
  const names = [name, summer].map((text) => encode((text ?? "").replace(/^<|>$/g, "")));
  if (names.reduce((all, one) => all + one.length + 1, 0) > (summer === undefined ? 513 : 512)) return undefined;
  // The system puts `_` in the place of each byte a name may not have, and shows 255.
  const [named = "", lightName = ""] = names.map((bytes) => Buffer.from(bytes).toString("latin1").replace(/[^\w :+.-]/g, "_").slice(0, 255));
  const standard: Zone = { offset: 0 - span(west), name: named };
  if (summer === undefined) return standard;
  if (lightName === "") throw new Error(`a time zone whose summer has no name is not read: ${rule}`); // the system gives it a name from another zone
  const light: Zone = { offset: summerWest === undefined ? standard.offset + 3600 : 0 - span(summerWest), name: lightName };
  if (first === undefined || last === undefined) return byHabit(standard, light, at) ?? byRule(`${rule},M3.2.0,M11.1.0`, at, file);
  // Days, weeks and leap years come again after 400 years, so one such span answers for every later time of a file.
  const near = Number(file ? modulo(at, CYCLE) + CYCLE : at < RULED_TO ? at : RULED_TO);
  const [year] = civil(Math.floor(near / DAY));
  const changes = [year - 1, year, year + 1].filter((one) => file || (one >= 1970 && one < 2570)).flatMap((one) => [
    { at: ruleDay(first, one) * DAY + span(firstTime) - standard.offset, to: light }, { at: ruleDay(last, one) * DAY + span(lastTime) - light.offset, to: standard },
  ]);
  return changes.sort((a, b) => a.at - b.at).findLast((change) => change.at <= near)?.to ?? standard;
}
/** The system holds a rule that stands alone to the years from 1970 to 2569: before them the zone's own time is in force, after them what the last change left. This is in 2570. */
const RULED_TO = 18_950_000_000n;
const CYCLE = 146097n * BigInt(DAY);
/** A rule with a summer and no dates changes where New York did, by the machine's file for it, and no more after the file's last change. Undefined where the machine has no such file. */
function byHabit(standard: Zone, light: Zone, at: bigint): Zone | undefined {
  const file = zoneFile(`${ZONES}/posixrules`);
  if (file === undefined) return undefined;
  const { changes, first } = file;
  const theirs = changes.find((change) => !change.summer)?.to ?? first;
  const last = changes.findLast((change) => change.at + BigInt(theirs.offset - standard.offset) <= at);
  return last?.summer === true ? light : standard;
}
/** `-1:30` in seconds. */
function span(text: string): number {
  const [hours = 0, minutes = 0, rest = 0] = text.replace(/^[+-]/, "").split(":").map(Number);
  return (text.startsWith("-") ? -1 : 1) * (hours * 3600 + minutes * 60 + rest);
}
/** `M3.2.0`: the second Sunday of March, week 5 being the last; `J60`: day 60, the leap day never counted; `59`: the day after 59 others. */
function ruleDay(rule: string, year: number): number {
  const start = yearDay(year);
  const leap = yearDay(year + 1) - start === 366;
  const [month = 1, week = 1, day = 0] = rule.replace(/^[MJ]/, "").split(".").map(Number);
  if (rule.startsWith("J")) return start + month - (leap && month >= 60 ? 0 : 1);
  if (!rule.startsWith("M")) return start + month;
  const monthDay = (one: number): number => start + Math.floor((367 * one - 362) / 12) - (one <= 2 ? 0 : leap ? 1 : 2);
  const found = monthDay(month) + ((day - weekday(monthDay(month)) + 7) % 7) + (week - 1) * 7;
  return found >= (month === 12 ? yearDay(year + 1) : monthDay(month + 1)) ? found - 7 : found;
}
