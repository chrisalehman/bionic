// The frame: the types of the whole tree, the forms the compiler lets through and this program does not, the entry, and
// the guide's own examples. `bun run check` runs this file: it is what a change passes before it is handed in.
import "./preload.ts";
import { afterAll, describe, expect, test } from "bun:test";
import { spawnSync } from "node:child_process";
import { mkdirSync, mkdtempSync, readdirSync, readFileSync, realpathSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join, relative } from "node:path";
import { type Node, type SourceFile, SyntaxKind } from "typescript/ast";
import * as is from "typescript/ast/is";
import { API, type Project, type Type, TypeFlags } from "typescript/async";
import { atLeast, CRASH, exit, notFound, trap } from "../payload/ts/kit/codes.ts";
import { thisShell } from "../payload/ts/kit/out.ts";
import { enter } from "../payload/ts/main.ts";
import type { Door, Shell, Voice } from "../payload/ts/shapes.ts";

const ROOT = realpathSync(join(import.meta.dir, ".."));
const FRAME = join(ROOT, "payload/ts");
const made: string[] = [];
afterAll(() => {
  for (const path of made) rmSync(path, { recursive: true, force: true });
});

/** A folder with the shape of this repository, holding only the files given, under the settings of the real one. */
function plant(files: Readonly<Record<string, string>>, settings: Readonly<Record<string, boolean>> = {}): string {
  const root = realpathSync(mkdtempSync(join(tmpdir(), "frame-")));
  made.push(root);
  const config = {
    extends: join(FRAME, "tsconfig.json"),
    compilerOptions: { ...settings, typeRoots: [join(ROOT, "node_modules/@types")] },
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

// The names of the language a module may use. A name outside this list reaches the machine, so it stands in the kit.
const LANGUAGE = new Set([
  "Array", "BigInt", "Boolean", "Error", "Infinity", "JSON", "Map", "Math", "NaN", "Number", "Object", "Promise", "RegExp",
  "Set", "String", "undefined",
]);

async function forms(project: Project, path: string, file: SourceFile): Promise<string[]> {
  const faults: string[] = [];
  const say = (node: Node, why: string): void => {
    const start = node.getStart(file);
    faults.push(`${path}:${file.getLineAndCharacterOfPosition(start).line + 1}: ${why}: ${file.text.slice(start, node.end).split("\n")[0]}`);
  };
  const inFrame = path.startsWith("payload/ts/");
  const inKit = path.startsWith("payload/ts/kit/");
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
        if (!from.startsWith(".") && !(inKit && /^(node:|bun$|bun:)/.test(from))) say(node, "only the kit reaches the machine");
        if (from.startsWith(".") && !join(dirname(path), from).startsWith("payload/ts/")) say(node, "a module from outside the program's folder is not in the sum that names a build");
      }
      if (is.isCallExpression(node) && node.expression.kind === SyntaxKind.ImportKeyword) say(node, "an import made while running");
      if (is.isPropertyAccessExpression(node) && node.getText(file) === "Math.random") say(node, "only the kit reaches the machine");
      if (is.isIdentifier(node) && isValue(node)) names.push(node);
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
    if (outside && (inKit ? text === "globalThis" : !LANGUAGE.has(text))) say(node, inKit ? "a name is taken from where it is, not from the global object" : "only the kit reaches the machine");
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
    expect(files).toContain("payload/ts/main.ts");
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
    ["Node in a module", "import { readFileSync } from \"node:fs\";\nexport const a = (): string => String(readFileSync(\"b\"));", "only the kit"],
    ["the process in a module", "export const a = (): number => process.pid;", "only the kit"],
    ["the clock in a module", "export const a = (): number => Date.now();", "only the kit"],
    ["chance in a module", "export const a = (): number => Math.random();", "only the kit"],
    ["the console in a module", "export const a = (): void => { console.log(\"\"); };", "only the kit"],
    ["the global object in a module", "export const a = (): unknown => globalThis;", "only the kit"],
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

  test("the kit may reach what is built into Bun, and nothing else may", async () => {
    const { faults } = await read(plant({
      "payload/ts/kit/good.ts": "import { readFileSync } from \"node:fs\";\nexport const a = (): number => readFileSync(\"b\").length + process.pid;\n",
      "payload/ts/kit/bun.ts": "import { dlopen } from \"bun:ffi\";\nimport { file } from \"bun\";\nexport const a = (): readonly unknown[] => [Bun.version, dlopen, file(\"b\")];\n",
      "payload/ts/kit/bad.ts": "export const a = (): unknown => globalThis;\n",
      "payload/ts/kit/worse.ts": "import { API } from \"typescript/async\";\nexport const a = (): unknown => API;\n",
      "payload/ts/module.ts": "import { dlopen } from \"bun:ffi\";\nexport const a = (): unknown => dlopen;\nexport const b = (): string => Bun.version;\n",
      "payload/ts/kit/far.ts": "import { b } from \"../../../tests/b.ts\";\nexport const a = (): number => b;\n",
      "tests/b.ts": "export const b = 1;\n",
    }));
    expect(faults).toEqual([
      "payload/ts/kit/worse.ts:1: TS2307: Cannot find module 'typescript/async' or its corresponding type declarations.",
      "payload/ts/module.ts:1: only the kit reaches the machine: import { dlopen } from \"bun:ffi\";",
      "payload/ts/module.ts:3: only the kit reaches the machine: Bun",
      "payload/ts/kit/bad.ts:1: a name is taken from where it is, not from the global object: globalThis",
      "payload/ts/kit/far.ts:1: a module from outside the program's folder is not in the sum that names a build: import { b } from \"../../../tests/b.ts\";",
      "payload/ts/kit/worse.ts:1: only the kit reaches the machine: import { API } from \"typescript/async\";",
    ]);
  });
});

