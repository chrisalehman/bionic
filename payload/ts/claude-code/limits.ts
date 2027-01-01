// What one message and one call may take. The harness sets no limit of its own on any of the four, so the numbers are bionic's.

export const LIMITS = {
  /** The bytes of one message, without its line feed. A prompt of 6 MB was seen to arrive whole, so this stands well above it. */
  messageBytes: 16 * 1024 * 1024,
  /** The levels of lists and objects in one message, its own object among them. No tool's arguments come near it, and code that calls itself for each level is safe below it. */
  depth: 128,
  /** The requests that may be worked on at once: many agents, each with several calls and the events before them. */
  calls: 256,
  /**
   * The seconds one call may take. It is over the time limit of every listed event, so that a handler's own late answer comes
   * first, and under the 30 minutes after which Claude Code gives up a call it has heard nothing of.
   */
  callSeconds: 600,
} as const;
