// The entry of the program, which Claude Code starts as the plugin declares it. It reads no argument. What it imports above is what it
// needs to speak; everything else is loaded inside the one catch of `serveClaudeCode`, so that a file that does not load is told of.
import { serveClaudeCode } from "./claude-code/serve.ts";

/** The program's own timers would keep the process once Claude Code has gone, and nobody would be left to end it. So they end with the serving. */
async function run(): Promise<void> {
  const over = new AbortController();
  try {
    await serveClaudeCode(async () => (await import("./claude-code/program.ts")).openProgram(over.signal));
  } finally {
    over.abort();
  }
}
await run();
