// The one file Claude Code loads into itself. It starts a turn in an idle session, which the core cannot do from outside.
// It imports nothing, types included: with a file of the program's in it, a change there could keep it from loading, and nothing would
// say so. For the same reason it holds no rule: a file that does not load refuses nothing.

/** All that is ever submitted. Claude takes a prompt as somebody speaking to it, so the words are this file's and no other file's. */
const SENTENCE = "The run is waiting for its next action. Take up the pending actions that came with this prompt.";

const BETWEEN_LOOKS_MS = 5000;

/** What this file uses of all that Claude Code hands over with an event, by Claude Code's own names. */
interface Harness {
  readonly session: { readonly id: () => Promise<string>; readonly root: () => Promise<string> };
  readonly fs: { readonly stat: (path: string) => Promise<{ readonly mtimeMs: number }> };
  readonly clock: { readonly every: (ms: number, look: () => void) => unknown };
  readonly prompt: { readonly submit: (prompt: { readonly text: string }) => Promise<unknown> };
}
type Handler = <Input, Result>($: Harness, input: Input, next: (input: Input) => Promise<Result>) => Promise<Result>;

export function register(on: (event: "session.start", handler: Handler) => unknown): void {
  on("session.start", async ($, input, next) => {
    const started = await next(input);
    // The core keeps its store where the session started, wherever the session goes from there. Its id can change while it runs.
    const root = await $.session.root();
    // A request stands until the turn it asked for takes it away, so the time it was written tells one from the next. What it holds
    // is never read.
    let heard: number | null = null;
    $.clock.every(BETWEEN_LOOKS_MS, async () => {
      const request = `${root}/.bionic/state/sessions/${await $.session.id()}/turn-request.json`;
      const written = await $.fs.stat(request).then(({ mtimeMs }) => mtimeMs, () => null);
      if (written === null || written === heard) return;
      heard = written;
      // Nobody here can be told of a prompt that is not taken. The request then stands, as it does where this file is not loaded.
      await $.prompt.submit({ text: SENTENCE }).catch(() => null);
    });
    return started;
  });
}
