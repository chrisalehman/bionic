// The helpers for text: each stands in the one folder of the core and on the list beside it, with the need of bionic it serves. A helper
// nobody listed is how a program comes to hold a copy of what awk or sed does.
import { readFileSync } from "node:fs";
import { join } from "node:path";
import type { Node } from "typescript/ast";
import * as is from "typescript/ast/is";
import { type Signature, type Type, TypeFlags } from "typescript/async";
import { fileAt, isList, ownMembers, partsOf, PROGRAM, reading, RULES, shown, type Source, standsIn, type Tree, valuesOf } from "./program.ts";

const FOLDER = "core/text/";
/** The list, by its path from the tree's root. */
export const LIST = `${PROGRAM}${FOLDER}LIST.tsv`;
const TOOLS = /\b(?:awk|sed|grep|tr|jq|perl|printf|cut|sort|wc|cksum|shasum|bash|shell|tool)\b/i;

interface Listed {
  readonly helper: string;
  /** From the tree's root. */
  readonly file: string;
  readonly need: string;
}
function listed(root: string): readonly Listed[] {
  return readFileSync(join(root, LIST), "utf8").split("\n").filter((line) => line !== "" && !line.startsWith("#")).map((line) => {
    const [helper = "", file = "", need = "", ...more] = line.split("\t");
    if (need === "" || more.length > 0) throw new Error(`a line of the list has not three columns: ${line}`);
    return { helper, file: join(PROGRAM, FOLDER, file), need };
  });
}

/** The system folder works on paths, which are no texts of bionic's. */
const SYSTEM = "system/";

/** What holds one text or more as a list does, each by the first thing its type is told, and a map by both. */
const HOLDS = /^(?:(?:Readonly)?(?:Map|Set)|Promise|PromiseLike|\w*Itera(?:ble|tor)\w*|(?:Async)?Generator)$/;
/** An object that is described where it stands and nowhere named: more than one value put side by side, and no thing of bionic's. */
const isUnnamed = async (type: Type): Promise<boolean> => (await type.getAliasSymbol()) === undefined && (await type.getSymbol())?.name.startsWith("__") === true;

/**
 * Whether a type is text, or a list of it, or an object without a name that holds nothing else. A list of such objects is a table, whose
 * lines are things of bionic's. One of a few given words is no text but a choice, and a text with a type of its own, such as an id or a
 * wording, is what the one maker of that type gives.
 */
async function isText(tree: Tree, type: Type, met: ReadonlySet<number> = new Set()): Promise<boolean> {
  const { checker } = tree.project;
  const every = async (all: readonly Type[], beyond: ReadonlySet<number>): Promise<boolean> => all.length > 0 && (await Promise.all(all.map((each) => isText(tree, each, beyond)))).every(Boolean);
  const isOne = async (one: Type): Promise<boolean> => {
    // A list may hold lists of its own kind without end.
    if (met.has(one.id)) return false;
    const beyond = new Set([...met, one.id]);
    if (one.isTypeParameter()) return checker.getBaseConstraintOfType(one).then((bound) => bound !== undefined && isText(tree, bound, beyond));
    if (one.isTypeReference()) {
      const held = await checker.getTypeArguments(one);
      if ((await Promise.all(held.map(isUnnamed))).includes(true)) return false;
      if (await isList(tree.project, one)) return every(held, beyond);
      const name = (await one.getSymbol())?.name ?? "";
      return HOLDS.test(name) && every(name.endsWith("Map") ? held : held.slice(0, 1), beyond);
    }
    if (await isUnnamed(one)) {
      const members = await Promise.all((await one.getProperties()).map((member) => checker.getTypeOfSymbol(member)));
      const texts = await Promise.all(members.map((each) => isText(tree, each, beyond)));
      return texts.includes(true) && (await Promise.all(members.map(async (each, i) => texts[i] === true || isHow(tree, each)))).every(Boolean);
    }
    return (one.flags & (TypeFlags.String | TypeFlags.TemplateLiteral | TypeFlags.StringMapping)) !== 0;
  };
  const parts = await Promise.all((await partsOf(type)).map(isOne));
  return parts.length > 0 && parts.every(Boolean);
}
/** What tells a helper how to do it: a number, a yes or no, one of a few words, a pattern, a function that does a part of it, or an object without a name of these. */
async function isHow(tree: Tree, type: Type, met: ReadonlySet<number> = new Set()): Promise<boolean> {
  if (met.has(type.id)) return false;
  const beyond = new Set([...met, type.id]);
  const { checker } = tree.project;
  const each = await Promise.all((await partsOf(type)).map(async (one): Promise<boolean> => {
    if ((one.flags & (TypeFlags.NumberLike | TypeFlags.BooleanLike | TypeFlags.StringLiteral)) !== 0 || (await one.getSymbol())?.name === "RegExp") return true;
    const calls = await one.getCallSignatures();
    const asked = calls.length > 0 ? await Promise.all(calls.map(async (call) => [await call.getReturnType(), ...(await Promise.all((await call.getParameters()).map((taken) => checker.getTypeOfSymbol(taken))))]))
      : (await isUnnamed(one)) ? [await Promise.all((await one.getProperties()).map((member) => checker.getTypeOfSymbol(member)))] : null;
    return asked !== null && (await Promise.all(asked.flat().map(async (inner) => (await isText(tree, inner)) || isHow(tree, inner, beyond)))).every(Boolean);
  }));
  return each.every(Boolean);
}
/** Members are text too, in an object that is described where it is taken. */
type Kind = "text" | "members" | "how" | "other";
/** What kinds of values a function is handed, beside those that what made it was. */
async function takenBy(tree: Tree, signature: Signature, before: readonly Kind[]): Promise<readonly Kind[]> {
  const types = await Promise.all((await signature.getParameters()).map((one) => tree.project.checker.getTypeOfSymbol(one)));
  const kinds = await Promise.all(types.map(async (type): Promise<Kind> => ((await isText(tree, type)) ? ((await isUnnamed(type)) ? "members" : "text") : (await isHow(tree, type)) ? "how" : "other")));
  return [...new Set([...before, ...kinds])].sort();
}

