// The arguments of a tool: what each may be, said once. What Claude is shown of them, their type in a handler and the reading of a
// call all follow from it, so nothing is shown that is refused and nothing is taken that was not shown.
import { failed, type Result, succeeded } from "../core/result.ts";
import type { Json } from "../core/text/json.ts";
import { parseSpan } from "../core/text/span.ts";
import { STEPS } from "../formats/documents/head.ts";
import { regression } from "../formats/documents/settings.ts";
import { fitted, isList, isObject, members, type Plan, type Shape, type ValueOf } from "../formats/shape.ts";

export interface Argument<T = unknown> {
  readonly shape: Shape<T>;
  /** Whether a call without it is refused. */
  readonly needed: boolean;
  /** Claude reads it to fill the argument in. */
  readonly says: string;
}
/** One way to call a tool: its arguments by name. A tool with more than one way takes the arguments of one and never a mixture. */
export type Form = Readonly<Record<string, Argument>>;

type Given<F extends Form> = { readonly [Name in keyof F]: ValueOf<F[Name]["shape"]> | (F[Name]["needed"] extends true ? never : null) };
/** What the handler is given: the arguments of the form the call is in, each that was left out as null. */
export type GivenIn<Forms extends readonly Form[]> = { readonly [At in keyof Forms]: Given<Forms[At]> }[number];

export const needed = <T>(shape: Shape<T>, says: string): Argument<T> & { readonly needed: true } => ({ shape, says, needed: true });
export const maybe = <T>(shape: Shape<T>, says: string): Argument<T> & { readonly needed: false } => ({ shape, says, needed: false });

// ---- what only an argument may be

const isText = (found: unknown): found is string => typeof found === "string";
const isNumber = (from: number, to = Number.MAX_SAFE_INTEGER) => (found: unknown): boolean => Number.isSafeInteger(found) && Number(found) >= from && Number(found) <= to;
/** One that begins with `-` would be read as an option of git. */
const NAME_FOR_GIT = /^[^-\s]\S*$/;
const WEB_ADDRESS = /^https?:\/\/\S+$/;
const REQUIREMENT = /^REQ-[0-9]+$/;
const one = <T>(of: keyof typeof KINDS, accepts: (found: unknown) => boolean): Shape<T> => ({ is: "one", of, accepts });

/** The answers to a decision that has no options. */
export const YES_OR_NO = ["yes", "no"] as const;

/** What Claude is shown of each kind of single value. Every id is a kind of its own, and is text. */
const KINDS = {
  "text": { type: "string", minLength: 1 },
  "absolute path": { type: "string", pattern: "^/" },
  "timestamp": { type: "string", description: "A moment in UTC, such as 2026-12-31T23:59:59Z." },
  "whole number": { type: "integer", minimum: 0 },
  "flag": { type: "boolean" },
  "mark": { type: "boolean", enum: [true] },
  "number from 1": { type: "integer", minimum: 1 },
  "answer to a decision": { anyOf: [{ type: "integer", minimum: 1 }, { type: "string", enum: YES_OR_NO }] },
  "percentage": { type: "integer", minimum: 1, maximum: 100 },
  "step": { type: "integer", enum: STEPS },
  "span of time": { type: "string", description: "A span of time, such as 90m or 2h." },
  "how often the full test run is made": { type: "string", description: "yes, no, end, or after how many tasks." },
  "name for git": { type: "string", pattern: NAME_FOR_GIT.source },
  "web address": { type: "string", pattern: WEB_ADDRESS.source },
  "finding": { type: "string", description: "`<review file>#<number>`, or `<review file>#<criterion>` for a criterion the review found not met." },
  "criterion's test": { type: "string", description: "`<test file> § <title>`." },
  "requirement": { type: "string", pattern: REQUIREMENT.source },
} as const satisfies Readonly<Record<string, Json>>;

