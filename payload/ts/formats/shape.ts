// What a member of a kept file may be. A format declares its members once, with the words of this file, and its type, its
// reading and its writing all follow from that. A shape is data, so that one function checks every format and a test can ask
// whether its sample reaches each member. A member is never left out: one that holds nothing is null or an empty list, and is
// there. A record that gains a member after it has entries says so of it, and an entry written before is read as holding nothing.
import { type Id, parseId, type ProcessIdentity } from "../core/ids.ts";
import type { MaskedText } from "../core/mask.ts";
import { failed, type Result, succeeded } from "../core/result.ts";
import type { Json } from "../core/text/json.ts";
import { parseTimestamp, type Timestamp } from "../core/time.ts";

/** A shape without its type: what is asked of a value, part by part. */
export type Plan = (
  | { readonly is: "one"; readonly of: string; readonly accepts: (found: unknown) => boolean }
  | { readonly is: "word"; readonly words: readonly string[] }
  | { readonly is: "or-null"; readonly plan: Plan }
  | { readonly is: "list"; readonly plan: Plan }
  | { readonly is: "members"; readonly members: Plans }
  /** An object whose other members follow from the word its member `by` holds. */
  | { readonly is: "variants"; readonly by: string; readonly variants: Readonly<Record<string, Plans>> }
) & {
  /** A member that entries of its record were written without. */
  readonly addedLater?: true;
};
export type Plans = Readonly<Record<string, Plan>>;

declare const typeOf: unique symbol;
/** A plan and the type of the values it accepts, which exists for the compiler alone. */
export type Shape<T> = Plan & { readonly [typeOf]?: T };
type Shapes = Readonly<Record<string, Shape<unknown>>>;

export type ValueOf<S> = S extends { readonly [typeOf]?: infer T } ? T : never;
type Members<M extends Shapes> = { readonly [Name in keyof M]: ValueOf<M[Name]> };
type Variants<By extends string, V extends Readonly<Record<string, Shapes>>> = {
  [Word in keyof V & string]: { readonly [Name in By | keyof V[Word]]: Name extends keyof V[Word] ? ValueOf<V[Word][Name]> : Word };
}[keyof V & string];

// ---- the words

const one = <T>(of: string, accepts: (found: unknown) => boolean): Shape<T> => ({ is: "one", of, accepts });
const isText = (found: unknown): found is string => typeof found === "string";

export const text: Shape<string> = one("text", isText);
/** Text with more in it than blanks, for a member that is looked for in another text or that a yes is given to: nothing would be found everywhere. */
export const wordedText: Shape<string> = one("text", (found) => isText(found) && found.trim() !== "");
/** A command's text. The compiler lets none be written but one whose secrets were covered; what is read was covered as it was written. */
export const maskedText: Shape<MaskedText> = one("text", isText);
/** From 0 up. */
export const wholeNumber: Shape<number> = one("whole number", (found) => Number.isSafeInteger(found) && Number(found) >= 0);
/** A measured figure, from 0 up. */
export const amount: Shape<number> = one("amount", (found) => Number.isFinite(found) && Number(found) >= 0);
export const flag: Shape<boolean> = one("flag", (found) => typeof found === "boolean");
export const timestamp: Shape<Timestamp> = one("timestamp", (found) => isText(found) && parseTimestamp(found).ok);
export const absolutePath: Shape<string> = one("absolute path", (found) => isText(found) && found.startsWith("/") && !found.includes("\0"));
export const id = <const Kind extends string>(kind: Kind): Shape<Id<Kind>> => one(`${kind} id`, (found) => isText(found) && parseId(kind, found).ok);
export const oneOf = <const Word extends string>(...words: readonly Word[]): Shape<Word> => ({ is: "word", words });
export const orNull = <T>(shape: Shape<T>): Shape<T | null> => ({ is: "or-null", plan: shape });
export const listOf = <T>(shape: Shape<T>): Shape<readonly T[]> => ({ is: "list", plan: shape });
// A member a record gains after it has entries. An older entry is read with the empty value of the member's kind, so only a member
// that can be empty is gained this way. Whatever is written holds it.
export const addedOrNull = <T>(shape: Shape<T>): Shape<T | null> => ({ ...orNull(shape), addedLater: true });
export const addedListOf = <T>(shape: Shape<T>): Shape<readonly T[]> => ({ ...listOf(shape), addedLater: true });
/** An object of these members and no other. */
export const members = <const M extends Shapes>(all: M): Shape<Members<M>> => ({ is: "members", members: all });
/** An object whose member `by` holds one of the words, and which has that word's members beside it and no other. */
export const variants = <const By extends string, const V extends Readonly<Record<string, Shapes>>>(by: By, all: V): Shape<Variants<By, V>> => ({ is: "variants", by, variants: all });
export const processIdentity: Shape<ProcessIdentity> = members({ pid: wholeNumber, startedAt: timestamp });

