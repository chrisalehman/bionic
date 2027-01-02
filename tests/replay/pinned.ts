// Loaded into the core before anything of it, where recorded calls are put to it. The program takes its time from nowhere but the system,
// and says the words of a rule and not its name. So here the second of the call that is asked about stands still in the system's place,
// and each rule that refused or asked is noted by its name. Nothing of the program is changed, and what ships loads no such file.
import { appendFileSync, readFileSync } from "node:fs";
import { join } from "node:path";
import type { AnswerTo, Course, Handlers, NotBuilt } from "../../payload/ts/events/handler.ts";
import type { EventName } from "../../payload/ts/events/table.ts";

/** The name, in the core's environment, of the folder in which the replay and the core tell each other of a call. */
export const ASKED_IN = "BIONIC_REPLAY_ASKED_IN";
/** The file there that holds the recorded second. It is read each time, for one core is asked about many calls. */
export const SECOND = "second";
/** The file there that gets a line from each handler, before its answer goes out. */
export const NOTED = "noted";
export type Noted = { readonly refused: readonly string[]; readonly asked: readonly string[] } | { readonly failed: string };

type Answer = AnswerTo<EventName> | NotBuilt;
type AnyCourse = Course<Answer>;

const folder = process.env[ASKED_IN];
if (folder !== undefined) {
  Date.now = () => Number(readFileSync(join(folder, SECOND), "utf8")) * 1000;
  const loaded: { readonly HANDLERS: Handlers } = await import(`${process.env["CLAUDE_PLUGIN_ROOT"] ?? ""}/ts/events/handlers.ts`);
  const note = (one: Noted): void => { appendFileSync(join(folder, NOTED), `${JSON.stringify(one)}\n`); };
  const named = (rules: readonly { readonly rule: string }[]): readonly string[] => rules.map(({ rule }) => rule);
  const say = (answer: Answer): void => {
    if (typeof answer !== "string") note({ refused: named(answer.refusals), asked: named("questions" in answer ? answer.questions : []) });
  };
  for (const [name, handler] of Object.entries(loaded.HANDLERS)) {
    const noting = async (input: never, course: AnyCourse): Promise<Answer> => {
      try {
        const answer = await handler(input, { ...course, refused: (one: Answer) => { say(one); course.refused(one); } });
        say(answer);
        return answer;
      } catch (error) {
        // Claude Code is told that the handler failed, and not of what.
        note({ failed: String(error) });
        throw error;
      }
    };
    Object.assign(loaded.HANDLERS, { [name]: noting });
  }
}
