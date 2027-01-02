// What a fresh model is asked and how its answer is read, beside the shell. The words were measured, so the two are the same to the byte.
import "../preload.ts";
import { describe } from "bun:test";
import { FRESH_MODEL } from "../../payload/ts/claude-code/fresh-model.ts";
import { answerRead } from "../../payload/ts/domain/steps/opinion-answer.ts";
import type { OpinionQuestion } from "../../payload/ts/domain/steps/opinions.ts";
import { questionInWords } from "../../payload/ts/messages/second-opinion.ts";
import { FINAL_BUILD } from "../../tools/ts/recorded.ts";
import { idOf } from "../formats/samples.ts";
import { comparison } from "./tool.ts";

const SHELL = { commit: FINAL_BUILD, load: ["payload/scripts/lib/opinion.sh"] };
/** The shell takes each text by `$(…)`, which leaves out the empty lines at its end. */
const taken = (text: string): string => text.replace(/\n+$/, "");

describe("the question", () => {
  const ODD = 'it\'s "quoted", $HOME and `x`\\ end\nsecond line\tand é · “so”';
  const DESIGN = { of: "design", code: null, design: `${ODD}\n\n`, requirements: "AC-1: it holds.\n", change: null } as const;
  const changed = (open: string | null, kept: readonly { readonly objection: string; readonly because: string }[]): OpinionQuestion => ({ ...DESIGN, change: { changed: "- one\n+ two", open, kept } });
  const argsOf = (question: OpinionQuestion): readonly string[] => {
    if (question.of === "call") return [question.cause, question.decided, question.belongs];
    if (question.of === "change") return ["--change", taken(question.change.raw)];
    const texts = [taken(question.design), taken(question.requirements ?? "They stand in the design below.")];
    return question.change === null ? ["--design", ...texts]
      : ["--design-change", ...texts, question.change.changed, question.change.open ?? "", ...question.change.kept.flatMap(({ objection, because }) => [objection, because])];
  };
  const CODE = { project: "/project", commit: idOf("commit", "0".repeat(40)) };
  const inputs: readonly OpinionQuestion[] = [
    { of: "call", cause: ODD, decided: "one cut, no bound", belongs: "payload/a.ts" }, { of: "call", cause: "", decided: "\\$`\"", belongs: "\u0001 and </design>" },
    DESIGN, { ...DESIGN, requirements: null }, { ...DESIGN, design: "" },
    changed(null, []), changed("1. It leaks.", []), changed(null, [{ objection: "It leaks.", because: "The clay holds." }]),
    changed("1. It leaks.", [{ objection: "It leaks.", because: "The clay holds." }, { objection: "It is deep.", because: ODD }]),
    { of: "change", code: CODE, change: { raw: `a message\n\ndiff --git a/a b/a\n-${ODD}\n+two\n` } }, { of: "change", code: CODE, change: { raw: "" } },
  ];
  const ours = (question: OpinionQuestion): string => questionInWords(question, FRESH_MODEL.asReported).raw;
  comparison({
    ...SHELL, ask: 'opinion_prompt "$@"', inputs, given: (question) => ({ args: argsOf(question) }), read: ({ out }) => out, ours,
    fault: (question) => ours(question).replace("You have no stake in it.", "You have no stake in it. Be brief."),
  });
});

describe("the answer", () => {
  const SEEN = '"searched": [{"for": "a", "nearest": "lib/a.sh:12 waived", "same": true}, {"for": "b", "nearest": "none", "same": true}, {"for": "c", "nearest": "b.ts:3", "same": false}, 7, {"nearest": "c.ts:4\\n", "same": true}]';
  const answers: readonly string[] = [
    '{"ok": true}', '{"ok": false, "reason": "It leaks."}', '{"ok": false}', '{"ok": false, "reason": null}', '{"ok": false, "reason": ["one", {"two": 2}]}', '{"ok": "true"}', "", "no answer", "{", "}{",
    `I read {the code} first.\n\n\`\`\`json\n{"ok": false, "reason": "1. It builds {waived} again.\\n2.\\tIt leaves the cause.  ", ${SEEN}}\n\`\`\`\nNothing else {was} run.`,
    `{"ok": true, ${SEEN}}`, 'The form {"ok": true} would fit; this is not one.\n{"ok": false, "reason": "No."}', '{"ok": false, "reason": "No."}\nOr {"ok": true}?', '{"ok": false, "reason": "a", "in": {"ok": true}}',
    '{"all": {"ok": true}}', '[{"ok": true}]', '{"ok": false, "searched": "a.ts:1"}', '{"ok": false, "searched": [{"nearest": 5, "same": true}, {"nearest": ":9", "same": true}]}', '{"ok": true} } }', '{ { {"ok": true}',
  ];
  const inputs = [
    ...answers.map((result) => JSON.stringify({ type: "result", result, total_cost_usd: 0.5 })),
    "", "Error: not JSON at all\n", "{}", '{"result": 5}', '[{"result": "{\\"ok\\": true}"}]', '{"ok": true}',
  ];
  type Read = readonly [answer: string, reason: string, stands: string];
  const NONE: Read = ["none", "unreadable reply", ""];
  const ours = (printed: string): Read => {
    const words = FRESH_MODEL.answerIn({ raw: printed });
    const read = words === null ? null : answerRead(words);
    return read === null ? NONE : [read.result === "agrees" ? "pass" : "object", read.reason, read.stands ?? ""];
  };
  comparison({
    ...SHELL, ask: 'jq -Rrs "$_OPINION_READ"', inputs, given: (input) => ({ input }),
    read: ({ out }): Read => { const [answer = "", reason = "", , stands = ""] = out.replace(/\n$/, "").split("\u001f"); return [answer, reason, stands]; },
    ours, fault: (printed): Read => { const [answer, reason, stands] = ours(printed); return [answer === "none" ? "pass" : answer, reason, stands]; },
  });
});
