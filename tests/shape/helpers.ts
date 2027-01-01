// The helpers for text: each stands in the one folder of the core and on the list beside it, with the need of bionic it serves. A helper
// nobody listed is how a program comes to hold a copy of what awk or sed does.
import { readFileSync } from "node:fs";
import { join } from "node:path";
import type { Node } from "typescript/ast";
import { type Signature, type Type, TypeFlags } from "typescript/async";
import { isRuntimes, partsOf, PROGRAM, reading, shown, type Source, type Tree, valuesOf } from "./program.ts";

const FOLDER = `${PROGRAM}core/text/`;
const TOOLS = /\b(?:awk|sed|grep|tr|jq|perl|printf|cut|sort|wc|cksum|shasum|bash|shell|tool)\b/i;

interface Listed {
  readonly helper: string;
  /** From the tree's root. */
  readonly file: string;
  readonly need: string;
}
function listed(root: string): readonly Listed[] {
  return readFileSync(join(root, FOLDER, "LIST.tsv"), "utf8").split("\n").filter((line) => line !== "" && !line.startsWith("#")).map((line) => {
    const [helper = "", file = "", need = "", ...more] = line.split("\t");
    if (need === "" || more.length > 0) throw new Error(`a line of the list has not three columns: ${line}`);
    return { helper, file: join(FOLDER, file), need };
  });
}

/** The system folder works on paths, which are no texts of bionic's. */
const SYSTEM = `${PROGRAM}system/`;

/** What holds one text or more as a list does, each by the first thing its type is told. */
const HOLDS = /^(?:(?:Readonly)?Set|Promise|PromiseLike|\w*Itera(?:ble|tor)\w*|(?:Async)?Generator)$/;

/**
 * Whether a type is text, or a list of it. One of a few given words is no text but a choice, and a text with a type of its own, such as
 * an id or a wording, is what the one maker of that type gives.
 */
async function isText(tree: Tree, type: Type, met: ReadonlySet<number> = new Set()): Promise<boolean> {
  const { checker } = tree.project;
  const is = async (one: Type): Promise<boolean> => {
    // A list may hold lists of its own kind without end.
    if (met.has(one.id)) return false;
    const beyond = new Set([...met, one.id]);
    if (one.isTypeParameter()) return checker.getBaseConstraintOfType(one).then((bound) => bound !== undefined && isText(tree, bound, beyond));
    if (one.isTypeReference() && ((await checker.isArrayType(one)) || (await checker.isTupleType(one)))) {
      const held = await checker.getTypeArguments(one);
      return held.length > 0 && (await Promise.all(held.map((each) => isText(tree, each, beyond)))).every(Boolean);
    }
    if (one.isTypeReference() && HOLDS.test((await one.getSymbol())?.name ?? "")) {
      const [held] = await checker.getTypeArguments(one);
      return held !== undefined && isText(tree, held, beyond);
    }
    return (one.flags & (TypeFlags.String | TypeFlags.TemplateLiteral | TypeFlags.StringMapping)) !== 0;
  };
  const parts = await Promise.all((await partsOf(type)).map(is));
  return parts.length > 0 && parts.every(Boolean);
}
/** What tells a helper how to do it: a number, a yes or no, one of a few words, a pattern. */
async function isHow(type: Type): Promise<boolean> {
  const each = await Promise.all((await partsOf(type)).map(async (one) => (one.flags & (TypeFlags.NumberLike | TypeFlags.BooleanLike | TypeFlags.StringLiteral)) !== 0 || (await one.getSymbol())?.name === "RegExp"));
  return each.every(Boolean);
}
/** Whether a function takes text, with nothing beside it but how, and gives text: it does to a text what another program could. */
async function isForText(tree: Tree, signature: Signature): Promise<boolean> {
  const { checker } = tree.project;
  const taken = await Promise.all((await signature.getParameters()).map(async (one) => {
    const type = await checker.getTypeOfSymbol(one);
    return (await isText(tree, type)) ? "text" : (await isHow(type)) ? "how" : "other";
  }));
  return taken.includes("text") && !taken.includes("other") && (await isText(tree, await signature.getReturnType()));
}
/** The functions a value is, holds, makes or gives back, each where it is declared, as deep as the program's own objects go. */
async function functionsIn(tree: Tree, type: Type, declared: Node, met = new Set<number>()): Promise<readonly { readonly signature: Signature; readonly declared: Node }[]> {
  if (met.has(type.id) || !type.isObjectType()) return [];
  met.add(type.id);
  const own = (await type.getCallSignatures()).map((signature) => ({ signature, declared }));
  const given = await Promise.all([...own.map(({ signature }) => signature), ...(await type.getConstructSignatures())].map(async (one) => functionsIn(tree, await one.getReturnType(), declared, met)));
  const members = (await type.getProperties()).filter((one) => one.declarations.length > 0 && !one.declarations.some(({ path }) => isRuntimes(path)));
  const held = await Promise.all(members.map(async (one) => functionsIn(tree, await tree.project.checker.getTypeOfSymbol(one), (await one.declarations[0]?.resolve(tree.project)) ?? declared, met)));
  return [...own, ...given.flat(), ...held.flat()];
}

export const faults = (root: string): Promise<readonly string[]> => reading(root, async (tree) => {
  const list = listed(root);
  const named = (source: Source, name: string): string => `${name} in ${source.path}`;
  const all = (await Promise.all(tree.program.map(async (source) => (await valuesOf(tree.project, source)).map((given) => ({ source, given, name: named(source, given.name) }))))).flat();
  const names = list.map(({ helper, file }) => `${helper} in ${file}`);
  // A helper that is given out twice, or by another file than its own, is one helper, and stands where it is declared.
  const stray = new Set<string>();
  for (const { given, name } of all) {
    if (names.includes(name)) continue;
    for (const { signature, declared } of await functionsIn(tree, given.type, given.declared)) {
      const home = tree.program.find(({ file }) => file === declared.getSourceFile());
      if (home === undefined || home.path.startsWith(FOLDER) || home.path.startsWith(SYSTEM) || !(await isForText(tree, signature))) continue;
      stray.add(shown(home, declared, "a helper for text that is not on the list"));
    }
  }
  return [
    ...all.filter(({ source, name }) => source.path.startsWith(FOLDER) && !names.includes(name)).map(({ name }) => `${name}: stands in the folder and not in the list`),
    ...names.filter((one) => !all.some(({ name }) => name === one)).map((one) => `${one}: stands in the list and not in the program`),
    ...names.filter((one, i) => names.indexOf(one) !== i).map((one) => `${one}: stands in the list twice`),
    ...list.filter(({ need }) => TOOLS.test(need)).map(({ helper, file }) => `${helper} in ${file}: its need is what a tool does`),
    ...stray,
  ];
});
