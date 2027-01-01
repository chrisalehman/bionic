// The handlers of an agent's end.
import { type HandlersIn, NOT_BUILT } from "./handler.ts";

export const agentEnd = {
  agent_close: NOT_BUILT,
  agent_observe: NOT_BUILT,
  "agent_request-stop": NOT_BUILT,
  "agent_confirm-stopped": NOT_BUILT,
  "agent_stop-unlisted": NOT_BUILT,
  "agent_stand-down": NOT_BUILT,
} as const satisfies HandlersIn<"agent">;
