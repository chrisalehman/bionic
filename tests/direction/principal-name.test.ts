// What the principal types counts as their word only as the whole reply that a question waits for, and only once that question stood in
// front of them. Each prompt is submitted to the plugin as it ships, through the stub, while a question waits in the run's record, and
// each way in which nothing may be recorded stands beside the same world in which the reply is.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { appendFileSync, chmodSync, existsSync, mkdirSync, unlinkSync } from "node:fs";
import { dirname } from "node:path";
import { replyUse } from "../../payload/ts/formats/claims/reply-use.ts";
import { questionOfApproval } from "../../payload/ts/operations/put-to-principal.ts";
import { idOf } from "../formats/samples.ts";
import type { World } from "../start/planted.ts";
import type { ClaudeCode, Heard } from "../stub/claude-code.ts";
import { keptAt } from "../support/recorded-session.ts";
import { digestAt, keepInRun, planAt, RUN, runEntriesOf } from "../support/run-on-disk.ts";
import { configurationAt, headOf, inRun, requirementsAt, runToApprove } from "../support/run-to-approve.ts";
import { ago, ATTENDED, inWorld, keep, MINUTE, PRINT, prompted, requestAt, saidIn } from "../support/submitted-prompt.ts";
import { answer, call, message, type Of, ruled } from "../support/tool-answers.ts";

const LIMIT = 60_000;
type OfRun = ReturnType<typeof runEntriesOf>[number];

// ---- a question that waits

const OTHER_SESSION = "0aaaaaaa-1111-4222-8333-444455556666";
const LONG = "approve step1";
const SHORT = "approve";
/** A session in its third turn, in a run at its beginning whose documents are sound. */
function between(): World {
  const one = runToApprove();
  keep(one, 5 * MINUTE, { kind: "turn-started", turn: 3 });
  return one;
}
interface Waits {
  readonly reply?: string;
  readonly turn?: number;
  readonly replies?: readonly string[];
  /** What the question is about. */
  readonly asked?: Extract<OfRun, { readonly kind: "open-question-asked" }>;
}
const OF_THE_REQUIREMENTS: NonNullable<Waits["asked"]> = {
  kind: "open-question-asked", question: questionOfApproval("step1"), words: "the requirements", about: { is: "approval", approval: "step1", changes: null },
};
const OF_A_DECISION: NonNullable<Waits["asked"]> = {
  kind: "open-question-asked", question: idOf("open-question", "D7"), words: "How deep is the well?", about: { is: "decision", decision: idOf("decision", "D7") },
};
/** The question whether the requirements are right, put in the turn that is under way, or another one. */
function asks(one: World, { reply = "r1", turn = 3, replies = [LONG], asked = OF_THE_REQUIREMENTS }: Waits = {}): World {
  keepInRun(one, ago(5 * MINUTE), [
    asked,
    { kind: "reply-awaited", reply: idOf("reply", reply), turn, digest: digestAt(requirementsAt(one)), replies, sentence: "Are the requirements right?", replyLine: `Reply: ${replies.join(" or ")}` },
  ]);
  return one;
}

// ---- the end of the turn that shows it

type Texts = Pick<Of<"reply-awaited">, "sentence" | "replyLine">;
/** The two texts of a question as the tool that put it asks for them to be shown. */
const whole = ({ sentence, replyLine }: Texts): string => `${sentence}\n\n${replyLine}`;
const DONE = { said: "Done." };
type HowItEnds = Parameters<ClaudeCode["turnEnds"]>[0];
/** Ends the turn on this message, and sees that nothing holds it: a turn that is held goes on. */
async function ends(claude: ClaudeCode, how: HowItEnds): Promise<void> {
  const end = await claude.turnEnds(how);
  expect(end === null ? "lost" : [end.entries, end.held]).toEqual(how === "lost" ? "lost" : [[{ tool: "turn-end", came: "answer" }], false]);
}

// ---- what came of it

