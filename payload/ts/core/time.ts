// A moment in the one form that is kept: UTC, to the second. Nothing here asks what time it is. The language's own calendar
// is not used, because the name that holds it also holds the clock, and no file but the clock's may name that.
import { failed, type Result, succeeded } from "./result.ts";

declare const moment: unique symbol;
/** Such as `2026-12-31T23:59:59Z`. Two of them compare as text in the order of time. */
export type Timestamp = string & { readonly [moment]: true };

const FORM = /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$/;
/** The seconds of a day. */
export const DAY = 86_400;
/** The days of 400 years, after which the calendar repeats, its weeks too. */
export const CYCLE = 146_097;
/** The days from 1 March of the year 0 to 1 January 1970. A year counted from March has its leap day at its end. */
const TO_1970 = 719_468;

const whole = (a: number, b: number): number => Math.floor(a / b);
/** The days so many years have, counted from the year 0. */
const daysOfYears = (years: number): number => 365 * years + whole(years, 4) - whole(years, 100) + whole(years, 400);
/** The days of a year counted from March that lie before its month, where March is 0. */
const daysBefore = (month: number): number => whole(153 * month + 2, 5);

/** The day of a date, counted from 1 January 1970. A day past its month's end is one of the next month. */
export function dayOf(year: number, month: number, day: number): number {
  return daysOfYears(month > 2 ? year : year - 1) + daysBefore((month + 9) % 12) + day - 1 - TO_1970;
}

/** The year, month and day of a day counted from 1 January 1970. */
export function civil(days: number): readonly [number, number, number] {
  const from = days + TO_1970;
  const cycle = whole(from, CYCLE);
  const inCycle = from - cycle * CYCLE;
  const yearOfCycle = whole(inCycle - whole(inCycle, 1460) + whole(inCycle, 36_524) - whole(inCycle, CYCLE - 1), 365);
  const inYear = inCycle - daysOfYears(yearOfCycle);
  const fromMarch = whole(5 * inYear + 2, 153);
  const month = fromMarch < 10 ? fromMarch + 3 : fromMarch - 9;
  return [cycle * 400 + yearOfCycle + (month > 2 ? 0 : 1), month, inYear - daysBefore(fromMarch) + 1];
}

export const secondsIn = (hours: number, minutes: number, seconds: number): number => hours * 3600 + minutes * 60 + seconds;
/** The hour, minute and second of a second of a day. */
export const timeOfDay = (inDay: number): readonly [number, number, number] => [whole(inDay, 3600), whole(inDay, 60) % 60, inDay % 60];

/** The seconds since 1970 at a text of the form. A date the calendar has not gives those of another date. */
function secondsAt(text: string): number {
  const part = (from: number, to: number): number => Number(text.slice(from, to));
  return dayOf(part(0, 4), part(5, 7), part(8, 10)) * DAY + secondsIn(part(11, 13), part(14, 16), part(17, 19));
}

function textAt(seconds: number): string {
  const days = whole(seconds, DAY);
  const [year, month, day] = civil(days);
  const [hour, minute, second] = timeOfDay(seconds - days * DAY);
  const two = (value: number): string => String(value).padStart(2, "0");
  return `${String(year).padStart(4, "0")}-${two(month)}-${two(day)}T${two(hour)}:${two(minute)}:${two(second)}Z`;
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
/** Below nought where the second is the earlier one. */
export const secondsBetween = (from: Timestamp, to: Timestamp): number => secondsOf(to) - secondsOf(from);
/** The nearest whole minute, and the later one of two as near. */
export const wholeMinutes = (seconds: number): number => Math.floor(seconds / 60 + 0.5);

/** A moment past the last year the form can write stays where it was. */
export function later(from: Timestamp, seconds: number): Timestamp {
  const then = timestampAt(secondsOf(from) + seconds);
  return then.ok ? then.value : from;
}
