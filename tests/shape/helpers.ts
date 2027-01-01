// The helpers for text: each stands in the one folder of the core and on the list beside it, with the need of bionic it serves. A helper
// nobody listed is how a program comes to hold a copy of what awk or sed does.
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { type Given, PROGRAM, reading, shown, type Source, type Tree, valuesOf } from "./program.ts";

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

/** Whether a function takes texts and nothing else and gives a text or a list of them: it does to a text what another program could. */
async function isForText({ project: { checker } }: Tree, { does }: Given): Promise<boolean> {
  if (does === null || does.parameters.length === 0) return false;
  const signature = await checker.getSignatureFromDeclaration(does);
  const types = await Promise.all([...does.parameters].map((one) => checker.getTypeAtLocation(one)));
  const names = await Promise.all([...types, await checker.getReturnTypeOfSignature(signature)].map((one) => checker.typeToString(one)));
  return names.every((name, i) => name === "string" || (i === names.length - 1 && /^(?:readonly )?string\[\]$/.test(name)));
}

export const faults = (root: string): Promise<readonly string[]> => reading(root, async (tree) => {
  const list = listed(root);
  const named = (source: Source, name: string): string => `${name} in ${source.path}`;
  const all = tree.program.flatMap((source) => valuesOf(source).map((given) => ({ source, given, name: named(source, given.name) })));
  const names = list.map(({ helper, file }) => `${helper} in ${file}`);
  const stray: string[] = [];
  for (const { source, given, name } of all) {
    if (!source.path.startsWith(FOLDER) && !source.path.startsWith(SYSTEM) && !names.includes(name) && (await isForText(tree, given))) stray.push(shown(source, given.node, "a helper for text that is not on the list"));
  }
  return [
    ...all.filter(({ source, name }) => source.path.startsWith(FOLDER) && !names.includes(name)).map(({ name }) => `${name}: stands in the folder and not in the list`),
    ...names.filter((one) => !all.some(({ name }) => name === one)).map((one) => `${one}: stands in the list and not in the program`),
    ...names.filter((one, i) => names.indexOf(one) !== i).map((one) => `${one}: stands in the list twice`),
    ...list.filter(({ need }) => TOOLS.test(need)).map(({ helper, file }) => `${helper} in ${file}: its need is what a tool does`),
    ...stray,
  ];
});
