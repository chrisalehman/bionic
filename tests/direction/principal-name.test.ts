// What the principal types counts as their word only as the whole reply that a question waits for, and only once that question stood in
// front of them. Each prompt is submitted to the plugin as it ships, through the stub, while a question waits in the run's record, and
// each way in which nothing may be recorded stands beside the same world in which the reply is.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { appendFileSync, existsSync, readFileSync } from "node:fs";
import { digestOf } from "../../payload/ts/core/text/digest.ts";
import { replyUse } from "../../payload/ts/formats/claims/reply-use.ts";
import { wordingOfRule } from "../../payload/ts/messages/rule.ts";
import { idOf } from "../formats/samples.ts";
import type { World } from "../start/planted.ts";
import type { ClaudeCode, Heard } from "../stub/claude-code.ts";
import { keptAt } from "../support/recorded-session.ts";
import { keepInRun, planAt, RUN, runEntriesOf } from "../support/run-on-disk.ts";
import { ago, ATTENDED, between, inWorld, keep, message, MINUTE, NOTHING, prompted, requestAt, saidIn, saying } from "../support/submitted-prompt.ts";

const LIMIT = 60_000;
type OfRun = ReturnType<typeof runEntriesOf>[number];

// ---- a question that waits

const OTHER_SESSION = "0aaaaaaa-1111-4222-8333-444455556666";
const LONG = "approve plan";
const SHORT = "approve";
const digestOfPlan = (one: World) => digestOf(new Uint8Array(readFileSync(planAt(one))));
interface Waits {
  readonly reply?: string;
  readonly turn?: number;
  readonly replies?: readonly string[];
  readonly shown?: boolean;
}
/** The question whether the plan may be built, put in the turn that ended last, or another one. */
function asks(one: World, { reply = "r1", turn = 3, replies = [LONG], shown = true }: Waits = {}): World {
  const id = idOf("reply", reply);
  const waiting: readonly OfRun[] = [
    { kind: "reply-awaited", reply: id, turn, digest: digestOfPlan(one), replies, sentence: "May the plan be built?", replyLine: `Reply: ${replies.join(" or ")}` }, ...(shown ? [{ kind: "reply-shown", reply: id } as const] : []),
  ];
  keepInRun(one, ago(5 * MINUTE), waiting);
  return one;
}

// ---- what came of it

/** Every entry of the run under the principal's name that a typed reply gave. */
const recordedBy = (one: World): readonly OfRun[] => runEntriesOf(one).filter((entry) => "direction" in entry && entry.direction?.how === "waiting-reply");
const isUsed = (one: World, reply = "r1"): boolean => existsSync(keptAt(one, replyUse.place, { run: RUN, reply }));
const approvedWith = (one: World, said: string): OfRun =>
  ({ kind: "approval-given", of: "plan", documents: [digestOfPlan(one)], commit: null, early: false, direction: { how: "waiting-reply", reply: idOf("reply", "r1"), said } });
/** The one line to the principal, and what the orchestrator is told so that it does not record the same again. */
const TO_PRINCIPAL = message({ message: "reply-recorded-notice", facts: { answer: LONG } });
const TO_ORCHESTRATOR = message({ message: "reply-recorded", facts: { answer: LONG } });
const notShown = (answer: string): string => wordingOfRule({ rule: "reply-to-a-question-not-shown", facts: { answer } });

interface How {
  readonly more?: Readonly<Record<string, unknown>>;
  readonly env?: Readonly<Record<string, string>>;
  /** What happens in the session before the prompt. */
  readonly before?: (claude: ClaudeCode) => Promise<void>;
}
/** Submits it in this world, after a prompt of another session, so that the core has told what it tells at its first. */
async function submitted(one: World, prompt: string, { more = {}, env = ATTENDED, before = async () => {} }: How = {}): Promise<Heard> {
  let heard: Heard | null = null;
  await inWorld(one, async (claude) => {
    await prompted(claude, "go on", { session_id: "0bbbbbbb-1111-4222-8333-444455556666" });
    await before(claude);
    heard = await prompted(claude, prompt, more);
  }, env);
  if (heard === null) throw new Error("the prompt was not submitted");
  return heard;
}

