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

/**
 * A number with so many decimals, as awk and printf write it. The two ways to round part only where a value stands exactly between two
 * others, as 2.25 does between 2.2 and 2.3: these take the one that ends on an even figure, and `toFixed` takes the greater.
 */
export function withDecimals(decimals: number, value: number): string {
  // Only a value that is a whole number of these parts can stand exactly between two: 2.35 is none, for it is held as a little more.
  const isHeldWhole = Number.isInteger(value * 2 ** (decimals + 1));
  const shifted = Math.abs(value) * 10 ** decimals;
  if (!isHeldWhole || shifted % 1 !== 0.5) return value.toFixed(decimals);
  const below = Math.floor(shifted);
  return (Math.sign(value) * (below % 2 === 0 ? below : below + 1) / 10 ** decimals).toFixed(decimals);
}
