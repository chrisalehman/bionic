// The core as Claude Code meets it: the protocol on the standard streams of the process, whether or not the rest of the program loads
// and whatever of what it needs is missing. A core that ended would leave Claude with no reason for a blocked call, and Claude Code
// with a failed start that it does not try again for a while. So this one goes on, and answers with the one sentence that says what is wrong.
import { failed, type Result, succeeded } from "../core/result.ts";
import { BIONIC_VERSION, isAtLeast, OLDEST_CLAUDE_CODE } from "../core/version.ts";
import { undecided } from "../events/event-result.ts";
import { EVENT_NAMES, isEventName } from "../events/table.ts";
import { type CannotRun, wordingOfCannotRun } from "../messages/cannot-run.ts";
import { checkBun, unloaded } from "../system/bun.ts";
import { clock } from "../system/clock.ts";
import { writeAnswer } from "./answers.ts";
import { type Answer, type IncomingCall, type Offered, serve, type Service } from "./protocol.ts";

/** What is sent as a version may be any text, and only one in this form is compared or repeated. */
const VERSION = /^\d{1,9}(?:\.\d{1,9}){2}(?:[-+][\w.+-]{1,40})?$/;

/** The rest of the program: what it offers, and how it answers or what it needs and does not have. */
export interface Program {
  readonly offered: Service["offered"];
  /** It is told the version of itself that Claude Code sent, beside each call. */
  readonly answer: Result<(...call: [...Parameters<Service["answer"]>, version: string | null]) => ReturnType<Service["answer"]>, CannotRun>;
}

/** The entrances alone, for a core whose program did not load: an event can be refused in words only where its entrance is there. */
const BARE: readonly Offered[] = EVENT_NAMES.map((name) => ({ name, description: "bionic did not load. This is no tool.", arguments: { type: "object" }, offered: "to-events" }));

/** The answer to any call of a core that cannot run. */
function refused({ tool, id, arguments: given }: IncomingCall, one: CannotRun): Answer {
  const why = wordingOfCannotRun(one);
  return id === null && isEventName(tool) ? { text: writeAnswer(tool, undecided(tool, why), given), failed: false } : { text: why, failed: true };
}

/** Serves the one Claude Code that started this process, until it closes its end. `load` gives the rest of the program, and may fail. */
export async function serveClaudeCode(load: () => Promise<Program>): Promise<void> {
  const loaded: Promise<Result<Program, CannotRun>> = load().then(succeeded, (thrown: unknown) => failed({ why: "not-loaded", ...unloaded(thrown) }));
  const bun = checkBun();
  let harness: string | null = null;

  /** What answers, where the core can run. Bun is asked about first, for an old one may be why the rest does not load. */
  async function ready(): Promise<Program["answer"]> {
    if (!bun.ok) return failed({ why: "old-bun", ...bun.error });
    const program = await loaded;
    if (!program.ok) return program;
    return harness !== null && isAtLeast(harness, OLDEST_CLAUDE_CODE) ? program.value.answer : failed({ why: "old-claude-code", found: harness, oldest: OLDEST_CLAUDE_CODE });
  }
  let unheard = false;
  // With nobody left to hear an answer there is no more to do: the calls in flight are stopped, as at the end of what is sent.
  process.stdout.on("error", () => {
    unheard = true;
    process.stdin.destroy();
  });
  try {
    await serve(process.stdin, (line) => { process.stdout.write(line); }, clock, {
      version: BIONIC_VERSION,
      opened: (version) => { harness = version !== null && VERSION.test(version) ? version : null; },
      // Each tool is offered where it is known, also by a core that will refuse its call, so that Claude reads why.
      offered: async () => {
        const program = await loaded;
        return program.ok ? program.value.offered() : BARE;
      },
      answer: async (call, unwanted) => {
        const answer = await ready();
        return answer.ok ? answer.value(call, unwanted, harness) : refused(call, answer.error);
      },
    });
  } catch (fault) {
    if (!unheard) throw fault;
  }
}
