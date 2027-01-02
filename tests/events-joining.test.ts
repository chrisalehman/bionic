// The joining of what the rules of one event said into one answer, held to the shell's own rule on every pair of kinds.
import "./preload.ts";
import { beforeAll, describe, expect, test } from "bun:test";
import { writeAnswer } from "../payload/ts/claude-code/answers.ts";
import type { FullAnswer } from "../payload/ts/events/handler.ts";
import { type joined, NOTHING } from "../payload/ts/events/joining.ts";
import { FINAL_BUILD } from "../tools/ts/recorded.ts";
import { comparison } from "./compare/tool.ts";
import { context, plantedProgram, questions, refusals, SILENT } from "./support/planted-rules.ts";

/** The test runner's own, which has no type for what it gives back. */
const containing: (text: string) => unknown = expect.stringContaining;

const KINDS = ["refuses", "asks", "tells", "changes", "nothing"] as const;
type Kind = (typeof KINDS)[number];
type Pair = readonly [Kind, Kind];
const PAIRS: readonly Pair[] = KINDS.flatMap((first) => KINDS.map((second): Pair => [first, second]));

/** What each of two rules says, or the time limit it raises. */
const WORDS = ["the first says this", "the second says that"] as const;
const LIMITS = [1000, 2000] as const;
/** What the event was before anything changed it. */
const INPUT = { command: "ls", timeout: 5 };

/** An answer to an event before a tool call, whoever wrote it. */
interface Seen {
  readonly decision: "deny" | "ask" | null;
  /** The words of the rules in the reason, in the order they stand there. */
  readonly reasons: readonly string[];
  readonly context: readonly string[];
  readonly input: unknown;
}
const inOrder = (text: string): readonly string[] => WORDS.filter((one) => text.includes(one)).sort((a, b) => text.indexOf(a) - text.indexOf(b));
interface Written {
  readonly hookSpecificOutput?: {
    readonly hookEventName: string;
    readonly permissionDecision?: "deny" | "ask";
    readonly permissionDecisionReason?: string;
    readonly additionalContext?: string;
    readonly updatedInput?: unknown;
  };
}
/** `aside` is where the shell puts the context of a refusal, whose own form has no room for it. */
function seen(text: string, aside = ""): Seen {
  const out = text === "" ? undefined : (JSON.parse(text) as Written).hookSpecificOutput;
  return {
    decision: out?.permissionDecision ?? null,
    reasons: inOrder(out?.permissionDecisionReason ?? ""),
    context: inOrder(out?.additionalContext ?? aside.split("\n").filter((line) => !line.startsWith("bionic: ")).join("\n")),
    input: out?.updatedInput ?? null,
  };
}

let join: typeof joined;
beforeAll(async () => {
  ({ joined: join } = await plantedProgram());
});

/** The answer a handler makes of a pair: one list for each kind, in the order of the rules. An answer holds one raised limit, so the later one is what it holds. */
function answerOf(pair: Pair): FullAnswer {
  const of = (kind: Kind): readonly string[] => WORDS.filter((_, i) => pair[i] === kind);
  return { ...SILENT, refusals: refusals(...of("refuses")), questions: questions(...of("asks")), context: context(...of("tells")), raisedTimeLimitMs: LIMITS.findLast((_, i) => pair[i] === "changes") ?? null };
}
const ours = (pair: Pair, fault: Partial<FullAnswer> = {}): Seen => seen(writeAnswer("before-shell-command", join({ ...answerOf(pair), ...fault }), { tool_name: "Bash", tool_input: JSON.stringify(INPUT) }));

