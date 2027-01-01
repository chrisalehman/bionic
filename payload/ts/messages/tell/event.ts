// What bionic says at any listed event, whatever the event is for, when its own rules did not decide.
import type { Wordings } from "../wording.ts";

export type Facts = {
  readonly "event-late": { readonly seconds: number };
  /** `missing` is bionic's own name for what could not be read, and nothing of what came in. */
  readonly "event-unread": { readonly missing: string };
  readonly "event-not-built": { readonly event: string };
  readonly "event-entrance-called": {};
};
export const wordings: Wordings<Facts> = {
  "event-late": ({ seconds }) => `bionic refuses this, because it could not decide within ${seconds} seconds. Nothing of it was run. Try it again.`,
  "event-unread": ({ missing }) => `bionic refuses this, because the report of it could not be read: "${missing}" is missing or damaged. Nothing of it was run.`,
  "event-not-built": ({ event }) => `bionic refuses this, because its answer to the event "${event}" is not built yet. Nothing of it was run.`,
  "event-entrance-called": () => "bionic: this is no tool. The harness alone reports an event here, and nothing was done.",
};
