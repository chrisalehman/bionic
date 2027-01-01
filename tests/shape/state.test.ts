// § STATE: no part keeps a value from one call to the next, or hands one on by writing into an object.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { ROOT } from "../../tools/ts/sandbox.ts";
import { plant } from "./program.ts";
import { faults } from "./state.ts";

describe("STATE", () => {
  test("no module keeps a value at its top, and no function writes into what it was handed", async () => {
    expect(await faults(ROOT)).toEqual([]);
  });

  const TOP = "a value kept at the module's top";
  const HANDED = "a write into an object that was handed over";
  const refused: readonly (readonly [name: string, text: string, why: string])[] = [
    ["a name given a new value", "let a = 0;\nexport const b = (): void => { a = 1; };", TOP],
    ["a count", "let a = 0;\nexport function b(): number { return a++; }", TOP],
    ["a count taken first", "let a = 0;\nexport function b(): number { return --a; }", TOP],
    ["a name given a value where it has none", "let a: number | null = null;\nexport const b = (): number => (a ??= 1);", TOP],
    ["a name in a pattern", "let a = 0;\nexport function b(all: readonly number[]): void { [, a = 2] = all; }", TOP],
    ["a name in a pattern of members", "let a = 0;\nexport function b(all: { readonly c: number }): void { ({ c: a } = all); }", TOP],
    ["a name in a pattern of members by their own names", "let a = 0;\nexport function b(all: { readonly a: number }): void { ({ a } = all); }", TOP],
    ["a map at the top", "const a = new Map<string, number>();\nexport const b = (c: string): number => { a.set(c, 1); return 1; };", TOP],
    ["a list in a map at the top", "const a = new Map<string, string[]>();\nexport const b = (c: string): void => { a.get(c)?.push(c); };", TOP],
    ["a member of an object at the top", "const a = { c: 0 };\nexport const b = (): void => { a.c = 1; };", TOP],
    ["a member taken away", "const a: { c?: number } = {};\nexport const b = (): void => { delete a.c; };", TOP],
    ["an object at the top, by the language's own call", "const a = {};\nexport const b = (): void => { Object.assign(a, { c: 1 }); };", TOP],
    ["a value of another module", 'import { kept } from "./kept.ts";\nexport const b = (): void => { kept.length = 0; };', "a write into another module's value"],
    ["a member of what was handed over", "export function b(all: { c: number }): void { all.c = 1; }", HANDED],
    ["a part of what was handed over", 'export function b({ list }: { readonly list: string[] }): void { list.push(""); }', HANDED],
    ["a list sorted where it stands", "export const b = (all: string[]): string[] => all.sort();", HANDED],
    ["what was handed over, by a second name", "export function b(all: ReadonlyMap<string, string[]>): void { const own = all.get(\"c\") ?? []; own.push(\"d\"); }", HANDED],
    ["each part of what was handed over", "export function b(all: readonly { c: number }[]): void { for (const one of all) one.c = 1; }", HANDED],
    ["a member of its own object", "export class A { private c = 0; next(): number { this.c += 1; return this.c; } }", HANDED],
    ["a list at the top, by a name in brackets", "const a: string[] = [];\nexport const b = (c: string): void => { a[\"push\"](c); };", TOP],
    ["a list at the top, by a borrowed function", "const a: string[] = [];\nexport const b = (c: string): void => { Array.prototype.push.call(a, c); };", TOP],
    ["a list at the top, by its own function lent to itself", "const a: string[] = [];\nexport const b = (c: readonly string[]): void => { a.push.apply(a, [...c]); };", TOP],
    ["a list at the top, by a function taken out of it", "const a: string[] = [];\nexport const b = (c: string): number => { const { push } = a; return push.call(a, c); };", TOP],
    ["an object at the top, by the language's own call in brackets", "const a = {};\nexport const b = (): void => { Object[\"assign\"](a, { c: 1 }); };", TOP],
    ["an object at the top, by the language's other call", "const a = {};\nexport const b = (): void => { Reflect.set(a, \"c\", 1); };", TOP],
    ["a row of numbers at the top", "const a = new Uint8Array(2);\nexport const b = (): void => { a.fill(1); };", TOP],
    ["a date at the top", "const a = new Date(0);\nexport const b = (): void => { a.setTime(1); };", TOP],
    ["a name given each value of a loop", "let a = 0;\nexport function b(all: readonly number[]): void { for (a of all) continue; }", TOP],
    ["a pattern that goes on from where it was", "const a = /b/g;\nexport const c = (text: string): boolean => a.test(text);", TOP],
    ["such a pattern made by its name", "const a = new RegExp(\"b\", \"y\");\nexport const c = (text: string): unknown => a.exec(text);", TOP],
    ["an object at the top, by a name it is given later", "const a = { c: 0 };\nexport function b(): void { let own = { c: 1 }; own = a; own.c = 2; }", TOP],
    ["an object at the top, by a choice", "const a = { c: 0 };\nexport function b(at: boolean): void { const own = at ? a : { c: 1 }; own.c = 2; }", TOP],
    ["an object at the top, in a list of the function's own", "const a = { c: 0 };\nexport function b(): void { for (const own of [a]) own.c = 2; }", TOP],
    ["a part of a list at the top, out of a copy", "const a = [{ c: 0 }];\nexport function b(): void { for (const own of [...a]) own.c = 2; }", TOP],
    ["a part of an object at the top, out of its values", "const a = { d: { c: 0 } };\nexport function b(): void { for (const own of Object.values(a)) own.c = 2; }", TOP],
    ["a part of what was handed over, as it was found", "export function b(all: readonly { c: number }[]): void { const own = all.find(({ c }) => c > 0); if (own !== undefined) own.c = 2; }", HANDED],
    ["a part of a copy of what was handed over", "export function b(all: readonly { c: number }[]): void { const own = all.filter(({ c }) => c > 0); for (const one of own) one.c = 2; }", HANDED],
    ["what was handed over, by the language's own call", "export const b = <T extends object>(all: T): T => Object.freeze(all);", HANDED],
    ["a function with a memory, kept at the top", "const made = (): (() => number) => { let a = 0; return () => { a += 1; return a; }; };\nexport const b = made();", TOP],
    ["a function with a memory, made where it stands", "export const b = ((): (() => number) => { let a = 0; return () => { a += 1; return a; }; })();", TOP],
    ["an object with a memory, kept at the top", "function made(): { readonly next: () => number } { const all: number[] = []; return { next: () => all.push(1) }; }\nexport const b = made();", TOP],
    ["a list of functions with a memory, kept at the top", "const made = (): readonly (() => number)[] => { let a = 0; return [() => { a += 1; return a; }]; };\nexport const b = made();", TOP],
    ["a value a class keeps for all its objects", "export class A { static at = 0; static next(): number { return A.at++; } }", TOP],
    ["a value changed as each object is made", "let a = 0;\nexport class A { readonly at = ++a; }", TOP],
    ["an object that changes itself in a function it makes", "export class A { c = 0; readonly next: () => void; constructor() { this.next = () => { this.c += 1; }; } }", HANDED],
    ["the runtime's own, by the language's call", "export const b = (): void => { Object.assign(process.env, { A: \"1\" }); };", "a write into an object of the runtime's"],
    ["the runtime's own", 'export const b = (): void => { process.env["A"] = "1"; };', "a write into an object of the runtime's"],
  ];
  const allowed = `export const kept: string[] = [];
const ORDER = new Map<string, number>();
for (const [at, name] of ["a", "b"].entries()) ORDER.set(name, at);
let built = 0;
built += ORDER.size;
export const size = built;
export function counted(names: readonly string[], from: number): readonly number[] {
  const all: number[] = [];
  let at = from;
  for (const name of names) { at += 1; all.push(at + (ORDER.get(name) ?? 0)); }
  from += 1;
  const told: { last: number | null } = { last: null };
  names.forEach(() => { told.last = at; });
  const byName = new Map<string, number[]>();
  for (const name of names) { const own = byName.get(name) ?? []; own.push(at); byName.set(name, own); }
  const copy = [...names];
  copy.sort();
  const rows = names.map((name) => ({ name, at: 0 }));
  for (const row of rows) row.at = 1;
  let later: string[] = [];
  later = [...copy];
  later.push("c");
  const once = /a/g;
  while (once.test(names.join(""))) at += 1;
  const words = /a/;
  const next = (): number => (at += words.test("a") ? 1 : 0);
  next();
  return all.toSorted();
}
export class Kept { readonly at: number; constructor(at: number) { this.at = at; } }
const PATTERN = /a/;
export const has = (text: string): boolean => PATTERN.test(text);
const twice = (all: readonly number[]): readonly number[] => { const own: number[] = []; all.forEach((one) => { own.push(one * 2); }); return own; };
export const TWO = twice([1]);
export const opened = (door: { readonly set: (value: string) => void }): void => door.set("open");
`;
  test("each way to keep a value or to hand one on is found, and only it", async () => {
    const cases = refused.map(([name, text, why], i) => ({ name, path: `payload/ts/case${i}.ts`, text, why }));
    const found = await faults(plant({ "payload/ts/kept.ts": allowed, ...Object.fromEntries(cases.map(({ path, text }) => [path, `${text}\n`])) }));
    const whyOf = (path: string): readonly (string | undefined)[] => found.filter((one) => one.startsWith(`${path}:`)).map((one) => one.split(": ")[1]);
    expect(cases.map(({ name, path }) => ({ name, why: whyOf(path) }))).toEqual(cases.map(({ name, why }) => ({ name, why: [why] })));
    expect(found.filter((one) => !one.startsWith("payload/ts/case"))).toEqual([]);
  });
});
