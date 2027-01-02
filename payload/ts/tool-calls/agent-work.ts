// The handlers of an agent's start and its work.
import { addFiles, adopt, checkDelivery, checkReadiness, extend } from "../operations/tools/agent-work.ts";
import { type HandlersIn, NOT_BUILT } from "./handler.ts";

export const agentWork = {
  "agent_check-readiness": ({ given: { dryRun }, ...called }) => checkReadiness(dryRun === true, called),
  agent_adopt: ({ given: { dryRun, why }, ...called }) => adopt({ isDryRun: dryRun === true, why: why ?? null }, called),
  agent_extend: ({ given: { agent, why, to }, ...called }) => extend({ agent, why, to: to ?? null }, called),
  "agent_add-files": ({ given, ...called }) => addFiles(given, called),
  agent_rule: NOT_BUILT,
  agent_rulings: NOT_BUILT,
  "agent_check-delivery": ({ given: { agent }, ...called }) => checkDelivery(agent ?? null, called),
} as const satisfies HandlersIn<"agent">;