/** Something that gives a value for what it was handed, by itself or by what made it. */
interface Giver {
  readonly taken: readonly Kind[];
  readonly given: Type;
  readonly declared: Node;
}
/**
 * The functions a value is, holds, makes or gives back, each where it is declared, as deep as the program's own objects go. What is handed
 * anything else than text and how decides about something of bionic's, and so does all that it gives back.
 */
async function giversIn(tree: Tree, type: Type, declared: Node, taken: readonly Kind[] = [], met = new Set<string>()): Promise<readonly Giver[]> {
  const key = `${type.id}:${taken.join()}`;
  if (met.has(key)) return [];
  met.add(key);
  const handed = async (all: readonly Signature[]): Promise<readonly Giver[]> => (await Promise.all(all.map(async (one) => ({ taken: await takenBy(tree, one, taken), given: await one.getReturnType(), declared })))).filter((one) => !one.taken.includes("other"));
  const calls = await handed(await type.getCallSignatures());
  const makes = await handed(await type.getConstructSignatures());
  const found: Giver[] = [...calls];
  for (const one of await ownMembers(type)) {
    const own = await tree.project.checker.getTypeOfSymbol(one);
    const at = (await one.declarations[0]?.resolve(tree.project)) ?? declared;
    // What an object keeps of what it was handed is no work on it. What it works out when it is asked is.
    if (is.isGetAccessorDeclaration(at)) found.push({ taken, given: own, declared: at });
    found.push(...(await giversIn(tree, own, at, taken, met)));
  }
  for (const one of [...calls, ...makes]) found.push(...(await giversIn(tree, one.given, declared, one.taken, met)));
  return found;
}

export const faults = (root: string): Promise<readonly string[]> => reading(root, async (tree) => {
  const list = listed(root);
  const named = (source: Source, name: string): string => `${name} in ${source.path}`;
  const all = (await Promise.all(tree.program.map(async (source) => (await valuesOf(tree.project, source)).map((given) => ({ source, given, name: named(source, given.name) }))))).flat();
  const names = list.map(({ helper, file }) => `${helper} in ${file}`);
  // A helper that is given out twice, or by another file than its own, is one helper, and stands where it is declared.
  const stray = new Set<string>();
  for (const { given } of all) {
    for (const one of await giversIn(tree, given.type, given.declared)) {
      const home = fileAt(tree, one.declared.getSourceFile().path);
      // What a rule decides is facts, whatever it is handed.
      if (home === undefined || standsIn(home, [FOLDER, SYSTEM]) || (home.path === RULES && is.isPropertySignatureDeclaration(one.declared)) || !(await isText(tree, one.given))) continue;
      // The facts of a message are such an object, and what the messages folder makes of them is its words.
      if (!one.taken.includes("text") && (standsIn(home, ["messages/"]) || !one.taken.includes("members"))) continue;
      stray.add(shown(home, one.declared, "a helper for text that is not on the list"));
    }
  }
  return [
    ...all.filter(({ source, name }) => standsIn(source, [FOLDER]) && !names.includes(name)).map(({ name }) => `${name}: stands in the folder and not in the list`),
    ...names.filter((one) => !all.some(({ name }) => name === one)).map((one) => `${one}: stands in the list and not in the program`),
    ...names.filter((one, i) => names.indexOf(one) !== i).map((one) => `${one}: stands in the list twice`),
    ...list.filter(({ need }) => TOOLS.test(need)).map(({ helper, file }) => `${helper} in ${file}: its need is what a tool does`),
    ...stray,
  ];
});
