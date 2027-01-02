// The list of the cases that fail because a handler is at fault: a listed case must fail as its line says, and no line outlives its case.
import "./preload.ts";
import { expect, test } from "bun:test";
import { failsAsOwed, linesAmiss, type Owed, owedIn } from "./support/owed-cases.ts";

const line = (name: string): Owed => ({ section: "AGAIN", name, what: "deny" });

test("a listed case is let fail in the way its line says, and may neither pass nor fail in another", async () => {
  const fails = (said: unknown) => () => Promise.reject(said);
  await failsAsOwed(fails(new Error("\u001B[31mit says \u001B[1mdeny\u001B[0m and more")), "says deny and");
  await failsAsOwed(async () => { expect("none").toBe("deny"); }, "Expected: \"deny\"");
  await expect(failsAsOwed(() => Promise.resolve(), "deny")).rejects.toThrow("no longer fails");
  await expect(failsAsOwed(fails(new Error("no such file")), "deny")).rejects.toThrow("fails otherwise than it is listed, which is with: deny\n\nno such file");
  await expect(failsAsOwed(fails("cut off"), "deny")).rejects.toThrow("cut off");
});

test("a line names one case of its section, and once", () => {
  expect(linesAmiss([line("one")], ["one", "two", "two"])).toEqual([]);
  expect(linesAmiss([line("gone"), line("one"), line("one"), line("two")], ["one", "two", "two"])).toEqual(["gone: no case has this name", "one: is listed twice", "two: two cases have this name"]);
});

test("a line of another form ends the reading", () => {
  const cells = ["AGAIN", "before-file-write", "one", "T1", "deny"];
  expect(owedIn([cells])).toEqual([line("one")]);
  for (const wrong of [cells.slice(0, 4), [...cells, "more"], cells.with(4, ""), cells.with(3, "")]) expect(() => owedIn([wrong])).toThrow("no line of the list of failing cases");
});
