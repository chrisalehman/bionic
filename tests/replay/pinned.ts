// Loaded into the core before anything of it, where a recorded call is put to it. The program takes its time from nowhere but the
// system, and says the words of a rule and not its name. So here the recorded second stands still in the system's place, and each rule
// that refused or asked is named on the standard error. Nothing of the program is changed, and what ships loads no such file.
import type { Handlers } from "../../payload/ts/events/handler.ts";

/** What begins a line that names rules. */
export const NAMES = "rules of this answer: ";
/** What begins the lines on a handler that failed, which Claude Code is told nothing of. */
export const FAULT = "the handler failed: ";
/** The name of the recorded second in the core's environment. */
export const SECOND = "BIONIC_REPLAY_SECOND";

const second = process.env[SECOND];
if (second !== undefined) {
  const still = Number(second) * 1000;
  Date.now = () => still;
  const { HANDLERS } = (await import(`${process.env["CLAUDE_PLUGIN_ROOT"] ?? ""}/ts/events/handlers.ts`)) as { readonly HANDLERS: Handlers };
  const say = (answer: unknown): void => {
    if (typeof answer !== "object" || answer === null) return;
    const { refusals = [], questions = [] } = answer as { readonly refusals?: readonly { readonly rule: string }[]; readonly questions?: readonly { readonly rule: string }[] };
    process.stderr.write(`${NAMES}${JSON.stringify({ refused: refusals.map(({ rule }) => rule), asked: questions.map(({ rule }) => rule) })}\n`);
  };
  const handlers = HANDLERS as unknown as Record<string, (input: unknown, course: { readonly refused: (answer: unknown) => void }) => Promise<unknown>>;
  for (const [name, handler] of Object.entries(handlers)) {
    handlers[name] = async (input, course) => {
      try {
        const answer = await handler(input, { ...course, refused: (one) => { say(one); course.refused(one); } });
        say(answer);
        return answer;
      } catch (error) {
        process.stderr.write(`${FAULT}${error instanceof Error ? (error.stack ?? error.message) : String(error)}\n`);
        throw error;
      }
    };
  }
}