describe("§ PRINCIPAL-NAME", () => {
  describe("an exact reply to a question that stood on the screen", () => {
    test("is recorded once under the principal's name with the digest of what was put, in either form and any letter case", async () => {
      for (const said of [LONG, SHORT, "Approve Plan", `${LONG}\n`]) {
        const one = asks(between());
        const heard = saidIn(await submitted(one, said));
        expect([said, recordedBy(one), isUsed(one)]).toEqual([said, [approvedWith(one, said.trimEnd())], true]);
        expect(heard.notices).toEqual([TO_PRINCIPAL]);
        expect(heard.says).toContain(TO_ORCHESTRATOR);
      }
    }, LIMIT);
    test("is recorded once only: typed again it records nothing more", async () => {
      const one = asks(between());
      await submitted(one, LONG, { before: async (claude) => { await prompted(claude, LONG); } });
      expect(recordedBy(one)).toEqual([approvedWith(one, LONG)]);
    }, LIMIT);
    test("in its long form is read two turns after the question stood there", async () => {
      const one = asks(between(), { turn: 1 });
      await submitted(one, LONG);
      expect(recordedBy(one)).toEqual([approvedWith(one, LONG)]);
    }, LIMIT);
    test("is read the same by a core that was started again in between", async () => {
      const one = asks(between());
      await submitted(one, SHORT, { before: (claude) => claude.endCore() });
      expect(recordedBy(one)).toEqual([approvedWith(one, SHORT)]);
    }, LIMIT);
    test("is read where the turn request that stands is older than two minutes, for that one was lost", async () => {
      const one = asks(between());
      await submitted(one, LONG, { before: async () => { await requestAt(one, 125); } });
      expect(recordedBy(one)).toEqual([approvedWith(one, LONG)]);
    }, LIMIT);
  });

  describe("the same reply to a question that did not", () => {
    test("records nothing in either form, and the orchestrator is told so in the one wording", async () => {
      for (const said of [LONG, SHORT]) {
        const one = asks(between(), { shown: false });
        expect([said, saidIn(await submitted(one, said))]).toEqual([said, saying(notShown(LONG))]);
        expect([recordedBy(one), isUsed(one)]).toEqual([[], false]);
      }
    }, LIMIT);
    test("says the same after the core was started again", async () => {
      const one = asks(between(), { shown: false });
      const { says } = saidIn(await submitted(one, LONG, { before: (claude) => claude.endCore() }));
      expect(says).toContain(notShown(LONG));
      expect(recordedBy(one)).toEqual([]);
    }, LIMIT);
  });

  describe("nothing is recorded, and nothing said of it,", () => {
    const CASES: Readonly<Record<string, { readonly said: string; readonly world?: () => World; readonly how?: (one: World) => How }>> = {
      "for a reply in other words": { said: "yes, build it" },
      "for an exact reply after a line of other text, as what an agent sent stands in T3 Code": { said: `From another agent:\n${LONG}` },
      "for an exact reply before other text": { said: `${LONG} and hurry` },
      "for an exact reply with a space before it": { said: ` ${LONG}` },
      "for the short form while two questions wait": { said: SHORT, world: () => asks(asks(between()), { reply: "r2", replies: ["D7: 1", "D7: 2"] }) },
      "for the short form while a question of another kind is open": {
        said: SHORT, world: () => {
          const one = asks(between());
          keep(one, 4 * MINUTE, { kind: "open-question-asked", question: idOf("open-question", "q1"), words: "Which colour?" });
          return one;
        },
      },
      "for the short form one turn after its question": { said: SHORT, world: () => asks(between(), { turn: 2 }) },
      "in a session that is not the orchestrator": {
        said: LONG, world: () => {
          const one = asks(between());
          keepInRun(one, ago(4 * MINUTE), [{ kind: "orchestrator-named", session: idOf("session", OTHER_SESSION), direction: { how: "typed-command", said: "go on" } }]);
          return one;
        },
      },
      "in a process started in print mode": { said: LONG, how: () => ({ env: { CLAUDE_CODE_ENTRYPOINT: "sdk-cli", CLAUDE_CODE_SESSION_ATTENDED: "0" } }) },
      "in a process another session started": { said: LONG, how: () => ({ env: { ...ATTENDED, CLAUDE_PID: "4711" } }) },
      "for a prompt that carries an agent's id": { said: LONG, how: () => ({ more: { agent_id: "a-1" } }) },
      "for the sentence by which the hooks module starts a turn": { said: "The run is waiting for its next action. Take up the pending actions that came with this prompt." },
      "for any prompt while a turn request stands": { said: LONG, how: (one) => ({ before: async () => { await requestAt(one, 5); } }) },
    };
    for (const [what, { said, world = () => asks(between()), how = () => ({}) }] of Object.entries(CASES)) {
      test(what, async () => {
        const one = world();
        expect(saidIn(await submitted(one, said, how(one)))).toEqual(NOTHING);
        expect([recordedBy(one), isUsed(one)]).toEqual([[], false]);
      }, LIMIT);
    }
  });

  test("after the document the question names has changed nothing is recorded, and both are told", async () => {
    const one = asks(between());
    appendFileSync(planAt(one), "One more line.\n");
    const { says, notices } = saidIn(await submitted(one, LONG));
    expect(recordedBy(one)).toEqual([]);
    expect(says).not.toContain(TO_ORCHESTRATOR);
    expect([says === "", notices]).toEqual([false, [message({ message: "reply-not-recorded-notice", facts: { answer: LONG } })]]);
  }, LIMIT);
});
