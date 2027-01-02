// What bionic works out from a list of numbers, or of names with a number, whatever they count.

/** Nought for none. */
export const sum = (values: readonly number[]): number => values.reduce((all, one) => all + one, 0);

/** The number after the highest of the names given before, each a letter with a number from 1 on behind it, such as 4 after D3. A name of another form has none. */
export const numberAfter = (letter: string, given: readonly string[]): number =>
  1 + Math.max(0, ...given.filter((name) => name.startsWith(letter) && /^[1-9][0-9]*$/.test(name.slice(letter.length))).map((name) => Number(name.slice(letter.length))));

/**
 * The value that so large a share of them is not above, read between the two next to it. Null where there are none. Each of the two is
 * taken by its own part, so that halfway is half their sum to the last digit, and rounds as that does.
 */
export function valueAt(share: number, values: readonly number[]): number | null {
  const sorted = values.toSorted((a, b) => a - b);
  const place = share * (sorted.length - 1);
  const [below, above] = [sorted[Math.floor(place)], sorted[Math.ceil(place)]];
  const part = place - Math.floor(place);
  return below === undefined || above === undefined ? null : below * (1 - part) + above * part;
}