describe("SHAPES", () => {
  test("a function that returns its text can neither write nor call one that writes, and one that writes can do both", async () => {
    const head = `import type { Acts, Ends, Prints, Shell, StandIns, StatusOnly, TrapWork, Voice } from "${FRAME}/shapes.ts";
declare function speaks(st: Shell & Voice): Acts;
declare function returns(st: Shell): Prints;
type State = Shell & { standIns: StandIns<{ returns: typeof returns }> };
export type Used = Ends | TrapWork | State | StatusOnly;
`;
    const { faults } = await read(plant({
      "tests/good.ts": `${head}export function a(st: Shell & Voice): Acts { speaks(st); st.out(returns(st)); }\n`,
      "tests/writes.ts": `${head}export function a(st: Shell): Prints { st.out(""); return ""; }\n`,
      "tests/calls.ts": `${head}export function a(st: Shell): Prints { speaks(st); return ""; }\n`,
      "tests/status.ts": `${head}declare function f(): StatusOnly<0 | 75>;\nexport const a = (): boolean => f() === 2;\n`,
      "tests/hands.ts": `${head}type Refuse = (st: Shell, why: string) => Ends;\nexport function a(st: Shell, refuse: Refuse, v?: string): Prints { return v ?? refuse(st, "none"); }\n`,
      "tests/stands.ts": `${head}export function a(st: State): void { st.standIns = { ...st.standIns, returns: () => "kept" }; }\n`,
      "tests/stands_wrong.ts": `${head}export function a(st: State): void { st.standIns = { ...st.standIns, returns: () => 1 }; }\n`,
      "tests/stands_unknown.ts": `${head}export function a(st: State): void { st.standIns = { other: () => "kept" }; }\n`,
      "tests/trap.ts": `${head}export const a: TrapWork = (rc) => { const n: number = rc; void n; };\n`,
      "tests/trap_wrong.ts": `${head}export const a: TrapWork = (rc: string) => { void rc; };\n`,
      "tests/list.ts": `${head}export function a(list: Shell["loaded"]): void { list.add("b"); }\n`,
    }, { noUnusedLocals: false }));
    const of = (file: string): string[] => faults.filter((one) => one.startsWith(`tests/${file}.ts`)).flatMap((one) => /TS\d+/.exec(one)?.[0] ?? []);
    expect({ good: of("good"), writes: of("writes"), calls: of("calls"), status: of("status"), list: of("list") })
      .toEqual({ good: [], writes: ["TS2339"], calls: ["TS2345"], status: ["TS2367"], list: ["TS2339"] });
    expect({ hands: of("hands"), stands: of("stands"), wrong: of("stands_wrong"), unknown: of("stands_unknown"), trap: of("trap"), trap_wrong: of("trap_wrong") })
      .toEqual({ hands: [], stands: [], wrong: ["TS2322"], unknown: ["TS2353"], trap: [], trap_wrong: ["TS2322"] });
  });
});

