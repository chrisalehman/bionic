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
import { CRASH, exit, trap } from "../payload/ts/kit/codes.ts";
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
        if (!from.startsWith(".") && !(inKit && from.startsWith("node:"))) say(node, "only the kit reaches the machine");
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
    if (outside && (inKit ? text === "Bun" || text === "globalThis" : !LANGUAGE.has(text))) say(node, inKit ? "Node has no such name" : "only the kit reaches the machine");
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
    const files: Record<string, string> = { "payload/ts/allowed.ts": allowed, "payload/ts/b.ts": "export const b = 1;\n" };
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

  test("the kit may reach Node and nothing that Node lacks", async () => {
    const { faults } = await read(plant({
      "payload/ts/kit/good.ts": "import { readFileSync } from \"node:fs\";\nexport const a = (): number => readFileSync(\"b\").length + process.pid;\n",
      "payload/ts/kit/bad.ts": "export const a = (): string => Bun.version;\n",
      "payload/ts/kit/worse.ts": "import { file } from \"bun\";\nexport const a = (): unknown => file(\"b\");\n",
    }));
    expect(faults).toEqual([
      "payload/ts/kit/bad.ts:1: Node has no such name: Bun",
      "payload/ts/kit/worse.ts:1: only the kit reaches the machine: import { file } from \"bun\";",
    ]);
  });
});

describe("SHAPES", () => {
  test("a function that returns its text can neither write nor call one that writes, and one that writes can do both", async () => {
    const head = `import type { Acts, Prints, Shell, StatusOnly, Voice } from "${FRAME}/shapes.ts";
declare function speaks(st: Shell & Voice): Acts;
declare function returns(st: Shell): Prints;
`;
    const { faults } = await read(plant({
      "tests/good.ts": `${head}export function a(st: Shell & Voice): Acts { speaks(st); st.out(returns(st)); }\n`,
      "tests/writes.ts": `${head}export function a(st: Shell): Prints { st.out(""); return ""; }\n`,
      "tests/calls.ts": `${head}export function a(st: Shell): Prints { speaks(st); return ""; }\n`,
      "tests/status.ts": `${head}declare function f(): StatusOnly<0 | 75>;\nexport const a = (): boolean => f() === 2;\n`,
      "tests/list.ts": `${head}export function a(list: Shell["loaded"]): void { list.add("b"); }\n`,
    }, { noUnusedLocals: false }));
    const of = (file: string): string[] => faults.filter((one) => one.startsWith(`tests/${file}.ts`)).flatMap((one) => /TS\d+/.exec(one)?.[0] ?? []);
    expect({ good: of("good"), writes: of("writes"), calls: of("calls"), status: of("status"), list: of("list") })
      .toEqual({ good: [], writes: ["TS2339"], calls: ["TS2345"], status: ["TS2367"], list: ["TS2339"] });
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

describe("ENTRY", () => {
  test("the first word chooses the module, the second is its $0, the rest are its arguments as they came", async () => {
    const doors = {
      "hooks/a.sh": (_: Shell, self: string, args: readonly string[]) => `${JSON.stringify([self, args])}\n`,
      "hooks/b.sh": () => 1,
    };
    expect(await call(doors, "hooks/a.sh", "/x/a.sh", "", "two words", "-n", "é\n")).toEqual({ rc: 0, out: "[\"/x/a.sh\",[\"\",\"two words\",\"-n\",\"é\\n\"]]\n", err: "" });
    expect((await call(doors, "hooks/b.sh", "/x/b.sh")).rc).toBe(1);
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
    for (const name of Object.keys(doors)) codes[name] = await call(doors, name, name);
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
    };
    const heard: Record<string, string> = {};
    for (const name of Object.keys(doors)) {
      const one = await call(doors, name, name);
      heard[name] = `${one.rc} ${one.out}`;
    }
    expect(heard).toEqual({ returns: "2 door\ntrap\n", ends: "5 trap\n", replaced: "0 second\n", cleared: "0 ", changes: "9 " });
  });

  test("a fault of the program ends with the code no script uses, its trap run and its words on standard error", async () => {
    const heard = await call({ a: (st) => { trap(st, "EXIT", () => st.out("trap\n")); throw new Error("broken"); } }, "a", "a");
    expect({ ...heard, err: heard.err.split("\n")[0] }).toEqual({ rc: CRASH, out: "trap\n", err: "bionic: broken" });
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
    const run = spawnSync(process.execPath, [main, "a", "a", "-n"], { cwd: dirname(main), env: { PATH: "/usr/bin:/bin" } });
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
    for (const [name, file] of [...kit, ...exported(FRAME)].filter(([, file]) => file !== "main.ts")) from.set(file, [...(from.get(file) ?? []), name]);
    const types = new Set([...readdirSync(join(FRAME, "kit")).map((name) => `kit/${name}`), "shapes.ts"]
      .flatMap((name) => [...readFileSync(join(FRAME, name), "utf8").matchAll(/^export (?:type|interface) (\w+)/gm)].map((one) => one[1])));
    const imports = [...from].map(([file, names]) => `import { ${names.map((name) => (types.has(name) ? `type ${name}` : name)).join(", ")} } from "${FRAME}/${file === "shapes.ts" ? file : `kit/${file}`}";`);
    const files: Record<string, string> = {};
    blocks.forEach(([, given = "", text = ""], i) => {
      files[`tests/example${i + 1}.ts`] = [...imports, `type State = Shell & { OBS_OK: number; OBS_ROW: string; LIST: readonly string[] };`, given, text].join("\n");
    });
    expect((await read(plant(files, { noUnusedLocals: false }))).faults).toEqual([]);
  });

  test("it names every operation of the kit, so a writer who reads it knows what there is", () => {
    const named = new Set(guide.slice(guide.indexOf("## 5.")).match(/(?<=`)\w+(?=`)/g));
    const missing = [...kit].filter(([name]) => !named.has(name)).map(([name, file]) => `${file}: ${name}`);
    expect(missing).toEqual([]);
  });
});