/** Every approval, decision or instruction of the run that a typed reply gave. The question it answers is closed beside it. */
const recordedBy = (one: World): readonly OfRun[] => runEntriesOf(one).filter((entry) => entry.kind !== "open-question-closed" && "direction" in entry && entry.direction?.how === "waiting-reply");
const isUsed = (one: World, reply = "r1"): boolean => existsSync(keptAt(one, replyUse.place, { run: RUN, reply }));
const approvedWith = (one: World, said: string, reply = idOf("reply", "r1")): OfRun =>
  ({ kind: "approval-given", of: "step1", documents: [digestAt(requirementsAt(one))], commit: headOf(one), early: false, number: null, direction: { how: "waiting-reply", reply, said } });
/** The one line to the principal, and what the orchestrator is told so that it does not record the same again. */
const TO_PRINCIPAL = message("reply-recorded-notice", { answer: LONG });
const toOrchestrator = (one: World): string => [message("reply-recorded", { answer: LONG }), message("approval-was-given", { of: "step1", commit: headOf(one), amends: false })].join("\n\n");
const notShown = (answer: string): string => ruled("reply-to-a-question-not-shown", { answer });

interface How {
  readonly more?: Readonly<Record<string, unknown>>;
  readonly env?: Readonly<Record<string, string>>;
  /** What happens in the session between the end of the turn and the prompt. */
  readonly before?: (claude: ClaudeCode) => Promise<void>;
}
/**
 * Submits it in this world once the turn has ended on a message that holds every question whole. A prompt of another session comes before
 * both, so that the core has told what it tells at its first.
 */
async function submitted(one: World, prompt: string, { more = {}, env = ATTENDED, before = async () => {} }: How = {}): Promise<Heard> {
  let heard: Heard | null = null;
  await inWorld(one, async (claude) => {
    await prompted(claude, "go on", { session_id: "0bbbbbbb-1111-4222-8333-444455556666" });
    await ends(claude, { said: inRun(one, "reply-awaited").map(whole).join("\n\n") });
    await before(claude);
    heard = await prompted(claude, prompt, more);
  }, env);
  if (heard === null) throw new Error("the prompt was not submitted");
  return heard;
}