describe("JOIN", () => {
  comparison<Pair, Seen>({
    commit: FINAL_BUILD,
    load: ["payload/scripts/lib/loader.sh", "payload/scripts/lib/refuse.sh", "payload/scripts/lib/fold.sh"],
    ask: `
      say() {
        case "$1" in
          refuses) fold_block deny command "$2" "mend it" "$2"; return 2 ;;
          asks) fold_ask "$2"; return 3 ;;
          tells) fold_context "$2"; return 1 ;;
          changes) fold_update_input "$3"; return 1 ;;
          nothing) return 0 ;;
        esac
      }
      FIRST="$1" SECOND="$2" ONE="$3" TWO="$4" CHANGED_ONE="$5" CHANGED_TWO="$6"
      one() { say "$FIRST" "$ONE" "$CHANGED_ONE"; }
      two() { say "$SECOND" "$TWO" "$CHANGED_TWO"; }
      bionic_fold PreToolUse one two`,
    inputs: PAIRS,
    given: (pair) => ({ args: [...pair, ...WORDS, ...LIMITS.map((timeout) => JSON.stringify({ ...INPUT, timeout }))] }),
    read: ({ out, err }) => seen(out, err),
    ours: (pair) => ours(pair),
    // Kept with a refusal beside it, a context would be lost.
    fault: (pair) => ours(pair, pair.includes("refuses") ? { context: [] } : {}),
  });

  test("a refusal stands whatever else was said, in the order of the rules, and takes the question and the change with it", () => {
    const outcome = join({ ...SILENT, refusals: refusals("no, and", "no again"), questions: questions("may it?"), context: context("know this"), raisedTimeLimitMs: 9 });
    const said: readonly unknown[] = [outcome.decision, outcome.reasons, outcome.context, outcome.raisedTimeLimitMs];
    expect(said).toEqual(["refused", ["no, and", "no again"], ["know this"], null]);
  });

  test("with no refusal the questions ask, and the context and the change go with them", () => {
    const outcome = join({ ...SILENT, questions: questions("may it?", "and this?"), context: context("know this"), raisedTimeLimitMs: 9 });
    const said: readonly unknown[] = [outcome.decision, outcome.reasons, outcome.context, outcome.raisedTimeLimitMs];
    expect(said).toEqual(["asked", ["may it?", "and this?"], ["know this"], 9]);
  });

  test("a message that is no rule's goes out as context after the rules' own, and a notice goes out in every case", () => {
    const late = { message: "event-late", facts: { seconds: 7 } } as const;
    const outcome = join({ ...SILENT, context: context("the rule's"), messages: [late], notice: late });
    const said: readonly unknown[] = [outcome.decision, outcome.context, outcome.notice];
    expect(said).toEqual(["none", ["the rule's", containing("within 7 seconds")], containing("within 7 seconds")]);
    expect(join({ ...SILENT, refusals: refusals("no"), notice: late }).notice).not.toBeNull();
  });

  test("what was found goes out as context in the words of its rule, after the rules' own and before the messages, and beside a refusal too", () => {
    const late = { message: "event-late", facts: { seconds: 7 } } as const;
    const found = { message: "landed-task-is-told", facts: { task: "T-9", commit: "a".repeat(40) } } as const;
    for (const more of [{}, { refusals: refusals("no") }]) {
      expect<unknown>(join({ ...SILENT, ...more, context: context("the rule's"), found: [found], messages: [late] }).context).toEqual(["the rule's", containing("task T-9 has landed"), containing("within 7 seconds")]);
    }
  });

  test("what an operation says in an order of its own goes out as context before everything else, each kind in its words, and a refusal in it refuses nothing", () => {
    const late = { message: "event-late", facts: { seconds: 7 } } as const;
    const found = { message: "landed-task-is-told", facts: { task: "T-9", commit: "a".repeat(40) } } as const;
    const [no] = refusals("it was not done");
    if (no === undefined) throw new Error("no refusal was made");
    const outcome = join({ ...SILENT, says: [{ found }, no, late], context: context("the rule's"), messages: [late] });
    const said: readonly unknown[] = [outcome.decision, outcome.reasons, outcome.context];
    expect(said).toEqual(["none", [], [containing("task T-9 has landed"), "it was not done", containing("within 7 seconds"), "the rule's", containing("within 7 seconds")]]);
  });

  test("with nothing said the answer is nothing, and a permission request may be allowed", () => {
    expect(join(SILENT)).toEqual(NOTHING);
    expect(join("allow")).toEqual({ ...NOTHING, decision: "allowed" });
    expect(join({ refusals: [] })).toEqual(NOTHING);
    expect(join({ refusals: refusals("no") }).decision).toBe("refused");
  });
});
