// The frame: the types of the whole tree, and the forms the compiler lets through and this program does not.
import "./preload.ts";
import { describe, expect, test } from "bun:test";
import { mkdirSync, mkdtempSync, realpathSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join, relative } from "node:path";
import { type Node, type SourceFile, SyntaxKind } from "typescript/ast";
import * as is from "typescript/ast/is";
import { API, type Project, type Type, TypeFlags } from "typescript/async";

const ROOT = realpathSync(join(import.meta.dir, ".."));
const FRAME = join(ROOT, "payload/ts");

/** A folder with the shape of this repository, holding only the files given, under the settings of the real one. */
function plant(files: Readonly<Record<string, string>>): string {
  const root = realpathSync(mkdtempSync(join(tmpdir(), "frame-")));
  const config = {
    extends: join(FRAME, "tsconfig.json"),
    compilerOptions: { typeRoots: [join(ROOT, "node_modules/@types")] },
    include: ["**/*.ts", "../../tests/**/*.ts"],
  };
  for (const [path, text] of Object.entries({ ...files, "package.json": "{ \"type\": \"module\" }", "payload/ts/tsconfig.json": JSON.stringify(config) })) {
    mkdirSync(dirname(join(root, path)), { recursive: true });
    writeFileSync(join(root, path), text);
  }
  return root;
}

// ---- what the compiler says, and what it does not

interface Reading {
  readonly files: readonly string[];
  readonly faults: readonly string[];
}

async function read(root: string): Promise<Reading> {
  const api = new API({ cwd: root });
  try {
    const config = join(root, "payload/ts/tsconfig.json");
    const project = (await api.createSnapshot({ openProjects: [config] })).getConfiguredProject(config);
    if (project === undefined) return { files: [], faults: [`${config}: no project`] };
    const program = project.program;
    const faults: string[] = [];
    const said = [
      ...(await program.getConfigFileParsingDiagnostics()),
      ...(await program.getProgramDiagnostics()),
      ...(await program.getGlobalDiagnostics()),
      ...(await program.getSyntacticDiagnostics()),
      ...(await program.getSemanticDiagnostics()),
    ];
    for (const one of said) {
      const at = one.fileName === undefined ? "" : `${relative(root, one.fileName)}:${(one.startPosition?.line ?? 0) + 1}: `;
      faults.push(`${at}TS${one.code}: ${one.text}`);
    }
    const files: string[] = [];
    for (const name of await program.getSourceFileNames()) {
      const path = relative(root, name);
      if (path.startsWith("..") || path.includes("node_modules/") || path.endsWith(".d.ts")) continue;
      const file = await program.getSourceFile(name);
      if (file === undefined) continue;
      files.push(path);
      faults.push(...(await forms(project, path, file)));
    }
    return { files, faults };
  } finally {
    await api.close();
  }
}

const OUTSIDE = "only the system folder reaches the machine";
const BUNS = "only system/bun.ts names Bun";
/** The one file elsewhere that imports a module of the runtime, and that module: a digest is worked out from a text alone. */
const DIGEST = { file: "payload/ts/core/text/digest.ts", from: "node:crypto" };
/** The one file that loads the rest of the program while it runs, inside the catch that says what did not load. */
const ENTRY = "payload/ts/main.ts";
/** The one file elsewhere that names the process, and of it only the two streams Claude Code talks on. */
const STREAMS = { file: "payload/ts/claude-code/serve.ts", names: ["process.stdin", "process.stdout"] };
// The names of the language a module may use. A name outside this list reaches the machine, so it stands in
// the system folder, where one file alone names what only Bun has. Two are no part of the language itself and reach nothing
// outside their argument: TextDecoder turns bytes into text, and AbortController tells that an answer is no longer wanted.
const LANGUAGE = new Set([
  "AbortController", "Array", "BigInt", "Boolean", "Error", "Infinity", "JSON", "Map", "Math", "NaN", "Number", "Object",
  "Promise", "RegExp", "Set", "String", "TextDecoder", "undefined",
]);

