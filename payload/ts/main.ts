// The entry of the program, which Claude Code starts as the plugin declares it. It reads no argument. What it imports above is what it
// needs to speak; everything else is loaded inside the one catch of `serveClaudeCode`, so that a file that does not load is told of.
import { serveClaudeCode } from "./claude-code/serve.ts";
import { clock } from "./system/clock.ts";

await serveClaudeCode(async () => {
  const [{ answerEntrance }, { ENTRANCES }, { HANDLERS }] = await Promise.all([import("./claude-code/events-in.ts"), import("./claude-code/list-source.ts"), import("./events/handlers.ts")]);
  return { offered: async () => ENTRANCES, answer: (call, unwanted) => answerEntrance(call, HANDLERS, clock, unwanted) };
});