/** True, or left out: that something is not so is said by saying nothing. */
export const mark: Shape<true> = one("mark", (found) => found === true);
export const numberFromOne: Shape<number> = one("number from 1", isNumber(1));
/** An option by its number, or yes or no where the decision has no options. */
export const decisionAnswer: Shape<number | (typeof YES_OR_NO)[number]> = one("answer to a decision", (found) => YES_OR_NO.some((known) => known === found) || isNumber(1)(found));
export const percentage: Shape<number> = one("percentage", isNumber(1, 100));
export const step: Shape<(typeof STEPS)[number]> = one("step", (found) => STEPS.some((known) => known === found));
export const spanOfTime: Shape<string> = one("span of time", (found) => isText(found) && parseSpan(found).ok);
export const regressionWords: Shape<string> = one("how often the full test run is made", (found) => isText(found) && regression(found).value !== null);
/** A branch or a commit, by any name git takes. */
export const nameForGit: Shape<string> = one("name for git", (found) => isText(found) && NAME_FOR_GIT.test(found));
export const webAddress: Shape<string> = one("web address", (found) => isText(found) && WEB_ADDRESS.test(found));
export const findingName: Shape<string> = one("finding", (found) => isText(found) && /^[^#]*[^#\s]#[^#\s]+$/.test(found));
export const criterionTest: Shape<string> = one("criterion's test", (found) => isText(found) && /^\S.* § .*\S$/.test(found));
/** A requirement, by its id. */
export const requirement: Shape<string> = one("requirement", (found) => isText(found) && REQUIREMENT.test(found));

// ---- a call read

/** A list with nothing in it, anywhere in the value, leaves open whether something was forgotten. */
const holdsEmptyList = (found: unknown): boolean =>
  isList(found) ? found.length === 0 || found.some(holdsEmptyList) : isObject(found) && Object.values(found).some(holdsEmptyList);
const fits = (shape: Shape<unknown>, found: unknown): boolean => fitted(shape, found).ok && !holdsEmptyList(found);

export type Arguments = Readonly<Record<string, unknown>>;
/** Whether a call is in this form: each argument that is needed is there, none is there that the form does not name, and each is as it says. */
function isIn(form: Form, given: Arguments): boolean {
  const asked = Object.entries(form).filter(([name, argument]) => argument.needed || Object.hasOwn(given, name));
  return fits(members(Object.fromEntries(asked.map(([name, { shape }]) => [name, shape]))), given);
}

/** What is not as any form says: the arguments of such a name whose value no form takes. A name no form has is not repeated. */
export interface Unread {
  readonly arguments: readonly string[];
}
/** The arguments of the form a call is in, each that was left out as null. They are then as `GivenIn` says of those forms. */
export function readArguments(forms: readonly Form[], given: Arguments): Result<Arguments, Unread> {
  const form = forms.find((each) => isIn(each, given));
  if (form === undefined) {
    const wrong = namesIn(forms).filter((name) => Object.hasOwn(given, name) && !shapesOf(forms, name).some((shape) => fits(shape, given[name])));
    return failed({ arguments: wrong });
  }
  return succeeded(Object.fromEntries(Object.keys(form).map((name) => [name, Object.hasOwn(given, name) ? given[name] : null])));
}

// ---- what Claude is shown

/** The name of every argument of the forms, each once. */
const namesIn = (forms: readonly Form[]): readonly string[] => [...new Set(forms.flatMap((form) => Object.keys(form)))];
const argumentsNamed = (forms: readonly Form[], name: string): readonly Argument[] => forms.flatMap((form) => (Object.hasOwn(form, name) ? form[name] ?? [] : []));
const shapesOf = (forms: readonly Form[], name: string): readonly Shape<unknown>[] => argumentsNamed(forms, name).map(({ shape }) => shape);

const isKind = (of: string): of is keyof typeof KINDS => Object.hasOwn(KINDS, of);
function schemaOf(plan: Plan): Readonly<Record<string, Json>> {
  switch (plan.is) {
    case "one":
      if (isKind(plan.of)) return KINDS[plan.of];
      if (plan.of.endsWith(" id")) return { type: "string", minLength: 1 };
      throw new Error(`no schema for the kind ${plan.of}`);
    case "word":
      return { type: "string", enum: plan.words };
    case "or-null":
      return { anyOf: [schemaOf(plan.plan), { type: "null" }] };
    case "list":
      return { type: "array", items: schemaOf(plan.plan), minItems: 1 };
    case "members":
      return objectSchema(Object.fromEntries(Object.entries(plan.members).map(([name, part]) => [name, schemaOf(part)])), Object.keys(plan.members));
    case "variants":
      return { anyOf: Object.entries(plan.variants).map(([word, parts]) => schemaOf({ is: "members", members: { [plan.by]: { is: "word", words: [word] }, ...parts } })) };
  }
}
const objectSchema = (properties: Readonly<Record<string, Json>>, required: readonly string[]): Readonly<Record<string, Json>> => ({
  type: "object", properties, ...(required.length > 0 ? { required } : {}), additionalProperties: false,
});

/** One argument as every form has it: closed words are joined into one list, and what else differs stands side by side. */
function propertySchema(forms: readonly Form[], name: string): Json {
  const shapes = shapesOf(forms, name);
  const words = shapes.flatMap((shape) => (shape.is === "word" ? shape.words : []));
  const others = shapes.filter((shape) => shape.is !== "word").map(schemaOf);
  const all = [...(words.length > 0 ? [schemaOf({ is: "word", words: [...new Set(words)] })] : []), ...new Map(others.map((schema) => [JSON.stringify(schema), schema])).values()];
  const [only, ...more] = all;
  const schema = only === undefined || more.length > 0 ? { anyOf: all } : only;
  const says = new Set([...argumentsNamed(forms, name).map((argument) => argument.says), ...("description" in schema && isText(schema["description"]) ? [schema["description"]] : [])]);
  return { ...schema, description: [...says].join(" ") };
}
/**
 * The JSON Schema of every form together. Claude Code takes none that asks for one of several forms at its top, so it shows every
 * argument and asks for those each form needs; the description of the tool says the forms.
 */
export function argumentsSchema(forms: readonly Form[]): Readonly<Record<string, Json>> {
  const names = namesIn(forms);
  return objectSchema(
    Object.fromEntries(names.map((name) => [name, propertySchema(forms, name)])),
    names.filter((name) => forms.every((form) => Object.hasOwn(form, name) && form[name]?.needed === true)),
  );
}

/** More closed words than these would hide the form they stand in. */
const MOST_WORDS = 6;
/** A form as its reader calls it, such as `finding, resolution=fix, why, [byPrincipal]`. An argument in brackets may be left out. */
export const formText = (form: Form): string => Object.entries(form).map(([name, { shape, needed: isNeeded }]) => {
  const whole = shape.is === "word" && shape.words.length <= MOST_WORDS ? `${name}=${shape.words.join("|")}` : name;
  return isNeeded ? whole : `[${whole}]`;
}).join(", ");
/** Every form in one line, and nothing where the tool takes no argument at all. */
export const formsText = (forms: readonly Form[]): string => forms.map(formText).map((one) => (one === "" ? "no argument" : one)).join("; or ");
