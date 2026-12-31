// The one clock. Every reading of now comes through `now`, so the judge's one variable moves all: BIONIC_CLOCK_EPOCH is the
// second this program's clock starts at, and it runs on from there.
import type { Answer, Shell } from "../shapes.ts";
import { unwritten } from "./unwritten.ts";

/** `date +%s`: now, in whole seconds. It does not obey BIONIC_NOW_EPOCH. */
export function now(st: Shell): number {
  return unwritten("now");
}

/** Now where the shell's own pin is obeyed: BIONIC_NOW_EPOCH when it is digits, as it was written, else `now`. */
export function pinnedNow(st: Shell): string {
  return unwritten("pinnedNow");
}

/** `date -u -r <at> +<form>`, without its newline; status 1 for a time it cannot hold. `form` is the shell's own, as `%Y-%m-%dT%H:%MZ`. */
export function utcText(st: Shell, at: number, form: string): Answer<0 | 1> {
  return unwritten("utcText");
}
/** `date -r <at> +<form>`, `printf '%(…)T'`: in the zone of `TZ`, or the machine's, the names of days by the locale. */
export function localText(st: Shell, at: number, form: string): Answer<0 | 1> {
  return unwritten("localText");
}

/** `$SECONDS`: whole seconds since this program began. */
export function seconds(st: Shell): number {
  return unwritten("seconds");
}
