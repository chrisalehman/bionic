/** A number of things with the words for them. Of one thing a sentence says other words than of none or several, which have an s more where nothing else is given. */
export const counted = (number: number, one: string, more = `${one}s`): string => `${number} ${number === 1 ? one : more}`;
