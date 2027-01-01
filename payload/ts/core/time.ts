// A moment in the one form that is kept: UTC, to the second. Nothing here asks what time it is. The language's own calendar
// is not used, because the name that holds it also holds the clock, and no file but the clock's may name that.
import { failed, type Result, succeeded } from "./result.ts";

declare const moment: unique symbol;
/** Such as `2026-12-31T23:59:59Z`. Two of them compare as text in the order of time. */
export type Timestamp = string & { readonly [moment]: true };

const FORM = /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$/;
const DAY = 86_400;
/** The days from 1 March of the year 0 to 1 January 1970. A year counted from March has its leap day at its end. */
const TO_1970 = 719_468;
/** The days of 400 years, after which the calendar repeats. */
const CYCLE = 146_097;

const whole = (a: number, b: number): number => Math.floor(a / b);
/** The days of a year counted from March that lie before its month, where March is 0. */
const daysBefore = (month: number): number => whole(153 * month + 2, 5);

/** The seconds since 1970 at a text of the form. A date the calendar has not gives those of another date. */
function secondsAt(text: string): number {
  const part = (from: number, to: number): number => Number(text.slice(from, to));
  const month = part(5, 7);
  const year = month > 2 ? part(0, 4) : part(0, 4) - 1;
  const days = 365 * year + whole(year, 4) - whole(year, 100) + whole(year, 400) + daysBefore((month + 9) % 12) + part(8, 10) - 1 - TO_1970;
  return days * DAY + part(11, 13) * 3600 + part(14, 16) * 60 + part(17, 19);
}

/** The year, month and day of a day counted from 1 January 1970. */
export function civil(days: number): readonly [number, number, number] {
  const from = days + TO_1970;
  const cycle = whole(from, CYCLE);
  const inCycle = from - cycle * CYCLE;
  const yearOfCycle = whole(inCycle - whole(inCycle, 1460) + whole(inCycle, 36_524) - whole(inCycle, CYCLE - 1), 365);
  const inYear = inCycle - (365 * yearOfCycle + whole(yearOfCycle, 4) - whole(yearOfCycle, 100));
  const fromMarch = whole(5 * inYear + 2, 153);
  const month = fromMarch < 10 ? fromMarch + 3 : fromMarch - 9;
  return [cycle * 400 + yearOfCycle + (month > 2 ? 0 : 1), month, inYear - daysBefore(fromMarch) + 1];
}

function textAt(seconds: number): string {
  const days = whole(seconds, DAY);
  const [year, month, day] = civil(days);
  const inDay = seconds - days * DAY;
  const wide = (value: number, width: number): string => String(value).padStart(width, "0");
  return `${wide(year, 4)}-${wide(month, 2)}-${wide(day, 2)}T${wide(whole(inDay, 3600), 2)}:${wide(whole(inDay, 60) % 60, 2)}:${wide(inDay % 60, 2)}Z`;
}

/** A moment that is none, such as 30 February, reads as another one, so it does not come back as it was written. */
const isTimestamp = (text: string): text is Timestamp => FORM.test(text) && textAt(secondsAt(text)) === text;

export function parseTimestamp(text: string): Result<Timestamp, { readonly why: "form" | "no-such-moment" }> {
  return isTimestamp(text) ? succeeded(text) : failed({ why: FORM.test(text) ? "no-such-moment" : "form" });
}

/** The second that holds the moment so many seconds after the start of 1970. The form has no year outside 0 to 9999. */
export function timestampAt(seconds: number): Result<Timestamp, { readonly why: "out-of-range" }> {
  const text = textAt(Math.floor(seconds));
  return isTimestamp(text) ? succeeded(text) : failed({ why: "out-of-range" });
}

/** The seconds from the start of 1970. The time between two timestamps is the difference of two of these. */
export const secondsOf = (timestamp: Timestamp): number => secondsAt(timestamp);