// ---- asking a value

export const isList = (found: unknown): found is readonly unknown[] => Array.isArray(found);
export const isObject = (found: unknown): found is Readonly<Record<string, unknown>> => typeof found === "object" && found !== null && !isList(found);

/** The members an object of this plan has, and null where the word that says so is none of the plan's. */
export function membersOf(plan: Extract<Plan, { readonly is: "members" | "variants" }>, found: Readonly<Record<string, unknown>>): Plans | null {
  if (plan.is === "members") return plan.members;
  const word = found[plan.by];
  const named = isText(word) && Object.hasOwn(plan.variants, word) ? plan.variants[word] : undefined;
  return named === undefined ? null : { [plan.by]: { is: "word", words: [String(word)] }, ...named };
}

/**
 * The place of the first part that is not as the plan says, and null where every part is. It is made of names the format
 * declares and of positions, and of nothing the value holds, because it is said to people and the file may hold anything. A
 * member the format does not name has the place `?`.
 */
function misfit(plan: Plan, found: unknown, at: string): string | null {
  const named = (name: string): string => (at === "" ? name : `${at}.${name}`);
  switch (plan.is) {
    case "one":
      return plan.accepts(found) ? null : at;
    case "word":
      return isText(found) && plan.words.includes(found) ? null : at;
    case "or-null":
      return found === null ? null : misfit(plan.plan, found, at);
    case "list": {
      if (!isList(found)) return at;
      for (const [index, item] of found.entries()) {
        const wrong = misfit(plan.plan, item, `${at}[${index}]`);
        if (wrong !== null) return wrong;
      }
      return null;
    }
    case "members":
    case "variants": {
      if (!isObject(found)) return at;
      const asked = membersOf(plan, found);
      if (asked === null) return plan.is === "variants" ? named(plan.by) : at;
      for (const [name, part] of Object.entries(asked)) {
        const wrong = Object.hasOwn(found, name) ? misfit(part, found[name], named(name)) : named(name);
        if (wrong !== null) return wrong;
      }
      return Object.keys(found).every((name) => Object.hasOwn(asked, name)) ? null : named("?");
    }
  }
}

/**
 * What was read from a file, with each member an older entry lacks filled in: null, or an empty list. A file's contents alone are
 * completed, and then asked; a value to be written and the arguments of a tool are asked as they are.
 */
export function completed(plan: Plan, found: unknown): unknown {
  if (plan.is === "or-null") return found === null ? null : completed(plan.plan, found);
  if (plan.is === "list") return isList(found) ? found.map((item) => completed(plan.plan, item)) : found;
  if ((plan.is !== "members" && plan.is !== "variants") || !isObject(found)) return found;
  const asked = membersOf(plan, found);
  if (asked === null) return found;
  const held = Object.entries(found).map(([name, value]): [string, unknown] => {
    const part = Object.hasOwn(asked, name) ? asked[name] : undefined;
    return [name, part === undefined ? value : completed(part, value)];
  });
  const lacking = Object.entries(asked).filter(([name, part]) => part.addedLater === true && !Object.hasOwn(found, name));
  return Object.fromEntries([...held, ...lacking.map(([name, part]): [string, unknown] => [name, part.is === "list" ? [] : null])]);
}

/** The value itself where it is as the shape says, and otherwise the place of its first part that is not. */
export function fitted<T>(shape: Shape<T>, found: unknown): Result<T, { readonly member: string }> {
  const member = misfit(shape, found, "");
  const fits = (_: unknown): _ is T => member === null;
  return fits(found) ? succeeded(found) : failed({ member: member ?? "" });
}

/** A value that fits, with its members in the order they are declared in. */
export function inOrder(plan: Plan, value: unknown): Json {
  if (plan.is === "or-null" && value !== null) return inOrder(plan.plan, value);
  if (plan.is === "list" && isList(value)) return value.map((item) => inOrder(plan.plan, item));
  if ((plan.is === "members" || plan.is === "variants") && isObject(value)) {
    return Object.fromEntries(Object.entries(membersOf(plan, value) ?? {}).map(([name, part]) => [name, inOrder(part, value[name])]));
  }
  if (value === null || typeof value === "string" || typeof value === "number" || typeof value === "boolean") return value;
  throw new Error("the value does not fit its plan");
}