// ---- the entry

interface Heard {
  readonly rc: number;
  readonly out: string;
  readonly err: string;
}
async function call(doors: Readonly<Record<string, Door<Shell>>>, ...words: string[]): Promise<Heard> {
  let out = "";
  let err = "";
  const st: Shell & Voice = { ...thisShell(), out: (text) => { out += text; }, err: (text) => { err += text; } };
  const rc = await enter(new Map(Object.entries(doors)), words, st);
  return { rc, out, err };
}
/** A door as a launcher under bash 3.2 starts it, with no argument. */
const start = (doors: Readonly<Record<string, Door<Shell>>>, name: string): Promise<Heard> => call(doors, name, name, "3.2", "7");

describe("ENTRY", () => {
  test("the first word chooses the module, the second is its $0, the third its bash, the fourth its parent, the rest its arguments as they came", async () => {
    const doors = {
      "hooks/a.sh": (_: Shell, self: string, args: readonly string[]) => `${JSON.stringify([self, args])}\n`,
      "hooks/b.sh": () => 1,
    };
    expect(await call(doors, "hooks/a.sh", "/x/a.sh", "3.2", "7", "", "two words", "-n", "é\n")).toEqual({ rc: 0, out: "[\"/x/a.sh\",[\"\",\"two words\",\"-n\",\"é\\n\"]]\n", err: "" });
    expect((await call(doors, "hooks/b.sh", "/x/b.sh", "3.2", "7")).rc).toBe(1);
  });

  test("the version of bash its launcher ran under is in the state, and a start that names none is refused", async () => {
    const doors: Record<string, Door<Shell>> = { a: (st) => `${st.bash.major} ${st.bash.minor}\n` };
    for (const [said, heard] of [["3.2", "3 2\n"], ["5.3", "5 3\n"], ["4.10", "4 10\n"]] as const) {
      expect(await call(doors, "a", "a", said, "7", "5.9")).toEqual({ rc: 0, out: heard, err: "" });
    }
    for (const said of [[], [""], ["5"], ["5.3.15"], ["five.3"], ["-c", "3.2"]]) {
      expect(await call(doors, "a", "a", ...said)).toEqual({ rc: CRASH, out: "", err: `bionic: 'a' was started with no version of bash but '${said[0] ?? ""}'\n` });
    }
    const asked = ([[3, 2], [4, 1], [4, 2], [4, 10], [5, 3]] as const).map(([major, minor]) => atLeast({ major, minor }, 4, 2));
    expect(asked).toEqual([false, false, true, true, true]);
  });

  test("the parent its launcher had is in the state, and a start that names none is refused", async () => {
    const doors: Record<string, Door<Shell>> = { a: (st, _, args) => `${st.ppid} ${args.length}\n` };
    expect(await call(doors, "a", "a", "3.2", "4321", "8")).toEqual({ rc: 0, out: "4321 1\n", err: "" });
    for (const said of [[], [""], ["-1"], ["12x", "7"], ["--root", "7"]]) {
      expect(await call(doors, "a", "a", "3.2", ...said)).toEqual({ rc: CRASH, out: "", err: `bionic: 'a' was started with no parent's number but '${said[0] ?? ""}'\n` });
    }
  });

  test("a call of a function nothing defines says what bash says and gives 127", async () => {
    const file = join(plant({}), "calls none.sh");
    writeFileSync(file, "\nf() {\n  nothing_defines_me a b\n}\nf\n");
    const shell = spawnSync("/bin/bash", [file], { encoding: "utf8" });
    const heard = await start({ a: (st) => notFound(st, file, 3, "nothing_defines_me") }, "a");
    expect(heard).toEqual({ rc: 127, out: "", err: `${file}: line 3: nothing_defines_me: command not found\n` });
    expect(heard).toEqual({ rc: shell.status ?? -1, out: shell.stdout, err: shell.stderr });
  });

  test("a name with no module ends as a crash does, and says so", async () => {
    for (const words of [["hooks/none.sh", "x"], [], ["constructor", "x"]]) {
      const heard = await call({ "hooks/a.sh": () => 0 }, ...words);
      expect(heard).toEqual({ rc: CRASH, out: "", err: `bionic: no script is named '${words[0] ?? ""}'\n` });
    }
  });

  test("each way a door answers becomes its exit code, and what it said is written", async () => {
    const deep = (): never => exit(75);
    const doors: Record<string, Door<Shell>> = {
      nothing: () => {},
      both: () => ({ out: "said\n", rc: 3 }),
      ends: (st) => { st.out("before\n"); deep(); },
      later: async (st) => { await Promise.resolve(); st.out("late\n"); return 4; },
      wide: () => 257,
    };
    const codes: Record<string, Heard> = {};
    for (const name of Object.keys(doors)) codes[name] = await start(doors, name);
    expect(codes).toEqual({
      nothing: { rc: 0, out: "", err: "" },
      both: { rc: 3, out: "said\n", err: "" },
      ends: { rc: 75, out: "before\n", err: "" },
      later: { rc: 4, out: "late\n", err: "" },
      wide: { rc: 1, out: "", err: "" },
    });
  });

  test("the EXIT trap runs once at every end, after the door, and may change the code", async () => {
    const doors: Record<string, Door<Shell>> = {
      returns: (st) => { trap(st, "EXIT", () => st.out("trap\n")); st.out("door\n"); return 2; },
      ends: (st) => { trap(st, "EXIT", () => st.out("trap\n")); return exit(5); },
      replaced: (st) => { trap(st, "EXIT", () => st.out("first\n")); trap(st, "EXIT", () => st.out("second\n")); },
      cleared: (st) => { trap(st, "EXIT", () => st.out("trap\n")); trap(st, "EXIT", undefined); },
      changes: (st) => { trap(st, "EXIT", () => exit(9)); return 2; },
      hears: (st) => { trap(st, "EXIT", (rc) => st.out(`trap ${rc}\n`)); return 2; },
      hears_end: (st) => { trap(st, "EXIT", async (rc) => { await Promise.resolve(); st.out(`trap ${rc}\n`); }); return exit(75); },
      passes: (st) => { trap(st, "EXIT", (rc) => exit(rc)); return exit(7); },
    };
    const heard: Record<string, string> = {};
    for (const name of Object.keys(doors)) {
      const one = await start(doors, name);
      heard[name] = `${one.rc} ${one.out}`;
    }
    expect(heard).toEqual({ returns: "2 door\ntrap\n", ends: "5 trap\n", replaced: "0 second\n", cleared: "0 ", changes: "9 ", hears: "2 trap 2\n", hears_end: "75 trap 75\n", passes: "7 " });
  });

  test("a fault of the program ends with the code no script uses, its trap run and its words on standard error", async () => {
    const heard = await start({ a: (st) => { trap(st, "EXIT", (rc) => st.out(`trap ${rc}\n`)); throw new Error("broken"); } }, "a");
    expect({ ...heard, err: heard.err.split("\n")[0] }).toEqual({ rc: CRASH, out: `trap ${CRASH}\n`, err: "bionic: broken" });
    const used = spawnSync("/usr/bin/grep", ["-rnE", `(exit|return) ${CRASH}([^0-9]|$)`, "hooks", "payload/scripts"], { cwd: ROOT });
    expect(used.status).toBe(1);
  });

  test("started as a program: the bytes, the streams and the code are the door's", () => {
    const main = join(plant({}), "main.ts");
    writeFileSync(main, `import { endProcess, thisShell } from "${FRAME}/kit/out.ts";
import { enter } from "${FRAME}/main.ts";
const doors = new Map([["a", (st, self, args) => { st.out("\\udcff\\u00e9" + args[0] + st.PWD); st.err(String(st.pid)); return 6; }]]);
endProcess(await enter(doors, process.argv.slice(2), thisShell()));
`);
    const run = spawnSync(process.execPath, [main, "a", "a", "3.2", "7", "-n"], { cwd: dirname(main), env: { PATH: "/usr/bin:/bin" } });
    expect(run.stdout.toString("latin1")).toBe(`\u00ff\u00c3\u00a9-n${dirname(main)}`);
    expect({ rc: run.status, pid: run.stderr.toString() }).toEqual({ rc: 6, pid: String(run.pid) });
    const real = spawnSync(process.execPath, [join(FRAME, "main.ts"), "none.sh", "none.sh"], { env: { PATH: "/usr/bin:/bin" } });
    expect({ rc: real.status, err: real.stderr.toString() }).toEqual({ rc: CRASH, err: "bionic: no script is named 'none.sh'\n" });
  });
});

