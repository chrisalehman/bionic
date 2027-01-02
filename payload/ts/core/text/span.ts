import { failed, type Result, succeeded } from "../result.ts";
import { secondsIn } from "../time.ts";

const HOURS = "(?:hours?|hrs?|h)";
const MINUTES = "(?:minutes?|mins?|m)";
const SECONDS = "(?:seconds?|secs?|s)";
/** A unit ends where its word does. */
const END = "(?![a-z])";
const BLANK = "[ \\t\\n\\v\\f\\r]";
const BLANK_IN_LINE = "[ \\t\\v\\f\\r]";

const TO = new RegExp(`(\\d)${BLANK}+to${BLANK}+(\\d)`);
const HOURS_AND_MINUTES = new RegExp(`(?<![-\\d.]${BLANK}*)(\\d+)${BLANK}*${HOURS}${BLANK}*(\\d+)${BLANK}*${MINUTES}${END}`);
const SPAN = new RegExp(`(\\d+)(?:${BLANK_IN_LINE}*-${BLANK_IN_LINE}*(\\d+))?${BLANK_IN_LINE}*(?:(${HOURS})|(${MINUTES})|${SECONDS})${END}`);

/**
 * The seconds of the one span of time some words give: `90s`, `~6m`, `1h 30m`, or `90 to 150 minutes`, which is its longer
 * end. Words with no span, with two, with a number that is no part of it or with none but zero are refused, never guessed at.
 */
export function parseSpan(words: string): Result<number, { readonly why: "not-one-span" }> {
  const text = words.toLowerCase().replace(/[~,]/g, " ").replace(/[–—]/g, "-").replace(TO, "$1-$2")
    .replace(HOURS_AND_MINUTES, (_, hours: string, minutes: string) => `${Number(hours) * 60 + Number(minutes)}m`);
  const span = SPAN.exec(text);
  // A second span leaves its number behind, as any number does that is no part of the first.
  if (span === null || /\d/.test(text.replace(span[0], ""))) return failed({ why: "not-one-span" });
  const [, from, to = "0", hours, minutes] = span;
  const count = Math.max(Number(from), Number(to));
  const seconds = hours !== undefined ? secondsIn(count, 0, 0) : minutes !== undefined ? secondsIn(0, count, 0) : count;
  return seconds > 0 && Number.isSafeInteger(seconds) ? succeeded(seconds) : failed({ why: "not-one-span" });
}
/** The same in whole minutes. One that has begun counts as one, so that no time is cut off. */
export function parseMinutes(words: string): ReturnType<typeof parseSpan> {
  const seconds = parseSpan(words);
  return seconds.ok ? succeeded(Math.ceil(seconds.value / secondsIn(0, 1, 0))) : seconds;
}
