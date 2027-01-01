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
  return all.toSorted();
}
export class Kept { readonly at: number; constructor(at: number) { this.at = at; } }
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
