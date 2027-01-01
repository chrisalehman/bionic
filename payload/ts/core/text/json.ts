/** What JSON can hold whole. A member that is `undefined` is no such value: it would be dropped without a word. */
export type Json = string | number | boolean | null | readonly Json[] | { readonly [member: string]: Json };

function written(value: Json, indent: number): string {
  return `${JSON.stringify(value, (_, one: Json) => {
    if (typeof one === "number" && !Number.isFinite(one)) throw new Error(`JSON has no form for ${one}`);
    return one;
  }, indent)}\n`;
}

/** One entry of a record: one line, its members in the order they were written. */
export const jsonLine = (value: Json): string => written(value, 0);
/** A file of one value, which a person may open. */
export const jsonFile = (value: Json): string => written(value, 2);
