// Loaded into the core before anything of it, where recorded calls are put to it. The program takes its time from nowhere but the system,
// and says the words of a rule and not its name. So here the second of the call that is asked about stands still in the system's place,
// and each rule that refused or asked is noted by its name. Nothing of the program is changed, and what ships loads no such file.
import { appendFileSync, readFileSync } from "node:fs";
import { join } from "node:path";
import type { Handlers } from "../../payload/ts/events/handler.ts";

/** The name, in the core's environment, of the folder in which the replay and the core tell each other of a call. */
export const ASKED_IN = "BIONIC_REPLAY_ASKED_IN";
/** The file there that holds the recorded second. It is read each time, for one core is asked about many calls. */
export const SECOND = "second";
/** The file there that gets a line from each handler, before its answer goes out. */
export const NOTED = "noted";
export type Noted = { readonly refused: readonly string[]; readonly asked: readonly string[] } | { readonly failed: string };

const folder = process.env[ASKED_IN];
if (folder !== undefined) {
  Date.now = () => Number(readFileSync(join(folder, SECOND), "utf8")) * 1000;
  const { HANDLERS } = (await import(`${process.env["CLAUDE_PLUGIN_ROOT"] ?? ""}/ts/events/handlers.ts`)) as { readonly HANDLERS: Handlers };
  const note = (one: Noted): void => { appendFileSync(join(folder, NOTED), `${JSON.stringify(one)}\n`); };
  const say = (answer: unknown): void => {
    if (typeof answer !== "object" || answer === null) return;
    const { refusals = [], questions = [] } = answer as { readonly refusals?: readonly { readonly rule: string }[]; readonly questions?: readonly { readonly rule: string }[] };
    note({ refused: refusals.map(({ rule }) => rule), asked: questions.map(({ rule }) => rule) });
  };
  const handlers = HANDLERS as unknown as Record<string, (input: unknown, course: { readonly refused: (answer: unknown) => void }) => Promise<unknown>>;
  for (const [name, handler] of Object.entries(handlers)) {
    handlers[name] = async (input, course) => {
      try {
        const answer = await handler(input, { ...course, refused: (one) => { say(one); course.refused(one); } });
        say(answer);
        return answer;
      } catch (error) {
        // Claude Code is told that the handler failed, and not of what.
        note({ failed: String(error) });
        throw error;
      }
    };
  }
}