async function forms(project: Project, path: string, file: SourceFile): Promise<string[]> {
  const faults: string[] = [];
  const say = (node: Node, why: string): void => {
    const start = node.getStart(file);
    faults.push(`${path}:${file.getLineAndCharacterOfPosition(start).line + 1}: ${why}: ${file.text.slice(start, node.end).split("\n")[0]}`);
  };
  const inFrame = path.startsWith("payload/ts/");
  const reaches = path.startsWith("payload/ts/system/");
  const bunless = reaches && path !== "payload/ts/system/bun.ts";
  const typed: [Node, (type: Type) => string | undefined | Promise<string | undefined>][] = [];
  const names: Node[] = [];

  const visit = (node: Node): void => {
    if (node.kind === SyntaxKind.AnyKeyword) say(node, "an untyped value");
    if (is.isNonNullExpression(node)) say(node, "`!` overrides the compiler");
    if ((is.isVariableDeclaration(node) || is.isPropertyDeclaration(node)) && holdsBang(node)) say(node, "`!` overrides the compiler");
    if (is.isTypeAssertion(node)) say(node, "an assertion overrides the compiler");
    if (is.isAsExpression(node) && !isConst(node.type) && !isParse(node.expression)) say(node, "an assertion overrides the compiler");
    if (is.isVariableDeclaration(node) || is.isParameterDeclaration(node) || is.isCallExpression(node)) {
      const value = is.isCallExpression(node) ? node : node.name;
      if (!(isParse(node) && is.isAsExpression(node.parent))) typed.push([value, (type) => ((type.flags & TypeFlags.Any) !== 0 ? "an untyped value" : undefined)]);
    }
    for (const asked of questions(node)) typed.push([asked, async (type) => ((await isNumber(type)) ? "a status or a number is asked as if it were true or false" : undefined)]);
    if (is.isExpressionStatement(node)) typed.push([node.expression, async (type) => ((await type.getSymbol())?.name === "Promise" ? "a promise nobody awaits" : undefined)]);
    if (inFrame) {
      if (is.isImportDeclaration(node) || is.isExportDeclaration(node)) {
        const from = node.moduleSpecifier !== undefined && is.isStringLiteral(node.moduleSpecifier) ? node.moduleSpecifier.text : "./";
        if (!from.startsWith(".") && !(reaches && /^(node:|bun$|bun:)/.test(from)) && !(path === DIGEST.file && from === DIGEST.from)) say(node, OUTSIDE);
        if (bunless && /^bun(:|$)/.test(from)) say(node, BUNS);
        if (from.startsWith(".") && !join(dirname(path), from).startsWith("payload/ts/")) say(node, "a module from outside the program's folder does not ship with it");
      }
      if (path !== ENTRY && is.isCallExpression(node) && node.expression.kind === SyntaxKind.ImportKeyword) say(node, "an import made while running");
      if (is.isPropertyAccessExpression(node) && node.getText(file) === "Math.random") say(node, OUTSIDE);
      if (is.isIdentifier(node) && isValue(node) && !(path === STREAMS.file && STREAMS.names.includes(node.parent.getText(file)))) names.push(node);
    }
    node.forEachChild(visit);
  };
  visit(file);

  const types = typed.length === 0 ? [] : await project.checker.getTypeAtLocation(typed.map(([node]) => node));
  for (const [i, [node, judge]] of typed.entries()) {
    const type = types[i];
    const why = type === undefined ? undefined : await judge(type);
    if (why !== undefined) say(node, why);
  }
  const symbols = names.length === 0 ? [] : await project.checker.getSymbolAtLocation(names);
  names.forEach((node, i) => {
    const text = node.getText(file);
    const outside = text === "globalThis" || symbols[i]?.declarations.some((one) => one.path.includes("/node_modules/") || one.path.includes("bundled:")) === true;
    if (outside && (reaches ? text === "globalThis" : !LANGUAGE.has(text))) say(node, reaches ? "a name is taken from where it is, not from the global object" : OUTSIDE);
    if (outside && bunless && text === "Bun") say(node, BUNS);
  });
  file.text.split("\n").forEach((line, i) => {
    if (/^\s*(\/\/|\/?\*+)\s*@ts-/.test(line)) faults.push(`${path}:${i + 1}: a comment turns the compiler off: ${line.trim()}`);
  });
  return faults;
}

