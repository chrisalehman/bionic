// The one clock. Every reading of now comes through `now`, so the judge's one variable moves all: BIONIC_CLOCK_EPOCH is the
// second this program's clock starts at, and it runs on from there.
import { readFileSync } from "node:fs";
import { performance } from "node:perf_hooks";
import type { Answer, Shell } from "../shapes.ts";
import { atLeast } from "./codes.ts";
import { decode } from "./text.ts";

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

/** `date -u -r <at> +<form>`, without its newline; status 1 for a time it cannot hold. `form` is the shell's own, as `%Y-%m-%dT%H:%MZ`. */
export function utcText(st: Shell, at: number, form: string): Answer<0 | 1> {
  return written(st, at, form, UTC);
}
/** `date -r <at> +<form>`, `printf '%(…)T'`: in the zone of `TZ`, or the machine's, the names of days by the locale. */
export function localText(st: Shell, at: number, form: string): Answer<0 | 1> {
  return written(st, at, form, zoneAt(st.env["TZ"], at));
}

/** `$SECONDS`: whole seconds since this program began, counted as bash does, from one second of the clock to another. */
export function seconds(st: Shell): number {
  return now(st) - (clockPin(st) ?? Math.floor(performance.timeOrigin / 1000));
}

// ---- a time as text

/**
 * The marks the shell's own forms hold. Another is a fault of the program, so that none is printed wrong. `%z` is the
 * offset in force at that time, as perl's `localtime` has it; macOS's `date` prints today's offset for a time before the zone last changed its law.
 */
function written(st: Shell, at: number, form: string, zone: Zone): Answer<0 | 1> {
  if (!Number.isSafeInteger(at)) return { out: "", rc: 1 };
  const wall = at + zone.offset;
  const days = Math.floor(wall / DAY);
  const [year, month, day] = civil(days);
  const inDay = wall - days * DAY;
  const [hour, minute, second] = [Math.floor(inDay / 3600), Math.floor(inDay / 60) % 60, inDay % 60];
  const far = Math.abs(zone.offset);
  const mark = (name: string): string | number => {
    switch (name) {
      case "Y": return String(year).padStart(4, "0");
      case "m": return month;
      case "d": return day;
      case "H": return hour;
      case "I": return ((hour + 11) % 12) + 1;
      case "M": return minute;
      case "S": return second;
      case "p": return names(st).halves[hour < 12 ? 0 : 1] ?? "";
      case "A": return names(st).days[weekday(days)] ?? "";
      case "Z": return zone.name;
      case "z": return `${zone.offset < 0 ? "-" : "+"}${two(Math.floor(far / 3600))}${two(Math.floor(far / 60) % 60)}`;
      case "s": return String(at);
      case "%": return "%";
      default: throw new Error(`the kit's clock does not write '%${name}'`);
    }
  };
  const out = form.replace(/%(-?)(.?)/gsu, (_, bare: string, name: string) => {
    const said = mark(name);
    return typeof said === "string" ? said : bare === "" ? two(said) : String(said);
  });
  return { out, rc: 0 };
}
const DAY = 86400;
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

/** The zone in force at a time: `TZ` names a file or is a rule itself; unset, it is the machine's; empty or unreadable, UTC. */
function zoneAt(tz: string | undefined, at: number): Zone {
  if (tz === "") return UTC;
  const name = (tz ?? "/etc/localtime").replace(/^:/, "");
  try {
    return inFile(readFileSync(name.startsWith("/") ? name : `/usr/share/zoneinfo/${name}`), at);
  } catch {
    return byRule(name, at) ?? UTC;
  }
}

/** RFC 8536: a first part with times of 4 bytes, the same again with 8, and at the end the rule for every later time. */
function inFile(file: Uint8Array, at: number): Zone {
  const view = new DataView(file.buffer, file.byteOffset, file.byteLength);
  if (view.getUint32(0) !== 0x545a6966) throw new Error("no zone file"); // `TZif`
  const part = (from: number, wide: number) => {
    const [utc = 0, standard = 0, leaps = 0, times = 0, types = 0, chars = 0] = [20, 24, 28, 32, 36, 40].map((i) => view.getUint32(from + i));
    const kinds = from + 44 + times * wide;
    const zones = kinds + times;
    const texts = zones + types * 6;
    return { from: from + 44, times, kinds, zones, types, texts, end: texts + chars + leaps * (wide + 4) + standard + utc };
  };
  const { from, times, kinds, zones, types, texts, end } = part(part(0, 4).end, 8);
  const text = (start: number): string => decode(file.subarray(start, file.indexOf(0, start)));
  const zone = (kind: number): Zone => ({ offset: view.getInt32(zones + kind * 6), name: text(texts + view.getUint8(zones + kind * 6 + 5)) });
  let next = 0;
  while (next < times && Number(view.getBigInt64(from + next * 8)) <= at) next += 1;
  if (next === times) {
    const later = byRule(decode(file.subarray(end)).trim(), at);
    if (later !== undefined) return later;
  }
  if (next > 0) return zone(view.getUint8(kinds + next - 1));
  for (let kind = 0; kind < types; kind++) if (view.getUint8(zones + kind * 6 + 4) === 0) return zone(kind);
  return zone(0);
}

/** A zone written as a rule, `PST8PDT,M3.2.0,M11.1.0` or `<+03>-3`: hours are counted west, and a rule left out is that of the United States. */
function byRule(rule: string, at: number): Zone | undefined {
  const NAME = "([A-Za-z]{3,}|<[A-Za-z0-9+-]+>)";
  const TIME = "([+-]?\\d+(?::\\d+){0,2})";
  const found = new RegExp(`^${NAME}${TIME}(?:${NAME}${TIME}?(?:,([^,/]+)(?:/${TIME})?,([^,/]+)(?:/${TIME})?)?)?$`).exec(rule);
  if (found === null) return undefined;
  const [, name = "", west = "0", summer, summerWest, first = "M3.2.0", firstTime = "2", last = "M11.1.0", lastTime = "2"] = found;
  const bare = (text: string): string => text.replace(/[<>]/g, "");
  const standard: Zone = { offset: 0 - span(west), name: bare(name) };
  if (summer === undefined) return standard;
  const light: Zone = { offset: summerWest === undefined ? standard.offset + 3600 : 0 - span(summerWest), name: bare(summer) };
  const [year] = civil(Math.floor((at + standard.offset) / DAY));
  const starts = ruleDay(first, year) * DAY + span(firstTime) - standard.offset;
  const ends = ruleDay(last, year) * DAY + span(lastTime) - light.offset;
  return (starts < ends ? at >= starts && at < ends : at >= starts || at < ends) ? light : standard;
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
