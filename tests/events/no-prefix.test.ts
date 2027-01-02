// A command says no word to bionic. The guardrail finds a permission the principal gave beforehand by the action and the thing it is done
// to, and a word that 2.16.0 read in front of a command opens nothing.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import type { Heard } from "../stub/claude-code.ts";
import { idOf } from "../formats/samples.ts";
import { type Entry, PROMPT, saidOf } from "../support/guarded-command.ts";
import { runEntriesOf } from "../support/run-on-disk.ts";

const LIMIT = 60_000;
const PUSH = "git push origin trunk";
const permission: Entry = { kind: "standing-permission-given", permission: idOf("permission", "P1"), action: "push-to-integration-branch", object: PUSH, words: null, direction: PROMPT };
const answer = async (command: string, run: readonly Entry[] = []): Promise<Pick<Heard, "decision" | "reasons" | "input"> & { readonly used: number }> => {
  const { one, heard: { decision, reasons, input } } = await saidOf(command, { run });
  return { decision, reasons, input, used: runEntriesOf(one).filter(({ kind }) => kind === "action-permitted").length };
};

describe("NO-PREFIX", () => {
  test("a command that a permission covers goes on as it is typed", async () => {
    expect(await answer(PUSH, [permission])).toEqual({ decision: "none", reasons: [], input: null, used: 1 });
  }, LIMIT);
  test("the word that named a permission opens nothing: where none covers the command it is asked about as without it", async () => {
    const asked = await answer(PUSH);
    expect(asked).toMatchObject({ decision: "asked", used: 0 });
    for (const word of ["standing.1", "P1"]) expect(await answer(`BIONIC_RULING=${word} ${PUSH}`)).toEqual(asked);
  }, LIMIT);
  test("where one covers the command, a value set in front of it makes it another command, whatever the value is called", async () => {
    for (const name of ["BIONIC_RULING=standing.1", "GIT_TRACE=1"]) expect(await answer(`${name} ${PUSH}`, [permission])).toMatchObject({ decision: "asked", used: 0 });
  }, LIMIT);
  test("the word that kept heavy work on the main thread opens nothing", async () => {
    const refused = await answer("npm test");
    expect(refused.decision).toBe("refused");
    expect(await answer("FARM_OUT_ALLOW=1 npm test")).toEqual(refused);
  }, LIMIT);
});
