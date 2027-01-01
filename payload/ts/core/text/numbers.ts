/** The number a text ends in, such as an id's. Nothing but its digits is read, and a text that ends in none has the number 0. */
export const endNumber = (text: string): number => Number(/[0-9]+$/.exec(text)?.[0] ?? 0);
