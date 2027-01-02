// The cases of a section that fail because a handler is at fault. Each stands by its name in tests/events/failing.tsv, so that a section can
// land with a fault it found: a case that is listed must fail, in the way its line says, and every other must pass.
import { expect, test as plain } from "bun:test";
import { join } from "node:path";
import { rowsOf } from "../../tools/ts/record.ts";
import { ROOT } from "../../tools/ts/sandbox.ts";

export interface Owed {
  readonly section: string;
  readonly name: string;
  /** A part of what the case says as it fails. */
  readonly what: string;
}
type Act = () => Promise<void>;
type Registers = (name: string, act: Act, limit: number) => void;

const COLUMNS = 5;
export function owedIn(rows: readonly (readonly string[])[]): readonly Owed[] {
  return rows.map((cells) => {
    const [section, , name, , what] = cells;
    if (section === undefined || name === undefined || what === undefined || cells.length !== COLUMNS || cells.includes("")) throw new Error(`no line of the list of failing cases: ${cells.join("\t")}`);
    return { section, name, what };
  });
}

/** Fails where a case that is owed passes, or fails in another way than its line says. */
export async function failsAsOwed(act: Act, what: string): Promise<void> {
  let said: string;
  try {
    await act();
  } catch (fault) {
    said = Bun.stripANSI(fault instanceof Error ? fault.message : String(fault));
    if (said.includes(what)) return;
    throw new Error(`the case fails otherwise than it is listed, which is with: ${what}\n\n${said}`, { cause: fault });
  }
  throw new Error("the case no longer fails, so its line goes from tests/events/failing.tsv");
}

/** What is wrong with the lines of one section, once all of its cases are named. */
export function linesAmiss(lines: readonly Owed[], cases: readonly string[]): readonly string[] {
  const names = lines.map(({ name }) => name);
  return [
    ...names.filter((name) => !cases.includes(name)).map((name) => `${name}: no case has this name`),
    ...names.filter((name, at) => names.indexOf(name) !== at).map((name) => `${name}: is listed twice`),
    ...cases.filter((name, at) => cases.indexOf(name) !== at && names.includes(name)).map((name) => `${name}: two cases have this name`),
  ];
}

/** Gives what a section registers each of its cases with. `test` is what registers one that runs by itself, or beside others. */
export function owedCases(section: string, test: Registers = plain): Registers {
  const lines = owedIn(rowsOf(join(ROOT, "tests/events/failing.tsv"))).filter((one) => one.section === section);
  const cases: string[] = [];
  // Bun runs no test before all of them are registered, so every case is named by then.
  plain("each line of this section in the list of failing cases names one of its cases, once", () => { expect(linesAmiss(lines, cases)).toEqual([]); });
  return (name, act, limit) => {
    cases.push(name);
    const line = lines.find((one) => one.name === name);
    test(name, line === undefined ? act : () => failsAsOwed(act, line.what), limit);
  };
}
