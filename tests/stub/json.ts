// How the stub reads JSON that comes from the plugin: as an unknown value, asked member by member. The stub imports nothing from the
// program it tests, so it has these of its own.

export type Members = Readonly<Record<string, unknown>>;

export const isObject = (found: unknown): found is Members => typeof found === "object" && found !== null && !Array.isArray(found);
export const isList = (found: unknown): found is readonly unknown[] => Array.isArray(found);
export const isText = (found: unknown): found is string => typeof found === "string";

/** What a text holds, and undefined, which no JSON is, where it is not JSON. */
export function parsed(text: string): unknown {
  try {
    const whole: unknown = JSON.parse(text);
    return whole;
  } catch {
    return undefined;
  }
}

/** Ends the test where an object has a member the stub has no rule for, so that nothing the real one would act on is passed over in silence. */
export function only(found: Members, known: readonly string[], what: string): void {
  const more = Object.keys(found).filter((name) => !known.includes(name));
  if (more.length > 0) throw new Error(`the stub does not model ${more.join(", ")} in ${what}`);
}
