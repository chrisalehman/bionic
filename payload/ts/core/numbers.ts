// What bionic works out from a list of numbers, whatever they count.

/** Nought for none. */
export const sum = (values: readonly number[]): number => values.reduce((all, one) => all + one, 0);
