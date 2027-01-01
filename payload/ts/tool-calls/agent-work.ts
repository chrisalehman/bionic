// The handlers of an agent's start and its work.
import { type HandlersIn, NOT_BUILT } from "./handler.ts";

export const agentWork = {
  "agent_check-readiness": NOT_BUILT,
  agent_adopt: NOT_BUILT,
  agent_extend: NOT_BUILT,
  "agent_add-files": NOT_BUILT,
  agent_rule: NOT_BUILT,
  agent_rulings: NOT_BUILT,
  "agent_check-delivery": NOT_BUILT,
} as const satisfies HandlersIn<"agent">;
