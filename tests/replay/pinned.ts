// Loaded into the core before anything of it, where recorded calls are put to it. The program takes its time from nowhere but the system,
// and says the words of a rule and not its name. So here the second of the call that is asked about stands still in the system's place,
// and each rule that refused or asked is noted by its name. What the machine is busy with is given too, for a heavy command is refused on a
// full one: it is the calm machine the recorder's own stand-ins told the shell of. Nothing else of the program is changed, and what ships
// loads no such file.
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

/** The program's file on the load of the machine, with each of its measures answered at once. One that it no longer has ends the core. */
function calm(text: string): string {
  const measures = [
    ["export async function measureCoresInUse(", "return succeeded({ at: clock.now(), cores: 1, overSeconds: 0 });"],
    ["export async function memoryInUse(", "return 10;"],
    ["export async function coresOfTheMachine(", "return 16;"],
  ] as const;
  return measures.reduce((changed, [begins, answer]) => {
    const body = changed.indexOf(" {\n", changed.indexOf(begins));
    if (!changed.includes(begins) || body === -1) throw new Error(`the program measures its machine otherwise: ${begins}`);
    return `${changed.slice(0, body)} {\n  ${answer}\n${changed.slice(body + 3)}`;
  }, text);
}
type Answer = AnswerTo<EventName> | NotBuilt;
type AnyCourse = Course<Answer>;

const folder = process.env[ASKED_IN];
if (folder !== undefined) {
  const root = process.env["CLAUDE_PLUGIN_ROOT"] ?? "";
  Bun.plugin({
    name: "a calm machine",
    setup: (build) => {
      build.onLoad({ filter: /\/ts\/system\/load\.ts$/ }, ({ path }) => ({ loader: "ts", contents: calm(readFileSync(path, "utf8")) }));
    },
  });
  Date.now = () => Number(readFileSync(join(folder, SECOND), "utf8")) * 1000;
  const loaded: { readonly HANDLERS: Handlers } = await import(`${root}/ts/events/handlers.ts`);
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
