// What the test of each module of rules needs: the cases of one rule, moments to make them of, and what carries each place of the shell.
import { describe, expect, test } from "bun:test";
import { readFileSync } from "node:fs";
import { join } from "node:path";
import type { ConsultedRule, FactsShape } from "../../payload/ts/core/rule.ts";
import { type Timestamp, timestampAt } from "../../payload/ts/core/time.ts";
import { type List, readLists } from "../../tools/ts/place-lists.ts";
import { ROOT } from "../../tools/ts/sandbox.ts";
import type { Place as ShellPlace } from "../../tools/ts/shell-places.ts";
import { valueOf } from "./value-of.ts";

/** The moment so many seconds after one that is the same in every case. */
export const at = (seconds: number): Timestamp => valueOf(timestampAt(1_800_000_000 + seconds));

export interface RuleCases {
  /** Each case of one rule: what it speaks on, with the facts and words it gives, and what it lets pass. */
  readonly rule: <Input, Facts extends FactsShape>(
    one: ConsultedRule<Input> & { readonly decide: (input: Input) => Facts | null }, word: (facts: Facts) => string,
    speaks: readonly (readonly [string, Input, Facts, readonly string[]])[], passes: readonly (readonly [string, Input])[],
  ) => void;
  /** The names of the rules that have cases. A rule whose cases have a form of their own is added by hand. */
  readonly tried: Set<string>;
}
/** One for each test file, so that no file counts a rule another has tried. */
export function ruleCases(): RuleCases {
  const tried = new Set<string>();
  return {
    tried,
    rule: (one, word, speaks, passes) => {
      tried.add(one.name);
      describe(one.name, () => {
        for (const [what, input, facts, words] of speaks) {
          test(`${one.says}s ${what}`, () => {
            expect(one.consult(input)).toEqual({ rule: one.name, says: one.says, facts });
            for (const each of words) expect(word(facts)).toContain(each);
            expect(word(facts)).not.toMatch(/undefined|null|NaN|\[object/);
          });
        }
        for (const [what, input] of passes) test(`lets pass ${what}`, () => expect(one.consult(input)).toBeNull());
      });
    },
  };
}

// ---- the places of the shell

/** One place of the shell, and what carries it: a rule's name, a reason for none, or the number of a difference. */
export interface Place extends Pick<ShellPlace, "file" | "line"> {
  /** As the list has it: "-" outside any function. */
  readonly fn: string;
  readonly carriedBy: string;
}
/** The places of one list. */
export const placesOf = (list: List): readonly Place[] =>
  (readLists().get(list) ?? []).map((text) => {
    const [file = "", line = "", fn = "", , , carriedBy = ""] = text.split("\t");
    return { file, line: Number(line), fn, carriedBy };
  });

/** How many differences from 2.16.0 stand in their record. */
export const DIFFERENCES = Number(/^Differences: (\d+)$/m.exec(readFileSync(join(ROOT, "rules/differences.md"), "utf8"))?.[1]);

/** Whether words name an entry of that record, as `difference 3` does. */
export function namesDifference(words: string): boolean {
  const [, number] = /^difference ([1-9][0-9]*)$/.exec(words) ?? [];
  return number !== undefined && Number(number) <= DIFFERENCES;
}

/** What is wrong with what carries each of these places. */
export function faultsIn(places: readonly Place[], rules: readonly { readonly name: string }[]): readonly string[] {
  const names = new Set(rules.map(({ name }) => name));
  return places.flatMap(({ file, line, carriedBy }) => {
    const [word = "", ...rest] = carriedBy.split(" ");
    const sound = word === "no-rule" ? rest.length > 2 : word === "difference" ? namesDifference(carriedBy) : rest.length === 0 && names.has(word);
    return sound ? [] : [`${file} ${line}: ${carriedBy === "" ? "nothing carries it" : carriedBy}`];
  });
}
/** Every form of a column that says nothing. */
export const WRONG_CARRIERS = ["", "no-such-rule", "no-rule", "no-rule because", "difference", "difference 0", `difference ${DIFFERENCES + 1}`] as const;
