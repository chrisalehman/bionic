// What bionic works out from a list of numbers, whatever they count.

/** Nought for none. */
export const sum = (values: readonly number[]): number => values.reduce((all, one) => all + one, 0);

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