function holdsBang(node: Node): boolean {
  let found = false;
  node.forEachChild((child) => {
    if (child.kind === SyntaxKind.ExclamationToken) found = true;
  });
  return found;
}
function isConst(type: Node): boolean {
  return is.isTypeReferenceNode(type) && is.isIdentifier(type.typeName) && type.typeName.text === "const";
}
function isParse(node: Node): boolean {
  return is.isCallExpression(node) && is.isPropertyAccessExpression(node.expression) && node.expression.name.text === "parse"
    && is.isIdentifier(node.expression.expression) && node.expression.expression.text === "JSON";
}
/** The expressions JavaScript turns into true or false here. */
function questions(node: Node): Node[] {
  if (is.isIfStatement(node) || is.isWhileStatement(node) || is.isDoStatement(node)) return [node.expression];
  if (is.isForStatement(node)) return node.condition === undefined ? [] : [node.condition];
  if (is.isConditionalExpression(node)) return [node.condition];
  if (is.isPrefixUnaryExpression(node) && node.operator === SyntaxKind.ExclamationToken) return [node.operand];
  if (is.isBinaryExpression(node)) {
    const sign = node.operatorToken.kind;
    if (sign === SyntaxKind.AmpersandAmpersandToken || sign === SyntaxKind.BarBarToken) return [node.left];
  }
  return [];
}
async function isNumber(type: Type): Promise<boolean> {
  if ((type.flags & TypeFlags.NumberLike) !== 0) return true;
  if (type.isUnionType()) for (const one of await type.getTypes()) if (await isNumber(one)) return true;
  return false;
}
/** A name that stands for a value, and is not the name of a member, a key or a thing declared here. */
function isValue(node: Node): boolean {
  const up = node.parent;
  if (is.isTypeNode(up) || is.isExpressionWithTypeArguments(up)) return false;
  if (is.isPropertyAccessExpression(up)) return up.expression === node;
  if (is.isPropertyAssignment(up)) return up.initializer === node;
  return !(is.isImportSpecifier(up) || is.isPropertySignatureDeclaration(up) || is.isPropertyDeclaration(up) || is.isMethodDeclaration(up));
}