// ---- the kit and the guide

function exported(folder: string): Map<string, string> {
  const found = new Map<string, string>();
  for (const name of readdirSync(folder)) {
    if (!name.endsWith(".ts")) continue;
    for (const one of readFileSync(join(folder, name), "utf8").matchAll(/^export (?:async )?(?:function|const|class|type|interface) (\w+)/gm)) {
      const said = one[1] ?? "";
      const other = found.get(said);
      if (other !== undefined && other !== name) throw new Error(`${said} is in ${other} and in ${name}: one name is one operation`);
      found.set(said, name);
    }
  }
  return found;
}

describe("GUIDE", () => {
  const guide = readFileSync(join(FRAME, "GUIDE.md"), "utf8");
  const kit = exported(join(FRAME, "kit"));

  test("every example in it passes the types of the whole tree against the kit as it is", async () => {
    const blocks = [...guide.matchAll(/(?:<!-- with: ([\s\S]*?) -->\n)?```ts\n([\s\S]*?)```/g)];
    expect(blocks.length).toBeGreaterThan(18);
    const from = new Map<string, string[]>();
    for (const [name, file] of [...kit, ...exported(FRAME)].filter(([, file]) => file !== "main.ts" && file !== "state.ts")) from.set(file, [...(from.get(file) ?? []), name]);
    const types = new Set([...readdirSync(join(FRAME, "kit")).map((name) => `kit/${name}`), "shapes.ts"]
      .flatMap((name) => [...readFileSync(join(FRAME, name), "utf8").matchAll(/^export (?:type|interface) (\w+)/gm)].map((one) => one[1])));
    const imports = [...from].map(([file, names]) => `import { ${names.map((name) => (types.has(name) ? `type ${name}` : name)).join(", ")} } from "${FRAME}/${file === "shapes.ts" ? file : `kit/${file}`}";`);
    const files: Record<string, string> = {};
    blocks.forEach(([, given = "", text = ""], i) => {
      files[`tests/example${i + 1}.ts`] = [...imports, `type State = Shell & { OBS_OK: number; OBS_ROW: string; LIST: readonly string[]; standIns: StandIns<{ facts_of: (st: State, plan: string) => PrintsStatus }> };`, given, text].join("\n");
    });
    expect((await read(plant(files, { noUnusedLocals: false }))).faults).toEqual([]);
  });

  test("it names every operation of the kit, so a writer who reads it knows what there is", () => {
    const named = new Set(guide.slice(guide.indexOf("## 5.")).match(/(?<=`)\w+(?=`)/g));
    const missing = [...kit].filter(([name]) => !named.has(name)).map(([name, file]) => `${file}: ${name}`);
    expect(missing).toEqual([]);
    // And back: the table names nothing the kit has lost. What stands in brackets there is the shell's word.
    const rows = guide.slice(guide.indexOf("## 5."), guide.indexOf("## 6.")).split("\n").filter((line) => line.startsWith("| `"));
    const said = rows.flatMap((line) => line.replace(/\([^)]*\)/g, "").split("|").slice(2).join("|").match(/(?<=`)\w+(?=`)/g) ?? []);
    expect(said.length).toBeGreaterThan(200);
    expect(said.filter((name) => !kit.has(name))).toEqual([]);
  });
});
