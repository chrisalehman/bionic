// § STATE: no part keeps a value from one call to the next, or hands one on by writing into an object.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { ROOT } from "../../tools/ts/sandbox.ts";
import { plant } from "./program.ts";
import { faults } from "./state.ts";

describe("STATE", () => {
  test("no module keeps a value at its top, and no function writes into what it was handed", async () => {
    expect(await faults(ROOT)).toEqual([]);
  }, 60_000);

  const TOP = "a value kept at the module's top";
  const HANDED = "a write into an object that was handed over";
  const ELSEWHERE = "a write into another module's value";
  const RUNTIME = "a write into an object of the runtime's";
  const refused: (readonly [name: string, text: string, why: string])[] = [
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
    ["a value of another module", 'import { kept } from "./kept.ts";\nexport const b = (): void => { kept.length = 0; };', ELSEWHERE],
    ["a member of what was handed over", "export function b(all: { c: number }): void { all.c = 1; }", HANDED],
    ["a part of what was handed over", 'export function b({ list }: { readonly list: string[] }): void { list.push(""); }', HANDED],
    ["a list sorted where it stands", "export const b = (all: string[]): string[] => all.sort();", HANDED],
    ["what was handed over, by a second name", "export function b(all: ReadonlyMap<string, string[]>): void { const own = all.get(\"c\") ?? []; own.push(\"d\"); }", HANDED],
    ["each part of what was handed over", "export function b(all: readonly { c: number }[]): void { for (const one of all) one.c = 1; }", HANDED],
    ["a member of its own object", "export class A { private c = 0; next(): number { this.c += 1; return this.c; } }", HANDED],
    ["a list at the top, by a name in brackets", "const a: string[] = [];\nexport const b = (c: string): void => { a[\"push\"](c); };", TOP],
    ["a list at the top, by a borrowed function", "const a: string[] = [];\nexport const b = (c: string): void => { Array.prototype.push.call(a, c); };", TOP],
    ["a list at the top, by its own function lent to itself", "const a: string[] = [];\nexport const b = (c: readonly string[]): void => { a.push.apply(a, [...c]); };", TOP],
    ["a list at the top, by the function of another list", "const a: string[] = [];\nexport const b = (c: string): void => { [\"\"].push.call(a, c); };", TOP],
    ["an object at the top, by the language's own call lent", "const a = {};\nexport const b = (): void => { Object.assign.apply(null, [a, { c: 1 }]); };", TOP],
    ["an object at the top, in a row of what a call is handed", "const a = {};\nexport const b = (): void => { Object.assign(...([a, { c: 1 }] as const)); };", TOP],
    ["a list at the top, by a function taken out of it", "const a: string[] = [];\nexport const b = (c: string): number => { const { push } = a; return push.call(a, c); };", TOP],
    ["an object at the top, by the language's own call in brackets", "const a = {};\nexport const b = (): void => { Object[\"assign\"](a, { c: 1 }); };", TOP],
    ["an object at the top, by the language's other call", "const a = {};\nexport const b = (): void => { Reflect.set(a, \"c\", 1); };", TOP],
    ["a row of numbers at the top", "const a = new Uint8Array(2);\nexport const b = (): void => { a.fill(1); };", TOP],
    ["a row of numbers at the top that another fills", "const a = new Uint8Array(2);\nexport const b = (c: (into: Uint8Array) => void): void => { c(a); };", TOP],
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
    ["a list at the top, by a function that gives it back", "const a: string[] = [];\nconst all = () => a;\nexport const b = (c: string): void => { all().push(c); };", TOP],
    ["a list at the top, by a declared function of more than one way out", "const a: string[] = [];\nfunction all(at: boolean): string[] { if (at) return []; return a; }\nexport const b = (c: string): void => { all(true).push(c); };", TOP],
    ["a list at the top, by a function of more than one form", "const a: string[] = [];\nfunction all(at: number): string[];\nfunction all(at: string): string[];\nfunction all(at: unknown): string[] { return at === 1 ? [] : a; }\nexport const b = (c: string): void => { all(1).push(c); };", TOP],
    ["a list at the top, by a function that is only known by its type", "const a: string[] = [];\nconst all: () => string[] = () => a;\nexport const b = (c: string): void => { all().push(c); };", TOP],
    ["a list at the top, by a function that gives back what another gives", "const a: string[] = [];\nconst first = () => a;\nconst all = () => first();\nexport const b = (c: string): void => { all().push(c); };", TOP],
    ["a list at the top, by a function that gives back what it is handed", "const a: string[] = [];\nconst same = (all: string[]): string[] => all;\nexport const b = (c: string): void => { same(a).push(c); };", TOP],
    ["a list at the top, by a function that gives back the rest of what it is handed", "const a: string[] = [];\nconst last = (...all: string[][]): string[] => all[0] ?? [];\nexport const b = (c: string): void => { last(a).push(c); };", TOP],
    ["a list at the top, by a function that gives back a part of what it is handed", "const a: string[] = [];\nconst same = ({ all }: { readonly all: string[] }): string[] => all;\nexport const b = (c: string): void => { same({ all: a }).push(c); };", TOP],
    ["a list at the top, by the value of a parameter that is left out", "const a: string[] = [];\nconst same = (all = a): string[] => all;\nexport const b = (c: string): void => { same().push(c); };", TOP],
    ["a list at the top, by a function called for what it gives", "const a: string[] = [];\nconst now = (all: () => string[]): string[] => all();\nexport const b = (c: string): void => { now(() => a).push(c); };", TOP],
    ["a list at the top, by a member that is a function", "const a: string[] = [];\nconst box = { all: () => a };\nexport const b = (c: string): void => { box.all().push(c); };", TOP],
    ["a list at the top, by a method of an object known by its type", "interface Box { all(): string[] }\nconst a: string[] = [];\nexport const b = (c: string): void => { const box: Box = { all: () => a }; box.all().push(c); };", TOP],
    ["a list at the top, by what an object reads it out of itself by", "const a: string[] = [];\nexport const b = (c: string): void => { const box = { get all() { return a; } }; box.all.push(c); };", TOP],
    ["a list at the top, by a getter of a class", "const a: string[] = [];\nclass Box { get all() { return a; } }\nexport const b = (c: string): void => { new Box().all.push(c); };", TOP],
    ["a list at the top, by a field of a class", "const a: string[] = [];\nclass Box { readonly all = a; }\nexport const b = (c: string): void => { new Box().all.push(c); };", TOP],
    ["a list at the top, by what a class is made with", "const a: string[] = [];\nclass Box { readonly all: string[]; constructor(all: string[]) { this.all = all; } }\nexport const b = (c: string): void => { new Box(a).all.push(c); };", TOP],
    ["a list at the top, by a method that gives back its own object's", "const a: string[] = [];\nclass Box { readonly all = a; own(): string[] { return this.all; } }\nexport const b = (c: string): void => { new Box().own().push(c); };", TOP],
    ["a list at the top, by a function called by way of itself", "const a: string[] = [];\nconst all = () => a;\nexport const b = (c: string): void => { all.call(null).push(c); };", TOP],
    ["a list at the top, by a function bound to nothing", "const a: string[] = [];\nconst all = () => a;\nexport const b = (c: string): void => { all.bind(null)().push(c); };", TOP],
    ["a list at the top, by a function made where it is called", "const a: string[] = [];\nexport const b = (c: string): void => { (() => a)().push(c); };", TOP],
    ["a list at the top, by what goes before a text", "const a: string[] = [];\nconst all = (_: TemplateStringsArray): string[] => a;\nexport const b = (c: string): void => { all`c`.push(c); };", TOP],
    ["a list at the top, by what a generator gives", "const a: string[] = [];\nfunction* all(): Generator<string[]> { yield a; }\nexport const b = (c: string): void => { for (const one of all()) one.push(c); };", TOP],
    ["a list at the top, by what is waited for", "const a: string[] = [];\nconst all = async () => a;\nexport const b = async (c: string): Promise<void> => { (await all()).push(c); };", TOP],
    ["a list at the top, by a promise that is kept", "const a: string[] = [];\nexport const b = async (c: string): Promise<void> => { (await new Promise<string[]>((done) => { done(a); })).push(c); };", TOP],
    ["a list at the top, by a promise's next", "const a: string[] = [];\nexport const b = async (c: string): Promise<void> => { (await Promise.resolve(1).then(() => a)).push(c); };", TOP],
    ["a list at the top, out of a list made of another", "const a: string[] = [];\nexport const b = (c: string): void => { for (const one of [1].map(() => a)) one.push(c); };", TOP],
    ["a list at the top, put into a list of the function's own", "const a: string[] = [];\nexport const b = (c: string): void => { const own: string[][] = []; own.push(a); for (const one of own) one.push(c); };", TOP],
    ["a list at the top, put into a map of the function's own", "const a: string[] = [];\nexport const b = (c: string): void => { const own = new Map<string, string[]>(); own.set(c, a); own.get(c)?.push(c); };", TOP],
    ["a list at the top, given to a member of the function's own object", "const a: string[] = [];\nexport const b = (c: string): void => { const own: { all: string[] } = { all: [] }; own.all = a; own.all.push(c); };", TOP],
    ["a list at the top, for where there is nothing", "const a: string[] = [];\nexport function b(c: { readonly all?: string[] }): void { const { all = a } = { ...c }; all.push(\"\"); }", TOP],
    ["a list at the top, two patterns deep", "const a: string[] = [];\nexport const b = (c: string): void => { const { box: { all } } = { box: { all: a } }; all.push(c); };", TOP],
    ["a list at the top, by a name a pattern gives it later", "const a: string[] = [];\nexport function b(c: string): void { let own: string[] = []; [own] = [a]; own.push(c); }", TOP],
    ["a list at the top, by a name in brackets that is worked out", "const NAME = \"push\";\nconst a: string[] = [];\nexport const b = (c: string): void => { a[NAME](c); };", TOP],
    ["a list at the top, by a name between marks of another kind", "const a: string[] = [];\nexport const b = (c: string): void => { a[`push`](c); };", TOP],
    ["a list at the top, by a function a pattern takes out later", "const a: string[] = [];\nexport const b = (c: string): void => { let push: typeof a.push; ({ push } = a); push.call(a, c); };", TOP],
    ["a list at the top, by a function taken out under a name that is worked out", "const NAME = \"push\";\nconst a: string[] = [];\nexport const b = (c: string): void => { const { [NAME]: put } = a; put.call(a, c); };", TOP],
    ["a list at the top, by a function a pattern takes out later under another name", "const a: string[] = [];\nexport const b = (c: string): void => { let own: typeof a.push; ({ push: own } = a); own.call(a, c); };", TOP],
    ["a list at the top, in a list of what the language's own is called with", "const a: string[] = [];\nexport const b = (): void => { Object.freeze.apply(null, [a]); };", TOP],
    ["a name at the top that has the name of a pattern's place", "let lastIndex = 0;\nexport const b = (c: { readonly lastIndex: number }): void => { ({ lastIndex } = c); };\nexport const d = (): number => lastIndex;", TOP],
    ["a pattern that goes on from where it was, by its name in brackets", "const a = /b/g;\nexport const c = (text: string): boolean => a[\"test\"](text);", TOP],
    ["such a pattern by a second name", "const a = /b/g;\nexport const c = (text: string): boolean => { const own = a; return own.test(text); };", TOP],
    ["a row that is gone through once", "const a = [1, 2].values();\nexport const b = (): number | undefined => a.next().value;", TOP],
    ["a generator kept at the top", "export const a = (function* (): Generator<number> { let at = 0; while (at < 9) yield at++; })();", TOP],
    ["a decoder that waits for the rest", "const a = new TextDecoder();\nexport const b = (c: Uint8Array): string => a.decode(c, { stream: true });", TOP],
    ["a sign that can be given once", "const a = new AbortController();\nexport const b = (): void => a.abort();", TOP],
    ["what a promise of the top is settled by", "const a = Promise.withResolvers<string>();\nexport const b = (c: string): void => a.resolve(c);", TOP],
    ["a memory for objects", "const a = new WeakMap<object, string>();\nexport const b = (c: object): string | undefined => a.get(c);", TOP],
    ["a date in an object at the top", "const a = { at: new Date(0) };\nexport const b = (): number => a.at.getTime();", TOP],
    ["a function with a memory, by a function between", "const made = (): (() => number) => { let a = 0; return () => { a += 1; return a; }; };\nconst again = (): (() => number) => made();\nexport const b = again();", TOP],
    ["a function with a memory, by a maker that is only known by its type", "const made: () => () => number = () => { let a = 0; return () => { a += 1; return a; }; };\nexport const b = made();", TOP],
    ["a function with a memory, made by what a list is gone through with", "export const b = [1].map(() => { let a = 0; return () => { a += 1; return a; }; });", TOP],
    ["a function with a memory, by the maker's own call", "const made = (): (() => number) => { let a = 0; return () => { a += 1; return a; }; };\nexport const b = made.call(null);", TOP],
    ["a function with a memory, by a maker that stands for a member of the runtime's", "const box: Iterator<() => number> = { next: () => { let a = 0; return { done: false, value: () => { a += 1; return a; } }; } };\nexport const b = box.next().value;", TOP],
    ["a function with a memory, by such a member given later", "const box: Iterator<() => number, () => number> = { next: () => ({ done: true, value: () => 0 }) };\nbox.return = () => { let a = 0; return { done: false, value: () => { a += 1; return a; } }; };\nexport const b = box.return?.().value;", TOP],
    ["a function with a memory, by such a member written as a method", "const box: Iterator<() => number> = { next() { let a = 0; return { done: false, value: () => { a += 1; return a; } }; } };\nexport const b = box.next().value;", TOP],
    ["a function with a memory, by such a member under a name that is worked out", "const NAME = \"next\";\nconst box: Iterator<() => number> = { [NAME]: () => { let a = 0; return { done: false, value: () => { a += 1; return a; } }; } };\nexport const b = box.next().value;", TOP],
    ["a function that keeps a row it goes through", "const made = (): (() => number | undefined) => { const a = [1, 2].values(); return () => a.next().value; };\nexport const b = made();", TOP],
    ["a list at the top, by a method that hands back what it is handed", "const a: string[] = [];\nclass Box { same(all: string[]): string[] { return all; } }\nexport const b = (c: string): void => { new Box().same(a).push(c); };", TOP],
    ["what was handed over only to be read", "export const b = (c: readonly string[]): void => { (c as string[]).push(\"\"); };", HANDED],
    ["what was handed over as anything", "export const b = (c: unknown): void => { if (Array.isArray(c)) c.push(\"\"); };", HANDED],
    ["what was handed over, by a function of two forms", "function same(all: string[]): string[];\nfunction same(all: string[] | null): string[] { return all ?? []; }\nexport const b = (c: string[]): void => { same(c).push(\"\"); };", HANDED],
    ["what was handed over, by a function inside that an object calls", "export const b = (c: string[][]): void => { const box = { each: (how: (one: string[]) => void): void => { for (const one of c) how(one); } }; box.each((one) => { one.push(\"\"); }); };", HANDED],
    ["what was handed over, by a function inside that a list calls by its name", "export const b = (c: string[][]): void => { const add = (one: string[]): void => { one.push(\"\"); }; c.forEach(add); };", HANDED],
    ["what was handed over, as what a list is gathered into", "export const b = (c: string[]): unknown => [1].reduce((all) => { all.push(\"\"); return all; }, c);", HANDED],
    ["what was handed over, by a promise's function that has a name", "export const b = async (c: string[]): Promise<void> => { const how = (done: (one: string[]) => void): void => { done(c); }; (await new Promise(how)).push(\"\"); };", HANDED],
    ["what was handed over, by a function between", "const same = (all: string[]): string[] => all;\nexport const b = (c: string[]): void => { same(c).push(\"\"); };", HANDED],
    ["what a function that was handed over gives", "export const b = (all: () => string[]): void => { all().push(\"\"); };", HANDED],
    ["what an object that was handed over gives", "export const b = (box: { readonly all: () => string[] }): void => { box.all().push(\"\"); };", HANDED],
    ["what a function that was handed over is called with", "export function b(...all: string[][]): void { all[0]?.push(\"\"); }", HANDED],
    ["what a fault brings with it", "class Fault extends Error { readonly all: string[] = []; }\nexport const b = (c: () => void): void => { try { c(); } catch (fault) { if (fault instanceof Fault) fault.all.push(\"\"); } };", HANDED],
    ["what the object above it holds", "class A { protected readonly all: string[] = []; }\nexport class B extends A { add(c: string): void { super.toString(); this.all.push(c); } }", HANDED],
    ["another module's list, by a function of that module", 'import { given } from "./kept.ts";\nexport const b = (): void => { given().push(""); };', ELSEWHERE],
    ["a name given each key of a loop", "let a = \"\";\nexport function b(all: object): void { for (a in all) continue; }", TOP],
    ["a name in brackets", "let a = 0;\nexport const b = (): void => { (a) = 1; };", TOP],
    ["a name given the rest of a list", "let a: readonly number[] = [];\nexport const b = (all: readonly number[]): void => { [, ...a] = all; };", TOP],
    ["a name given the rest of an object", "let a: object = {};\nexport const b = (all: { readonly c: number }): void => { ({ ...a } = all); };", TOP],
    ["a list at the top, by its own function bound to it", "const a: string[] = [];\nexport const b = (c: string): void => { a.push.bind(a)(c); };", TOP],
    ["an object at the top, by the language's own call lent one by one", "const a = {};\nexport const b = (): void => { Object.assign.call(null, a, { c: 1 }); };", TOP],
    ["an object at the top, in a row with a name that a call is lent", "const a = {};\nexport const b = (): void => { const both: [object, object] = [a, { c: 1 }]; Object.assign.apply(null, both); };", TOP],
    ["a list at the top, by a function that is lent what it is handed", "const a: string[] = [];\nconst same = (all: string[]): string[] => all;\nexport const b = (c: string): void => { same.call(null, a).push(c); };", TOP],
    ["a list at the top, by a generator that gives each of a list", "const a: string[] = [];\nfunction* all(): Generator<string[]> { yield* [a]; }\nexport const b = (c: string): void => { for (const one of all()) one.push(c); };", TOP],
    ["a list at the top, for where a pattern finds nothing later", "const a: string[] = [];\nexport const b = (c: string): void => { let own: string[]; [own = a] = []; own.push(c); };", TOP],
    ["a list at the top, for where a pattern of members finds nothing later", "const a: string[] = [];\nexport function b(c: { readonly own?: string[] }): void { let own: string[]; ({ own = a } = c); own.push(\"\"); }", TOP],
    ["a list at the top, by the name it has in an object", "const a: string[] = [];\nexport const b = (c: string): void => { for (const one of Object.values({ a })) one.push(c); };", TOP],
    ["a list at the top, in a set", "const a: string[] = [];\nexport const b = (c: string): void => { for (const one of new Set([a])) one.push(c); };", TOP],
    ["a list at the top, put into a set", "const a: string[] = [];\nexport const b = (c: string): void => { const own = new Set<string[]>(); own.add(a); for (const one of own) one.push(c); };", TOP],
    ["a list at the top, put at the front", "const a: string[] = [];\nexport const b = (c: string): void => { const own: string[][] = []; own.unshift(a); own[0]?.push(c); };", TOP],
    ["a list at the top, put between", "const a: string[] = [];\nexport const b = (c: string): void => { const own: string[][] = []; own.splice(0, 0, a); own[0]?.push(c); };", TOP],
    ["a list at the top, put everywhere", "const a: string[] = [];\nexport const b = (c: string): void => { const own: string[][] = [[]]; own.fill(a); own[0]?.push(c); };", TOP],
    ["a list at the top, put into a copy", "const a: string[] = [];\nexport const b = (c: string): void => { for (const one of [[\"\"]].with(0, a)) one.push(c); };", TOP],
    ["a list at the top, in a row that is put in", "const a: string[] = [];\nexport const b = (c: string): void => { const own: string[][] = []; own.push(...[a]); own[0]?.push(c); };", TOP],
    ["a list at the top, given to an object by the language's call", "const a: string[] = [];\nexport const b = (c: string): void => { const own: { all: string[] } = { all: [] }; Object.assign(own, { all: a }); own.all.push(c); };", TOP],
    ["a list at the top, in a row a function is handed", "const a: string[] = [];\nconst last = (_: string, all: string[]): string[] => all;\nexport const b = (c: string): void => { last(...([c, a] as const)).push(c); };", TOP],
    ["a list at the top, in the rest of a list", "const a: string[] = [];\nexport const b = (c: string): void => { const [, ...own] = [[c], a]; for (const one of own) one.push(c); };", TOP],
    ["a list at the top, by an object that gives back its own", "const a: string[] = [];\nexport const b = (c: string): void => { const box = { all: a, own(): string[] { return this.all; } }; box.own().push(c); };", TOP],
    ["a list at the top, gathered from a list", "const a: string[] = [];\nexport const b = (c: string): void => { [1].reduce((all) => all, a).push(c); };", TOP],
    ["a name at the top given a new value beside one of the function's own", "let a = 0;\nexport const b = (): number => { let own = 0; own = 1; a = 1; return own; };", TOP],
    ["a pattern that goes on from where it was, as a name tells it to", "const HOW = \"g\";\nconst a = new RegExp(\"a\", HOW);\nexport const b = (c: string): boolean => a.test(c);", TOP],
    ["a list of the object's own, by a member that is an arrow", "export class A { readonly all: string[] = []; readonly add = (c: string): void => { this.all.push(c); }; }", HANDED],
    ["a list at the top, given back in the last words of a function", "const a: string[] = [];\nconst all = (): string[] => { return a; };\nexport const b = (c: string): void => { all().push(c); };", TOP],
    ["a list at the top, by a member only a type declares", "interface Has { readonly all: () => string[] }\nconst a: string[] = [];\nexport const b = (c: string): void => { const own: Has = { all: () => a }; own.all().push(c); };", TOP],
    ["another module's list, by a function of it in a whole module", "import * as whole from \"./kept.ts\";\nexport const b = (c: string): void => { whole.given().push(c); };", ELSEWHERE],
    ["what was handed over, given to a member later", "export const b = (c: string[]): void => { const own = { all: [\"\"] }; own.all = c; own.all.push(\"\"); };", HANDED],
    ["what was handed over, given to a place of a list later", "export const b = (c: string[]): void => { const own: string[][] = []; own[0] = c; own[0]?.push(\"\"); };", HANDED],
    ["what was handed over, kept by a member of a class", "class A { all: string[] = []; fill(c: string[]): void { this.all = c; } }\nexport const b = (c: string[]): void => { const own = new A(); own.fill(c); own.all.push(\"\"); };", HANDED],
    ["what was handed over to a constructor, changed there", "export class A { readonly all: string[]; constructor(all: string[]) { this.all = all; this.all.push(\"\"); } }", HANDED],
    ["what was handed over, by a part of a pattern that has another value", "export const b = (c: string[][]): void => { let own: string[]; [own = [\"\"]] = c; own.push(\"\"); };", HANDED],
    ["what was handed over, by a part of a pattern in brackets", "export const b = (c: string[][]): void => { let own: string[]; [(own)] = c; own.push(\"\"); };", HANDED],
    ["what was handed over, by what a pattern leaves over later", "export const b = (c: string[][]): void => { let own: string[][]; [...own] = c; own[0]?.push(\"\"); };", HANDED],
    ["a list at the top, by a function of more forms", "const a: string[] = [];\nfunction all(c: number): string[];\nfunction all(c: string): string[];\nfunction all(_: unknown): string[] { return a; }\nexport const b = (c: string): void => { all(c).push(c); };", TOP],
    ["what was handed over, as one of many a function is handed", "const second = (...all: string[][]): string[] | undefined => all[1];\nexport const b = (c: string[]): void => { second([\"\"], c)?.push(\"\"); };", HANDED],
    ["what was handed over, by what is left over of a list", "export const b = ([, ...c]: string[][]): void => { c[0]?.push(\"\"); };", HANDED],
    ["what was handed over, by a function that is not known", "export const b = (c: string[][], how: (one: string[]) => string[]): void => { c.map(how)[0]?.push(\"\"); };", HANDED],
    ["another module's list, by a file that passes it on", "import { more } from \"./passes.ts\";\nexport const b = (c: string): void => { more.push(c); };", ELSEWHERE],
    ["a list at the top, by what an object works out", "const a: string[] = [];\nconst own = { get all(): string[] { return a; } };\nexport const b = (c: string): void => { own.all.push(c); };", TOP],
    ["a list at the top, by what a class works out", "const a: string[] = [];\nclass Own { get all(): string[] { return a; } }\nexport const b = (c: string): void => { new Own().all.push(c); };", TOP],
    ["a list at the top, by a function that a function gives", "const a: string[] = [];\nconst own = (): (() => string[]) => () => a;\nexport const b = (c: string): void => { own()().push(c); };", TOP],
    ["what was handed over, handed on to a function inside", "export const b = (c: string[]): void => { const add = (to: string[]): void => { to.push(\"\"); }; add([]); add(c); };", HANDED],
    ["a list at the top, handed to a function inside", "const a: string[] = [];\nexport function b(c: string): void { add(a); function add(to: string[]): void { to.push(c); } }", TOP],
    ["what is handed to a function inside that is given out", "export const b = (): ((to: string[]) => void) => { const add = (to: string[]): void => { to.push(\"\"); }; add([]); return add; };", HANDED],
    ["each of what was handed over, by a function the list calls", "export const b = (c: string[][]): void => { c.forEach((one) => { one.push(\"\"); }); };", HANDED],
    ["a pattern that goes on from where it was, unless told otherwise", "const a = /a/y;\nexport const b = (c: string): boolean => { if (c !== \"\") { a.lastIndex = 0; } return a.test(c); };", TOP],
    ["a pattern that goes on from where it was, and is told otherwise later", "const a = /a/y;\nexport const b = (c: string): boolean => { const is = a.test(c); a.lastIndex = 0; return is; };", TOP],
    ["a pattern that goes on from where it was, where another is told otherwise", "const a = /a/y;\nexport const b = (c: string): boolean => { const own = /b/y; own.lastIndex = 1; return a.test(c); };", TOP],
    ["a list at the top, by one function called on what it gave itself", "const a: string[] = [];\nconst id = <T>(one: T): T => one;\nexport const b = (c: string): void => { id(id(a)).push(c); };", TOP],
    ["a list at the top, by what a function gives a name later", "const a: string[] = [];\nconst id = <T>(one: T): T => one;\nexport const b = (c: string): void => { let own: string[]; own = id(a); own.push(c); };", TOP],
    ["what was handed over, by members called one on the other", "class A { readonly all: string[] = []; same(): A { return this; } list(): string[] { return this.all; } }\nexport const b = (a: A): void => { a.same().same().list().push(\"\"); };", HANDED],
    ["a list at the top, by a promise's next that hands it on", "const a: string[] = [];\nexport const b = async (c: string): Promise<void> => { (await Promise.resolve(a).then((own) => own)).push(c); };", TOP],
    ["a row of numbers a class keeps", "export class A { static readonly at = new Uint8Array(1); }", TOP],
    ["a pattern that goes on from where it was, made by a call", "const a = RegExp(\"b\", \"g\");\nexport const c = (text: string): boolean => a.test(text);", TOP],
    ["a function with a memory, made by what goes before a text", "const made = (_: TemplateStringsArray): (() => number) => { let a = 0; return () => { a += 1; return a; }; };\nexport const b = made`c`;", TOP],
    ["what a generator is given back", "export function* b(): Generator<void, void, string[]> { const own = yield; own.push(\"\"); }", HANDED],
    ["what the object above it gives", "class A { readonly #all: string[] = []; all(): string[] { return this.#all; } }\nexport class B extends A { add(c: string): void { super.all().push(c); } }", HANDED],
    ["what was handed over, beside another thing in an object made here", "export const b = (all: string[], at: number): void => { const own = { at, all }; own.all.push(\"\"); };", HANDED],
    ["what was handed over as a wider thing, in an object made here", "export const b = (all: string[]): void => { const own: { readonly at: number; readonly all: (string | null)[] } = { at: 1, all }; own.all.push(null); };", HANDED],
    ["what was handed over as a thing of any type, in an object made here", "export const b = <T extends string[]>(all: T): void => { const own: { readonly all: string[] } = { all }; own.all.push(\"\"); };", HANDED],
    ["what was handed over, by a function out of an object made here", "export const b = (all: string[]): void => { const own = { at: 1, list: (): string[] => all }; own.list().push(\"\"); };", HANDED],
    ["a part of what was handed over, out of an object of its parts", "export const b = (c: { readonly all: string[] }): void => { for (const one of Object.values({ ...c })) one.push(\"\"); };", HANDED],
    ["the runtime's own, by what the file knows of itself", "export const b = (): void => { Object.assign(import.meta, { A: \"1\" }); };", RUNTIME],
    ["the runtime's own, as it is handed on", "export const b = (c: readonly object[]): unknown => c.map(Object.freeze);", RUNTIME],
    ["the runtime's own, by the language's call", "export const b = (): void => { Object.assign(process.env, { A: \"1\" }); };", RUNTIME],
    ["the runtime's own", 'export const b = (): void => { process.env["A"] = "1"; };', RUNTIME],
  ];
  /** By the type of what is handed over, each way to change it. */
  const changes: Readonly<Record<string, readonly string[]>> = {
    "string[]": ["copyWithin(0, 1)", "fill(\"\")", "pop()", "push(\"\")", "reverse()", "shift()", "sort()", "splice(0)", "unshift(\"\")"],
    Uint8Array: ["set([1])", "setFromHex(\"00\")"],
    "Map<string, string>": ["clear()", "delete(\"\")", "getOrInsert(\"\", \"\")", "getOrInsertComputed(\"\", () => \"\")", "set(\"\", \"\")"],
    "Set<string>": ["add(\"\")", "clear()", "delete(\"\")"],
    Date: ["setTime(0)"],
    DataView: ["setInt8(0, 0)"],
    "Generator<string>": ["next()", "return(null)", "throw(null)"],
    AbortController: ["abort()"],
    Buffer: ["write(\"\")", "swap16()"],
    URLSearchParams: ["append(\"\", \"\")", "delete(\"\")", "set(\"\", \"\")", "sort()"],
    Headers: ["append(\"\", \"\")"],
    FormData: ["append(\"\", \"\")"],
  };
  const calls = ["Object.assign(a, {})", "Object.defineProperty(a, \"b\", {})", "Object.defineProperties(a, {})", "Object.freeze(a)", "Object.preventExtensions(a)", "Object.seal(a)", "Object.setPrototypeOf(a, null)", "Reflect.defineProperty(a, \"b\", {})", "Reflect.deleteProperty(a, \"b\")", "Reflect.preventExtensions(a)", "Reflect.set(a, \"b\", 1)", "Reflect.setPrototypeOf(a, null)"];
  for (const [type, all] of Object.entries(changes)) refused.push(...all.map((one): (typeof refused)[number] => [`${type}: ${one}`, `export const b = (a: ${type}): unknown => a.${one};`, HANDED]));
  refused.push(...calls.map((one): (typeof refused)[number] => [one, `export const b = (a: object): unknown => ${one};`, HANDED]), ["Atomics.add", "export const b = (a: Int32Array): unknown => Atomics.add(a, 0, 1);", HANDED]);
  /** Each way to take a value out of what was handed over, which is still not the function's own. */
  const takes = ["a.at(0)", "a.find((one) => one.length > 0)", "a.findLast((one) => one.length > 0)", "[...a].pop()", "[...a].shift()", "a.reduce((one, other) => (one.length > 0 ? one : other))", "a.reduceRight((one, other) => (one.length > 0 ? one : other))", "a.values().next().value", "a.values().find((one) => one.length > 0)", "a.values().reduce((one, other) => (one.length > 0 ? one : other))", "new WeakRef(a).deref()?.[0]", "a.map((one) => one)[0]", "a.flatMap((one) => [one])[0]", "Array.from(a, (one) => one)[0]", "a.concat([[]])[0]", "new Map([[1, a]]).get(1)?.[0]", "[...new Map([[1, a]]).values()][0]?.[0]", "(function* () { yield* a; })().next().value"];
  refused.push(...takes.map((one): (typeof refused)[number] => [`out of a list: ${one}`, `export const b = (a: readonly string[][]): void => { const own = ${one}; if (Array.isArray(own)) own.push(""); };`, HANDED]));
  /** Each way a place hands on the value that stands in it. */
  const handsOn = ["(a)", "a!", "(a as string[])", "(<string[]>a)", "(a satisfies string[])", "(0, a)", "(own = a)", "(own ??= a)", "(own ||= a)", "(own &&= a)", "(a || [\"\"])", "([\"\"] && a)", "(a ?? [\"\"])", "(a.length > 0 ? a : [\"\"])", "(a.length > 0 ? [\"\"] : a)"];
  refused.push(...handsOn.map((one): (typeof refused)[number] => [`by the value of ${one}`, `export const b = (a: string[]): void => { let own: string[] = []; ${one}.push(""); own = []; };`, HANDED]));
  /** The same of an object that is made here and holds it. */
  const inside = ["[a].at(0)", "[a].find(() => true)", "[a].findLast(() => true)", "[a].pop()", "[a].shift()", "[a].reduce((one) => one)", "[a].reduceRight((one) => one)", "[[\"\"]].reduce(() => [\"\"], a)", "[\"\"].reduce<string[][]>(() => [a], [])[0]",
    "[a].flatMap((one) => [one])[0]", "[a].map((one) => one)[0]", "Array.from([a], (one) => one)[0]", "(await Array.fromAsync([a], (one) => one))[0]", "new Map([[1, a]]).get(1)", "new Map<number, string[]>().getOrInsert(1, a)", "new Map<number, string[]>().getOrInsertComputed(1, () => a)",
    "[a].values().next().value", "[a].values().find(() => true)", "[a].values().reduce((one) => one)", "new WeakRef(a).deref()", "new Map([[1, a]]).getOrInsert(1, [\"\"])", "new Map([[1, a]]).getOrInsertComputed(1, () => [\"\"])", "(function* () { yield a; })().next().value", "(await Promise.resolve(\"\").then(() => [a]))[0]", "(await new Promise<string[]>((done) => { done(a); }))"];
  refused.push(...inside.map((one): (typeof refused)[number] => [`out of an object made here: ${one}`, `export async function b(a: string[]): Promise<void> { const own = ${one}; own?.push(""); }`, HANDED]));
  refused.push(
    ["out of a set that was handed over", "export const b = (a: ReadonlySet<string[]>): void => { const own = a.values().next().value; own?.push(\"\"); };", HANDED],
    ["out of a list a generator gives", "const each = function* (all: string[][]): Generator<string[]> { yield* all; };\nexport const b = (a: string[][]): void => { const own = each(a).next().value; if (Array.isArray(own)) own.push(\"\"); };", HANDED],
  );
  /** Each way to make a new one of what was handed over, which the function may change. */
  const makes: Readonly<Record<string, readonly string[]>> = {
    push: ["a.concat([])", "a.filter((one) => one !== \"\")", "a.flat()", "a.flatMap((one) => [one])", "a.map((one) => one)", "a.slice()", "a.toReversed()", "a.toSorted()", "a.toSpliced(0, 1)", "a.with(0, \"\")", "Array.from(a)", "Object.keys(a)", "Object.getOwnPropertyNames(a)", "Object.values(a)", "a.values().toArray()", "(await Promise.all(a))", "(await Promise.resolve(a).then(() => [\"\"]))", "Array.from(a, () => [\"\"]).concat([])[0]", "(Object.values({ own: [...a] })[0] ?? [])", "a.reduce<string[]>((all, one) => [...all, one], [])"],
    next: ["a.entries()", "a.keys()", "a.values()", "a.values().map((one) => one)", "map.entries()", "map.keys()", "map.values()", "set.entries()", "set.keys()", "set.values()"],
    add: ["set.union(set)", "set.difference(set)", "set.intersection(set)", "set.symmetricDifference(set)"],
    clear: ["Map.groupBy(a, (one) => one)"],
  };
  const made = Object.entries(makes).flatMap(([how, all]) => all.map((one) => `  ${one}?.${how}(${/^(?:next|clear)$/.test(how) ? "" : "\"\""});\n`)).join("");
  const allowed = `export const kept: string[] = [];
export const given = (): string[] => kept;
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
  const more = own(names);
  more.push("d");
  const made = fresh();
  made.push("e");
  for (const one of parted(names)) one.push("f");
  const box = new Kept(1, []);
  box.list().push("g");
  box.own.push("h");
  const counting = counts();
  counting();
  return all.toSorted();
}
export async function renewed(a: readonly string[], map: ReadonlyMap<string, string>, set: ReadonlySet<string>): Promise<void> {
${made}  Object.create(a).at = 1;
  const byWord: Record<string, unknown> = Object.fromEntries(map);
  byWord[""] = a;
  const grouped: Record<string, unknown> = Object.groupBy(a, (one) => one);
  grouped[""] = a;
  Object.entries(a).push(["", ""]);
  const settled: unknown[] = await Promise.allSettled(a);
  settled.push("");
}
/** The same where what is handed over may hold anything, so that no type tells the new one from it. */
export async function unknowns(a: readonly unknown[], map: ReadonlyMap<unknown, unknown>, set: ReadonlySet<unknown>): Promise<void> {
${made}  const byWord: Record<string, unknown> = Object.fromEntries(a);
  byWord[""] = a;
  const grouped: Record<string, unknown> = Object.groupBy(a, (one) => one);
  grouped[""] = a;
  Object.entries(a).push(["", ""]);
  const settled: unknown[] = await Promise.allSettled(a);
  settled.push("");
  Object.freeze((function* (): Generator<unknown> { yield a; })().next());
  a.flatMap(() => [[""]])[0]?.push("");
  Array.from(a, () => [""])[0]?.push("");
  (await Array.fromAsync(a, () => [""]))[0]?.push("");
  for (const one of (function* (): Generator<unknown[]> { yield [a]; })()) one.push("");
  new Any([a]).own.push("");
  const [...made] = [[a]];
  made[0]?.push("");
  (await Promise.resolve([a]).then((one) => one)).push("");
  await Promise.resolve([a]).then((one) => { one.push(""); });
  const byList = new Map<unknown[], number>();
  byList.set([a], 1);
  for (const [one] of byList) one.push("");
}
class Any { readonly own: unknown[]; constructor(own: unknown[]) { this.own = own; } }
/** What is made here may hold what was handed over, and is changed itself. */
export async function around(names: readonly string[], rows: readonly (readonly string[])[], how: (one: readonly string[]) => readonly string[]): Promise<void> {
  rows.flatMap((one) => [[...one]])[0]?.push("");
  rows.flatMap(how).push("");
  const [...made] = [[names]];
  made[0]?.push([]);
  (await Array.fromAsync(rows, (one) => [...one]))[0]?.push("");
  rows.reduceRight<string[]>((_, one) => [...one], []).push("");
  (await Promise.resolve([names]).then((one) => one)).push([]);
  (await new Promise<string[]>((done) => { look(names); done([""]); })).push("");
  for (const one of lists(names)) one.push([]);
  sole([names])?.push([]);
  new Holder([names]).own.push([]);
  const box = new Kept(1, []);
  box.mine().push("");
  const [first, ...others] = names;
  others.push(first ?? "");
  let one: string[] = [];
  const other = one;
  one = other;
  one.push("");
}
const fresh = (): string[] => [];
const grown = (all: readonly string[], at: number): string[] => (at > 3 ? [...all] : grown([...all, ""], at + 1));
const filled = (all: string[] = kept): string[] => all;
const looked = (): string[] => { const look = (): string[] => { return kept; }; return look().length > 0 ? [""] : []; };
interface Ring { next: Ring | null; at: number }
export function rounds(names: readonly string[]): void {
  const ring: Ring = { next: null, at: 0 };
  ring.next = ring;
  ring.next = ring.next?.next ?? null;
  if (ring.next !== null) ring.next.at = 1;
  let list: string[] = [];
  list = list.concat(names);
  list.push("i");
  grown(names, 0).push("j");
  filled([]).push("k");
  looked().push("l");
  const parts: (readonly string[])[] = [names];
  Object.freeze.call(null, [names]);
  Object.setPrototypeOf.apply(null, [{}, names]);
  parts.reverse().push([]);
}
export function nth(at: number): void { const sets = [[""]]; sets.at(at)?.push(""); }
const look = (all: readonly string[]): number => all.length;
export function sorted(names: readonly string[]): number {
  const open: string[][] = [];
  const add = (to: string[], one: string): void => { to.push(one); if (one.length > 3) add(to, one.slice(1)); };
  for (const name of names) { const own: string[] = []; open.push(own); add(own, name); }
  open.forEach((one) => { one.push(""); });
  const TABLE: Readonly<Record<string, number>> = { a: 1 };
  let late: string[] | undefined = undefined;
  if (names.length > 0) late = [""];
  late?.push("");
  const row = { at: TABLE[names[0] ?? ""], all: [""] };
  row.all.push(names[1] ?? "");
  return open.length;
}
const STICKY = /a/y;
export const reads = (text: string): boolean => { const at = (one: RegExp): boolean => { one.lastIndex = 1; return one.test(text); }; return at(STICKY); };
function* lists(all: readonly string[]): Generator<(readonly string[])[]> { yield [all]; }
const sole = <T>(...all: readonly T[]): T | undefined => all[0];
class Holder { readonly own: (readonly string[])[]; constructor(own: (readonly string[])[]) { this.own = own; } }
const pair = (): { readonly all: string[]; readonly size: () => number } => { const all: string[] = []; return { all, size: () => all.length }; };
export const used = (): void => { pair().all.push(""); };
export const PAIR = pair();
export const LATER = Promise.resolve(1);
export const shared = (all: Int32Array): number => Atomics.load(all, 0);
const own = (all: readonly string[]): string[] => [...all];
const parted = (all: readonly string[]): string[][] => all.map((one) => [one]);
const counts = (): (() => number) => { let at = 0; return () => { at += 1; return at; }; };
export class Kept { readonly at: number; readonly own: string[]; constructor(at: number, own: string[]) { this.at = at; this.own = own; } list(): string[] { return [...this.own]; } mine(): string[] { return this.own; } }
const PATTERN = /a/;
export const has = (text: string): boolean => PATTERN.test(text);
const twice = (all: readonly number[]): readonly number[] => { const own: number[] = []; all.forEach((one) => { own.push(one * 2); }); return own; };
export const TWO = twice([1]);
interface Level { readonly above: Level | null }
interface Command { readonly level: Level | null }
type Item = { readonly is: "one"; readonly command: Command } | { readonly is: "more"; readonly level: Level; readonly all: Command[] };
export function items(commands: readonly Command[]): readonly Item[] {
  const made: Item[] = [];
  for (const command of commands) {
    const { level } = command;
    const last = made.at(-1);
    if (level === null) made.push({ is: "one", command });
    else if (last?.is === "more") last.all.push(command);
    else made.push({ is: "more", level, all: [command] });
  }
  return made;
}
export const opened = (door: { readonly set: (value: string) => void }): void => door.set("open");
`;
  test("each way to keep a value or to hand one on is found, and only it", async () => {
    const cases = refused.map(([name, text, why], i) => ({ name, path: `payload/ts/case${i}.ts`, text, why }));
    const found = await faults(plant({ "payload/ts/kept.ts": allowed, "payload/ts/passes.ts": 'export { kept as more } from "./kept.ts";\n', ...Object.fromEntries(cases.map(({ path, text }) => [path, `${text}\n`])) }));
    const whyOf = (path: string): readonly (string | undefined)[] => found.filter((one) => one.startsWith(`${path}:`)).map((one) => one.split(": ")[1]).filter((one, i, all) => all.indexOf(one) === i);
    expect(cases.map(({ name, path }) => ({ name, why: whyOf(path) }))).toEqual(cases.map(({ name, why }) => ({ name, why: [why] })));
    expect(found.filter((one) => !one.startsWith("payload/ts/case"))).toEqual([]);
  }, 60_000);
});