describe("PRINCIPAL-NAME", () => {
  describe("an exact reply to a question that stood on the screen", () => {
    for (const [form, typed] of [["in its long form and any letter case", [LONG, "Approve Step1", `${LONG}\n`]], ["in its short form", [SHORT, "APPROVE"]]] as const) test(`is recorded once under the principal's name with the digest of what was put, ${form}`, async () => {
      for (const said of typed) {
        const one = asks(between());
        const heard = saidIn(await submitted(one, said));
        expect([said, recordedBy(one), isUsed(one)]).toEqual([said, [approvedWith(one, said.trimEnd())], true]);
        expect(heard.notices).toEqual([TO_PRINCIPAL]);
        expect(heard.says).toContain(toOrchestrator(one));
      }
    }, LIMIT);
    test("is read in its short form while another question of the run waits for no word of theirs", async () => {
      const one = asks(between());
      keepInRun(one, ago(4 * MINUTE), [{ kind: "open-question-asked", question: idOf("open-question", "q2"), words: "The pump is for later.", about: { is: "carried-forward" } }]);
      await submitted(one, SHORT);
      expect(recordedBy(one)).toEqual([approvedWith(one, SHORT)]);
    }, LIMIT);
    test("is recorded once only: typed again it records nothing more", async () => {
      const one = asks(between());
      await submitted(one, LONG, { before: async (claude) => { await prompted(claude, LONG); } });
      expect(recordedBy(one)).toEqual([approvedWith(one, LONG)]);
    }, LIMIT);
    test("in its long form is read two turns after the question stood there", async () => {
      const one = asks(between());
      await submitted(one, LONG, { before: async (claude) => { for (const _ of [1, 2]) { await prompted(claude); await ends(claude, DONE); } } });
      expect(recordedBy(one)).toEqual([approvedWith(one, LONG)]);
    }, LIMIT);
    test("is read where the turn request that stands is older than two minutes, for that one was lost", async () => {
      const one = asks(between());
      await submitted(one, LONG, { before: async () => { await requestAt(one, 125); } });
      expect(recordedBy(one)).toEqual([approvedWith(one, LONG)]);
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
      "for the short form while another question of the run waits for them": {
        said: SHORT, world: () => {
          const one = asks(between());
          keepInRun(one, ago(4 * MINUTE), [{ kind: "open-question-asked", question: idOf("open-question", "q2"), words: "Which colour?", about: null }]);
          return one;
        },
      },
      "for the short form one turn after its question": { said: SHORT, world: () => asks(between(), { turn: 2 }) },
      "in a session that is not the orchestrator": {
        said: LONG,
        how: (one) => ({ before: async () => { keepInRun(one, ago(0), [{ kind: "orchestrator-named", session: idOf("session", OTHER_SESSION), direction: { how: "typed-command", said: "go on" } }]); } }),
      },
      "in a process started in print mode": { said: LONG, how: () => ({ env: PRINT }) },
      "in a process another session started": { said: LONG, how: () => ({ env: { ...ATTENDED, CLAUDE_PID: "4711" } }) },
      "for a prompt that carries an agent's id": { said: LONG, how: () => ({ more: { agent_id: "a-1" } }) },
      "for the sentence by which the hooks module starts a turn": { said: "The run is waiting for its next action. Take up the pending actions that came with this prompt." },
      "for any prompt while a turn request stands": { said: LONG, how: (one) => ({ before: async () => { await requestAt(one, 5); } }) },
    };
    for (const [what, { said, world = () => asks(between()), how = () => ({}) }] of Object.entries(CASES)) {
      test(what, async () => {
        const one = world();
        // What stands in the run is told at any prompt, so it says what it says to one that is no reply.
        const other = world();
        expect(saidIn(await submitted(one, said, how(one)))).toEqual(saidIn(await submitted(other, "go on", how(other))));
        expect([recordedBy(one), isUsed(one)]).toEqual([[], false]);
      }, LIMIT);
    }
  });

  test("where the use of the reply cannot be kept nothing is recorded, and both are told", async () => {
    const one = asks(between());
    const folder = dirname(keptAt(one, replyUse.place, { run: RUN, reply: "r1" }));
    mkdirSync(dirname(folder), { mode: 0o500 });
    const { says, notices } = saidIn(await submitted(one, LONG));
    expect(recordedBy(one)).toEqual([]);
    expect(says).toStartWith(message("reply-not-recorded", { answer: LONG, fault: `EACCES, at ${folder}` }));
    expect(notices).toEqual([message("reply-not-recorded-notice", { answer: LONG })]);
  }, LIMIT);

  describe("a question that a tool of bionic's put", () => {
    /** Has the tool put its question in a turn, and gives the reply it waits for. The turn goes on. */
    async function puts(one: World, claude: ClaudeCode, tool: "approval_request" | "standing_approve-early" = "approval_request", given: Readonly<Record<string, unknown>> = { name: "step1" }): Promise<Of<"reply-awaited">> {
      await prompted(claude);
      const [words, failed] = await answer(claude, tool, given);
      const [put, ...more] = inRun(one, "reply-awaited");
      if (put === undefined || more.length > 0) throw new Error("the tool put no question, or more than one");
      expect([failed, words.endsWith(whole(put))]).toEqual([false, true]);
      return put;
    }
    test("is answered by the reply its last line asks for, in either form", async () => {
      for (const said of [LONG, SHORT]) {
        const one = between();
        await inWorld(one, async (claude) => {
          const put = await puts(one, claude);
          expect(put.replyLine).toContain(`**${LONG}**`);
          await ends(claude, { said: whole(put) });
          const { says, notices } = saidIn(await prompted(claude, said));
          expect(recordedBy(one)).toEqual([approvedWith(one, said, put.reply)]);
          expect([says.startsWith(toOrchestrator(one)), notices, inRun(one, "open-question-closed").length]).toEqual([true, [TO_PRINCIPAL], 1]);
        });
      }
    }, LIMIT);
    test("is answered by a yes in advance too", async () => {
      const one = between();
      await inWorld(one, async (claude) => {
        const put = await puts(one, claude, "standing_approve-early", { names: ["deploy-window"] });
        const { reply, replies: [said = ""] } = put;
        await ends(claude, { said: whole(put) });
        const { says, notices } = saidIn(await prompted(claude, said));
        expect(recordedBy(one)).toMatchObject([{ kind: "approval-given", of: "deploy-window", early: true, direction: { how: "waiting-reply", reply, said } }]);
        expect(says).toStartWith([message("reply-recorded", { answer: said }), message("early-approval-was-given", { number: 1, of: "deploy-window", tasks: ["T2"] })].join("\n\n"));
        expect(notices).toEqual([message("reply-recorded-notice", { answer: said })]);
      });
    }, LIMIT);

    const SHOWN: Readonly<Record<string, (texts: Texts) => string>> = {
      "spaces at the end of each line": (texts) => whole(texts).replaceAll("\n", "  \n").concat("  "),
      "the other form of the line break": (texts) => whole(texts).replaceAll("\n", "\r\n"),
      "other lines before, between and after": ({ sentence, replyLine }) => ["The page is written.", sentence, "Take your time.", replyLine, "I wait."].join("\n"),
    };
    test.each(Object.entries(SHOWN))("stood on the screen with %s", async (_, lastMessage) => {
      const one = between();
      await inWorld(one, async (claude) => {
        const put = await puts(one, claude);
        expect(lastMessage(put)).not.toBe(whole(put));
        await ends(claude, { said: lastMessage(put) });
        await prompted(claude, LONG);
        expect(recordedBy(one)).toEqual([approvedWith(one, LONG, put.reply)]);
      });
    }, LIMIT);

    /**
     * Nothing is recorded of any of these, whose answer begins with the one wording, and the call of the tool then asks the principal. The
     * short form comes first: one prompt later it is no reply at all.
     */
    async function expectNotRead(one: World, claude: ClaudeCode, forms: readonly string[]): Promise<void> {
      for (const said of forms) {
        const { says, notices } = saidIn(await prompted(claude, said));
        expect([said, says.split(notShown(LONG)).length, says.startsWith(notShown(LONG)), notices]).toEqual([said, 2, true, []]);
      }
      const { before, asked } = await call(claude, "approval_record", { name: "step1" }, "person-no");
      expect([before.decision, asked !== null]).toEqual(["asked", true]);
      expect([recordedBy(one), inRun(one, "approval-given"), inRun(one, "reply-shown")]).toEqual([[], [], []]);
    }
    const NOT_SHOWN: Readonly<Record<string, (texts: Texts) => Exclude<HowItEnds, "lost">>> = {
      "with the question left out": ({ replyLine }) => ({ said: `May I go on?\n\n${replyLine}` }),
      "with its last line left out": ({ sentence }) => ({ said: sentence }),
      "with a word of it changed": ({ sentence, replyLine }) => ({ said: whole({ sentence: sentence.replace("these requirements", "those requirements"), replyLine }) }),
      "with the case of a letter changed": ({ sentence, replyLine }) => ({ said: whole({ sentence: sentence.replace("requirements", "Requirements"), replyLine }) }),
      "with a mark before a line": ({ sentence, replyLine }) => ({ said: whole({ sentence, replyLine: `> ${replyLine}` }) }),
      "with an indent before a line": ({ sentence, replyLine }) => ({ said: whole({ sentence: `  ${sentence}`, replyLine }) }),
      "with other text on its last line": ({ sentence, replyLine }) => ({ said: whole({ sentence, replyLine: `${replyLine} Or wait.` }) }),
      "with its last line before the question": ({ sentence, replyLine }) => ({ said: `${replyLine}\n\n${sentence}` }),
      "before a later tool call, so that the last message is another": () => DONE,
      "and the end of the turn brings no message": () => "without-the-message",
    };
    test.each(Object.entries(NOT_SHOWN))("did not stand on the screen %s, so the reply is not read and the tool asks", async (_, how) => {
      const one = between();
      await inWorld(one, async (claude) => {
        const put = await puts(one, claude);
        expect(how(put)).not.toEqual({ said: whole(put) });
        await ends(claude, how(put));
        await expectNotRead(one, claude, [SHORT, LONG]);
      });
    }, LIMIT);
    test("did not stand on the screen where the end of the turn is lost, and the short form is then no reply to it", async () => {
      const one = between();
      await inWorld(one, async (claude) => {
        await puts(one, claude);
        await ends(claude, "lost");
        expect(saidIn(await prompted(claude, SHORT)).says).not.toContain(notShown(LONG));
        await expectNotRead(one, claude, [LONG]);
      });
    }, LIMIT);

    test("is answered once it stood on the screen at the end of a later turn", async () => {
      const one = between();
      await inWorld(one, async (claude) => {
        const put = await puts(one, claude);
        await ends(claude, DONE);
        await expectNotRead(one, claude, [LONG]);
        await ends(claude, { said: whole(put) });
        await prompted(claude, LONG);
        expect(recordedBy(one)).toEqual([approvedWith(one, LONG, put.reply)]);
      });
    }, LIMIT);
    test("is answered and not answered the same where the core is started again at each step", async () => {
      for (const isShown of [true, false]) {
        const one = between();
        await inWorld(one, async (claude) => {
          const put = await puts(one, claude);
          await claude.endCore();
          await ends(claude, isShown ? { said: whole(put) } : DONE);
          await claude.endCore();
          const { says } = saidIn(await prompted(claude, LONG));
          expect([says.includes(toOrchestrator(one)), says.includes(notShown(LONG))]).toEqual([isShown, !isShown]);
          expect(recordedBy(one)).toEqual(isShown ? [approvedWith(one, LONG, put.reply)] : []);
        });
      }
    }, LIMIT);
  });

  // No operation records a ruling by a typed reply, so both are told that nothing was, and the call of the tool asks at the prompt.
  test("an exact reply to a decision is not read yet, so nothing is recorded, and both are told", async () => {
    const said = "D7: 1";
    const one = asks(between(), { replies: [said, "D7: 2"], asked: OF_A_DECISION });
    const before = runEntriesOf(one).length;
    const { says, notices } = saidIn(await submitted(one, said));
    expect(before).toBeGreaterThan(0);
    expect([runEntriesOf(one).slice(before), isUsed(one)]).toEqual([[{ kind: "reply-shown", reply: idOf("reply", "r1") }], false]);
    expect(says).toStartWith([message("reply-refused", { answer: said }), message("answer-not-read", { answer: said })].join("\n\n"));
    expect(notices).toEqual([message("reply-not-recorded-notice", { answer: said })]);
  }, LIMIT);

  const UNKNOWN: readonly (readonly [what: string, fault: string, takeAway: (one: World) => void])[] = [
    ["the plan is gone", `the plan of the run ${RUN} was taken away while it was read`, (one) => unlinkSync(planAt(one))],
    ["the configuration cannot be read", "the configuration of the project cannot be read, so what it asks is not known", (one) => chmodSync(configurationAt(one), 0o000)],
  ];
  test.each(UNKNOWN)("where %s, what else waits is not known: a reply is said not to be read, and another prompt says nothing of it", async (_, fault, takeAway) => {
    // Gone only once the question stood on the screen, for a turn that cannot read its run is held.
    const without = (one: World): How => ({ before: async () => takeAway(one) });
    const unread = message("prompt-not-read", { fault });
    for (const said of [LONG, SHORT]) {
      const one = asks(between());
      expect([said, saidIn(await submitted(one, said, without(one))).says.startsWith(unread), recordedBy(one), isUsed(one)]).toEqual([said, true, [], false]);
    }
    const other = asks(between());
    expect(saidIn(await submitted(other, "go on", without(other))).says).not.toContain(unread);
  }, LIMIT);

  test("after the document the question names has changed nothing is recorded, and both are told", async () => {
    const one = asks(between());
    appendFileSync(requirementsAt(one), "One more line.\n");
    const { says, notices } = saidIn(await submitted(one, LONG));
    expect(recordedBy(one)).toEqual([]);
    expect(isUsed(one)).toBe(false);
    expect(says).toStartWith([message("reply-refused", { answer: LONG }), ruled("approval-is-of-what-was-put", { of: "step1" })].join("\n\n"));
    expect(notices).toEqual([message("reply-not-recorded-notice", { answer: LONG })]);
  }, LIMIT);
});
