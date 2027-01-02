// What the shell asked the principal about, the new program asks about, by the same entry, and it asks about nothing the shell let
// through. No guardrail answers that a call may go on unseen: where nothing is to be said, nothing is.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { instead, planted } from "../start/planted.ts";
import { type Answered, command, MERGE, PROJECT, recordingOf, SESSION, STATE } from "./made.ts";
import { isRecorded, NOT_RUN, type Outcome, OWED, recorded, replay, unlisted } from "./run.ts";

type Replayed = Exclude<Outcome, { readonly is: "not-carried" }>;
const isReplayed = (one: Outcome): one is Replayed => one.is !== "not-carried";
const decisions = ({ before, now }: Replayed): readonly [string, string] => [before.decision, now.decision];

const A_MERGE = command("gh pr merge 5 --merge --match-head-commit 0123456789abcdef0123456789abcdef01234567");
const SHOWN = command("gh pr view 5");
const PLAN = ".bionic/docs/plans/wave-01-made.plan.md";
const IN_A_RUN = { [PLAN]: "---\ncanonical_sdlc_version: 15\n---\n", [`${STATE}/engaged-${SESSION}.state`]: `plan=${PROJECT}/${PLAN}\n` };
async function replayed(answers: readonly (readonly [typeof A_MERGE, Answered])[], plugin?: string): Promise<readonly Replayed[]> {
  return (await replay({ recordings: recordingOf(answers), ...(plugin === undefined ? {} : { plugin }) })).filter(isReplayed);
}

describe("ASKS", () => {
  test("a call is the same where both ask by one entry, and fails where one of them asks alone", async () => {
    const found = await replayed([[A_MERGE, MERGE], [SHOWN, "nothing"], [A_MERGE, "nothing"], [SHOWN, MERGE]]);
    expect(found.map((one) => [one.is, ...decisions(one)])).toEqual([
      ["same", "asked", "asked"], ["same", "none", "none"], ["failing", "none", "asked"], ["failing", "asked", "none"],
    ]);
    expect(found[0]?.now.rules).toEqual(["actions-asked"]);
  }, 120_000);

  test("a permission the principal is to give is asked about by both, by the rule for a call that records their word", async () => {
    const permit = command("bash '/p/hooks/session-poker.sh' standing permit 'ship it' --act publishes --on 'npm publish'");
    const [found] = await replayed([[{ ...permit, files: { ...permit.files, ...IN_A_RUN } }, { asked: "Give this permission? (publishes: npm publish, in your words: ship it) It runs once if you approve, and not at all if you decline." }]]);
    expect([found?.is, found?.before.decision, found?.now]).toMatchObject(["same", "asked", { decision: "asked", rules: ["directing-call-asks"] }]);
  }, 120_000);

  test("an entry that asks and is made free fails the call that was asked about", async () => {
    const free = planted({ "ts/domain/permissions/actions.ts": instead('  { name: "merge", class: "permanent", standing: true },\n', "") });
    const found = await replayed([[A_MERGE, MERGE]], free);
    expect(found.map((one) => [one.is, ...decisions(one)])).toEqual([["failing", "asked", "none"]]);
  }, 120_000);

  test.skipIf(!isRecorded)(`every recorded call is asked about by both or by neither, but for those that are listed, and none is allowed${NOT_RUN}`, async () => {
    const all = (await recorded()).filter(isReplayed);
    const asked = all.filter((one) => decisions(one).includes("asked"));
    expect(asked.filter(({ is }) => is === "same").length).toBeGreaterThan(50);
    const names = new Set(asked.map(({ test: file, n }) => `${file} ${String(n)}`));
    expect(unlisted(asked, OWED.filter(([file = "", n = ""]) => names.has(`${file} ${n}`)))).toEqual([]);
    expect(all.filter((one) => decisions(one)[1] === "allowed")).toEqual([]);
  }, 1_800_000);
});