describe("TYPES", () => {
  test("the whole tree passes the compiler and holds none of the refused forms", async () => {
    const { files, faults } = await read(ROOT);
    expect(files).toContain("payload/ts/core/result.ts");
    expect(files).toContain("tests/frame.test.ts");
    expect(faults).toEqual([]);
  });

  // One planted case each, beside text that is allowed, so a reader that refuses everything fails too.
  const refused: readonly (readonly [string, string, string])[] = [
    ["possibly undefined", "export const a = (v: readonly string[]): string => v[0];", "TS2322"],
    ["an enum", "export enum A { B }", "TS1294"],
    ["a namespace", "export namespace A { export const b = 1; }", "TS1294"],
    ["a parameter property", "export class A { constructor(readonly b: string) {} }", "TS1294"],
    ["a missing return", "export function a(b: boolean): string | undefined { if (b) return \"\"; }", "TS7030"],
    ["a written any", "export const a = (v: any): string => String(v);", "an untyped value"],
    ["any from a parse", "export const a = (v: string): string => JSON.parse(v).b;", "an untyped value"],
    ["a non-null mark", "export const a = (v: readonly string[]): string => v[0]!;", "`!` overrides"],
    ["a promised value", "let a!: string;\nexport const b = (): string => a;", "`!` overrides"],
    ["an assertion", "export const a = (v: string): \"b\" => v as \"b\";", "an assertion overrides"],
    ["an assertion over two lines", "export const a = (v: string): \"b\" => v as\n  \"b\";", "an assertion overrides"],
    ["an assertion in angle brackets", "export const a = (v: string): \"b\" => <\"b\">v;", "an assertion overrides"],
    ["a silenced line", "// @ts-expect-error the next line is wrong\nexport const a: string = 1;", "turns the compiler off"],
    ["a status asked in an if", "declare function f(): 0 | 1;\nexport const a = (): string => { if (f()) return \"b\"; return \"\"; };", "as if it were true"],
    ["a status turned round", "declare function f(): 0 | 1;\nexport const a = (): boolean => !f();", "as if it were true"],
    ["a status before &&", "declare function f(): number;\nexport const a = (): string | number => f() && \"b\";", "as if it were true"],
    ["a promise left alone", "declare function f(): Promise<void>;\nexport function a(): void { f(); }", "nobody awaits"],
    ["Node in a module", "import { readFileSync } from \"node:fs\";\nexport const a = (): string => String(readFileSync(\"b\"));", "only the system folder"],
    ["the process in a module", "export const a = (): number => process.pid;", "only the system folder"],
    ["the clock in a module", "export const a = (): number => Date.now();", "only the system folder"],
    ["chance in a module", "export const a = (): number => Math.random();", "only the system folder"],
    ["the console in a module", "export const a = (): void => { console.log(\"\"); };", "only the system folder"],
    ["the global object in a module", "export const a = (): unknown => globalThis;", "only the system folder"],
    ["a stream of text in a module", "export const a = (): unknown => new TextDecoderStream();", "only the system folder"],
    ["a signal that waits for the clock in a module", "export const a = (): unknown => AbortSignal.timeout(5);", "only the system folder"],
    ["a module from outside the program", "import { far } from \"../far.ts\";\nexport const a = (): string => far;", "outside the program's folder"],
    ["a module passed on from outside the program", "export { far } from \"../../payload/far.ts\";", "outside the program's folder"],
    ["an import while running", "export const a = (): Promise<unknown> => import(\"./b.ts\");", "while running"],
  ];
  const allowed = `export interface Kept { readonly at: string; process: string }
export const kept = ["a", "b"] as const;
export const parsed = (text: string): Kept => JSON.parse(text) as Kept;
export const word = (v: string): string => v || "none";
export const known = (k: Kept): string => (k.process === "" ? "Date" : k.process.slice(1));
export const most = (n: number): number => (n > 1 && Number.isInteger(n) ? Math.max(n, 2) : 0);
export const decoded = (bytes: Uint8Array): string => new TextDecoder("utf-8", { fatal: true }).decode(bytes);
export const ended = (): boolean => { const one = new AbortController(); one.abort(); return one.signal.aborted; };
export async function waits(run: () => Promise<number>): Promise<boolean> { await run(); return (await run()) === 0; }
`;
  test("each refused form is found, and only it", async () => {
    const files: Record<string, string> = { "payload/ts/allowed.ts": allowed, "payload/ts/b.ts": "export const b = 1;\n", "payload/far.ts": "export const far = \"\";\n" };
    refused.forEach(([, text], i) => {
      files[`payload/ts/case${i}.ts`] = `${text}\n`;
    });
    const { faults } = await read(plant(files));
    refused.forEach(([name, , why], i) => {
      const mine = faults.filter((one) => one.startsWith(`payload/ts/case${i}.ts:`));
      expect({ name, found: mine.some((one) => one.includes(why)) }).toEqual({ name, found: true });
    });
    expect(faults.filter((one) => !one.startsWith("payload/ts/case"))).toEqual([]);
  });

  test("the system folder may reach the machine, one file of it may name Bun, and nothing else may", async () => {
    const { faults } = await read(plant({
      "payload/ts/system/worse.ts": "import { API } from \"typescript/async\";\nexport const a = (): unknown => API;\n",
      "payload/ts/module.ts": "import { dlopen } from \"bun:ffi\";\nexport const a = (): unknown => dlopen;\nexport const b = (): string => Bun.version;\n",
      "payload/ts/core/text/digest.ts": "import { createHash } from \"node:crypto\";\nexport const a = (text: string): string => createHash(\"sha256\").update(text).digest(\"hex\");\n",
      "payload/ts/core/text/other.ts": "import { createHash } from \"node:crypto\";\nexport const a = (): unknown => createHash;\n",
      "payload/ts/system/good.ts": "import { readFileSync } from \"node:fs\";\nexport const a = (): number => readFileSync(\"b\").length + process.pid;\n",
      "payload/ts/system/bun.ts": "import { dlopen } from \"bun:ffi\";\nimport { file } from \"bun\";\nexport const a = (): readonly unknown[] => [Bun.version, dlopen, file(\"b\")];\n",
      "payload/ts/system/bad.ts": "import { dlopen } from \"bun:ffi\";\nimport { file } from \"bun\";\nexport const a = (): readonly unknown[] => [Bun.version, dlopen, file(\"b\"), globalThis];\n",
      "payload/ts/system/far.ts": "import { b } from \"../../../tests/b.ts\";\nexport const a = (): number => b;\n",
      "tests/b.ts": "export const b = 1;\n",
    }));
    expect(faults).toEqual([
      "payload/ts/system/worse.ts:1: TS2307: Cannot find module 'typescript/async' or its corresponding type declarations.",
      "payload/ts/module.ts:1: only the system folder reaches the machine: import { dlopen } from \"bun:ffi\";",
      "payload/ts/module.ts:3: only the system folder reaches the machine: Bun",
      "payload/ts/core/text/other.ts:1: only the system folder reaches the machine: import { createHash } from \"node:crypto\";",
      "payload/ts/system/bad.ts:1: only system/bun.ts names Bun: import { dlopen } from \"bun:ffi\";",
      "payload/ts/system/bad.ts:2: only system/bun.ts names Bun: import { file } from \"bun\";",
      "payload/ts/system/bad.ts:3: only system/bun.ts names Bun: Bun",
      "payload/ts/system/bad.ts:3: a name is taken from where it is, not from the global object: globalThis",
      "payload/ts/system/far.ts:1: a module from outside the program's folder does not ship with it: import { b } from \"../../../tests/b.ts\";",
      "payload/ts/system/worse.ts:1: only the system folder reaches the machine: import { API } from \"typescript/async\";",
    ]);
  });

  test("the entry alone imports while running, and one file alone names the two streams and no more of the process", async () => {
    const loads = "export const a = (): Promise<unknown> => import(\"./b.ts\");\n";
    const streams = "export const a = (): readonly unknown[] => [process.stdin, process.stdout];\n";
    const { faults } = await read(plant({
      "payload/ts/b.ts": "export const b = 1;\n", "payload/ts/main.ts": loads, "payload/ts/other.ts": loads, "payload/ts/claude-code/b.ts": "export const b = 1;\n",
      "payload/ts/claude-code/main.ts": loads, "payload/ts/claude-code/serve.ts": `${streams}export const c = (): unknown => process.stderr;\nexport const d = (): unknown => process;\n`,
      "payload/ts/claude-code/other.ts": streams,
    }));
    expect([...faults].sort()).toEqual([
      "payload/ts/claude-code/main.ts:1: an import made while running: import(\"./b.ts\")",
      "payload/ts/claude-code/other.ts:1: only the system folder reaches the machine: process",
      "payload/ts/claude-code/other.ts:1: only the system folder reaches the machine: process",
      "payload/ts/claude-code/serve.ts:2: only the system folder reaches the machine: process",
      "payload/ts/claude-code/serve.ts:3: only the system folder reaches the machine: process",
      "payload/ts/other.ts:1: an import made while running: import(\"./b.ts\")",
    ]);
  });
});
