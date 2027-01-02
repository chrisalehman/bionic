// What a change of a text is made of, for whoever approved the text and is asked about the change: the lines taken out and put in, with
// three lines about them, in the form `diff -u` has.

/**
 * The most lines taken out and put in that a shortest way is looked for. The work grows with the square of it, and nobody reads a change of
 * so many line by line. Past it all from the first changed line to the last is shown as taken out and put in, which is true of the two
 * texts and only longer than it might be.
 */
const MOST_CHANGES = 2000;
/** The lines that stay which are shown before and after a change. */
const ABOUT = 3;

/** Each with its line feed, which the last one may lack. */
const linesOf = (text: string): readonly string[] => text.match(/[^\n]*\n|[^\n]+$/g) ?? [];
const none = (lines: number): boolean[] => new Array<boolean>(lines).fill(false);

/** Which lines of each text are changed, by their places. */
interface Changed {
  readonly out: readonly boolean[];
  readonly in: readonly boolean[];
}

/**
 * The fewest lines to take out of one text and to put in to have the other, and null where they are more than is looked for. A diagonal is
 * how much further the first text has been gone through than the second. `steps` keeps, for each number of changes, how far into the first
 * text one change fewer led on each diagonal, so that the way is found back from the end.
 */
function fewest(was: readonly string[], is: readonly string[]): Changed | null {
  const most = Math.min(was.length + is.length, MOST_CHANGES);
  const middle = most + 1;
  const reached = new Array<number>(2 * most + 3).fill(0);
  const steps: (readonly number[])[] = [];
  for (let changes = 0; changes <= most; changes += 1) {
    const before = reached.slice(middle - changes - 1, middle + changes + 2);
    steps.push(before);
    for (let diagonal = -changes; diagonal <= changes; diagonal += 2) {
      let old = changes === 0 ? 0 : lastChange(before, diagonal, changes).to;
      while (old < was.length && old - diagonal < is.length && was[old] === is[old - diagonal]) old += 1;
      reached[middle + diagonal] = old;
      if (old >= was.length && old - diagonal >= is.length) return wayBack(was.length, is.length, steps);
    }
  }
  return null;
}
/** The last change on the way to a diagonal: a line put in from the diagonal above it or one taken out from the one below, whichever led further. */
function lastChange(before: readonly number[], diagonal: number, changes: number): { readonly isIn: boolean; readonly from: number; readonly to: number } {
  const at = (one: number): number => before[changes + 1 + one] ?? 0;
  const [below, above] = [at(diagonal - 1), at(diagonal + 1)];
  const isIn = diagonal === -changes || (diagonal !== changes && below < above);
  return isIn ? { isIn, from: above, to: above } : { isIn, from: below, to: below + 1 };
}
function wayBack(oldLines: number, newLines: number, steps: readonly (readonly number[])[]): Changed {
  const changed = { out: none(oldLines), in: none(newLines) };
  let diagonal = oldLines - newLines;
  for (const [changes, before] of [...steps.entries()].slice(1).reverse()) {
    const { isIn, from } = lastChange(before, diagonal, changes);
    diagonal += isIn ? 1 : -1;
    if (isIn) changed.in[from - diagonal] = true;
    else changed.out[from] = true;
  }
  return changed;
}

/** A change that may stand in several places, as a row among rows like it may, stands in the last of them. */
function movedDown(lines: readonly string[], changed: readonly boolean[]): readonly boolean[] {
  const moved = [...changed];
  const pastChanged = (from: number): number => {
    let end = from;
    while (moved[end] === true) end += 1;
    return end;
  };
  let from = 0;
  while (from < lines.length) {
    let end = pastChanged(from);
    if (end === from) { from += 1; continue; }
    while (end < lines.length && lines[from] === lines[end]) {
      moved[from] = false;
      moved[end] = true;
      from += 1;
      end = pastChanged(end);
    }
    from = end;
  }
  return moved;
}

interface Line {
  readonly mark: " " | "-" | "+";
  readonly text: string;
}
function marked(was: readonly string[], is: readonly string[], changed: Changed): readonly Line[] {
  const all: Line[] = [];
  let [old, now] = [0, 0];
  while (old < was.length || now < is.length) {
    for (; changed.out[old] === true; old += 1) all.push({ mark: "-", text: was[old] ?? "" });
    for (; changed.in[now] === true; now += 1) all.push({ mark: "+", text: is[now] ?? "" });
    if (old < was.length) all.push({ mark: " ", text: was[old] ?? "" });
    old += 1;
    now += 1;
  }
  return all;
}

/** The lines of one text that a part shows, as the part's head has them. Where it shows none of them, the head names the line before. */
const span = (before: number, lines: number): string => (lines === 1 ? `${before + 1}` : `${lines === 0 ? before : before + 1},${lines}`);

/** The changed lines between two texts, in parts, each under a head that says where it stands. It is empty where the two are the same. */
export function changedLines(was: string, is: string): string {
  const [old, now] = [linesOf(was), linesOf(is)];
  const shorter = Math.min(old.length, now.length);
  let head = 0;
  while (head < shorter && old[head] === now[head]) head += 1;
  let tail = 0;
  while (tail < shorter - head && old[old.length - 1 - tail] === now[now.length - 1 - tail]) tail += 1;
  const [oldPart, newPart] = [old.slice(head, old.length - tail), now.slice(head, now.length - tail)];
  const part = fewest(oldPart, newPart) ?? { out: oldPart.map(() => true), in: newPart.map(() => true) };
  const whole = (own: readonly boolean[]): readonly boolean[] => [...none(head), ...own, ...none(tail)];
  const lines = marked(old, now, { out: movedDown(old, whole(part.out)), in: movedDown(now, whole(part.in)) });

  const parts: { readonly from: number; to: number }[] = [];
  for (const [at, { mark }] of lines.entries()) {
    if (mark === " ") continue;
    const last = parts.at(-1);
    if (last !== undefined && at - last.to <= 2 * ABOUT) last.to = at + 1;
    else parts.push({ from: at, to: at + 1 });
  }
  const without = (some: readonly Line[], other: "-" | "+"): number => some.filter(({ mark }) => mark !== other).length;
  return parts.map(({ from, to }) => {
    const start = Math.max(0, from - ABOUT);
    const [before, shown] = [lines.slice(0, start), lines.slice(start, to + ABOUT)];
    const text = shown.map(({ mark, text: line }) => `${mark}${line}${line.endsWith("\n") ? "" : "\n\\ No newline at end of file\n"}`).join("");
    return `@@ -${span(without(before, "+"), without(shown, "+"))} +${span(without(before, "-"), without(shown, "-"))} @@\n${text}`;
  }).join("");
}
