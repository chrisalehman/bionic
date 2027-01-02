// The file of a tool call, held to what is taken from it: who called, from where, for which run, and what the principal was asked. What holds for
// every format is in formats.test.ts and unread.test.ts.
import "../../preload.ts";
import { describe, expect, test } from "bun:test";
import { failed, type Result, succeeded } from "../../../payload/ts/core/result.ts";
import { type NotRead, read } from "../../../payload/ts/formats/format.ts";
import { toolCall, type ToolCallFile } from "../../../payload/ts/formats/records/tool-call.ts";
import { bytesOf, idOf, objectOf, samplesOf, textOf } from "../samples.ts";

/** What each sample says, by the name of its file. */
const samples = new Map(samplesOf(toolCall).map(({ file, bytes }) => [file, objectOf(JSON.parse(textOf(bytes)) as unknown)]));
const readIn = (file: string, change: Readonly<Record<string, unknown>> = {}) => {
  const said = samples.get(file);
  if (said === undefined) throw new Error(`no sample ${file}`);
  return read(toolCall, succeeded(bytesOf(JSON.stringify({ ...said, ...change }))));
};
function valueIn(file: string): ToolCallFile {
  const call = readIn(file);
  if (!call.ok || !call.value.found) throw new Error(`the sample ${file} does not read`);
  return call.value.value;
}
const damaged = (member: string): Result<never, NotRead> => failed({ why: "damaged", format: "tool-call", how: "wrong-shape", member });

const session = idOf("session", "0b5f8f0e-7d1c-4a57-9a53-1f0f5d0c6a11");
const run = idOf("run", "wave-02-payments");

describe("CALL-FILE", () => {
  test("it holds the session, the agent or that there was none, the run or that there was none, the tool, the folder and what was answered", () => {
    expect(valueIn("tool-call.json")).toMatchObject({ session, agent: null, run, tool: "task_land", folder: "/work/shop", answer: { is: "no-objection" } });
    expect(valueIn("tool-call.question.json")).toMatchObject({ session, agent: null, run: null, tool: "run_bind", folder: "/work/shop", answer: { is: "question", moves: { run, from: "6a7d1e0f-1111-4222-8333-444455556666" } } });
    expect(valueIn("tool-call.question-of-no-move.json")).toMatchObject({ run, tool: "release_approve", answer: { is: "question", question: "Release version 2.4.0?", moves: null } });
    expect(valueIn("tool-call.refusal.json")).toMatchObject({ session, agent: { id: "a7f3c21", type: "bionic:implementor" }, run, tool: "task_land", answer: { is: "refusal", rules: ["orchestrator-only"] } });
  });

  test("a file that does not say who called is damaged, and never one of the main thread", () => {
    for (const file of samples.keys()) {
      expect(readIn(file, { agent: null })).toMatchObject({ ok: true, value: { found: true, value: { agent: null } } });
      expect(readIn(file, { agent: undefined })).toEqual(damaged("agent"));
      expect(readIn(file, { agent: "" })).toEqual(damaged("agent"));
      expect(readIn(file, { agent: { type: "bionic:implementor" } })).toEqual(damaged("agent.id"));
      // A field the harness left out arrives as empty text.
      expect(readIn(file, { agent: { id: "", type: "" } })).toEqual(damaged("agent.id"));
      expect(readIn(file, { session: "" })).toEqual(damaged("session"));
      expect(readIn(file, { run: undefined })).toEqual(damaged("run"));
    }
  });

  test("a file that says the principal was asked and not what is damaged, so its claim is no yes", () => {
    const asked = (question: unknown, moves: unknown = null) => readIn("tool-call.question.json", { answer: { is: "question", question, moves } });
    expect(asked("Release version 2.5.0?")).toMatchObject({ ok: true, value: { value: { answer: { question: "Release version 2.5.0?" } } } });
    for (const none of [undefined, null, "", " \n"]) expect(asked(none)).toEqual(damaged("answer.question"));
  });

  test("a file that does not say from where a file is named, or whether a move was asked about, is damaged", () => {
    expect(readIn("tool-call.json", { folder: "/work/other" })).toMatchObject({ ok: true, value: { value: { folder: "/work/other" } } });
    for (const folder of [undefined, null, "", "work/shop"]) expect(readIn("tool-call.json", { folder })).toEqual(damaged("folder"));
    const moving = (moves: unknown) => readIn("tool-call.question.json", { answer: { is: "question", question: "May it?", moves } });
    expect(moving({ run, from: session })).toMatchObject({ ok: true, value: { value: { answer: { moves: { run, from: session } } } } });
    expect([moving(undefined), moving({ run }), moving({ run: "", from: session })]).toEqual([damaged("answer.moves"), damaged("answer.moves.from"), damaged("answer.moves.run")]);
  });
});
