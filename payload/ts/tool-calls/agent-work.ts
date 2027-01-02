// The handlers of an agent's start and its work.
import { noAsker } from "../operations/opinions.ts";
import { addFiles, adopt, checkDelivery, checkReadiness, extend, rule, rulingsFor } from "../operations/tools/agent-work.ts";
import type { HandlersIn } from "./handler.ts";

export const agentWork = {
  "agent_check-readiness": ({ given: { dryRun }, ...called }) => checkReadiness(dryRun === true, called),
  agent_adopt: ({ given: { dryRun, why }, ...called }) => adopt({ isDryRun: dryRun === true, why: why ?? null }, called),
  agent_extend: ({ given: { agent, why, to }, ...called }) => extend({ agent, why, to: to ?? null }, called),
  "agent_add-files": ({ given, ...called }) => addFiles(given, called),
  // Whose word it is, the event before the call found out: with the principal's the call carries their yes.
  agent_rule: ({ given: { agent, text, cause, belongs, adds, keepDesign }, ...called }) => rule({ agent, text, cause, belongs, adds, keep: keepDesign ?? null }, called, noAsker),
  agent_rulings: ({ given: { agent }, ...called }) => rulingsFor(agent, called),
  "agent_check-delivery": ({ given: { agent }, ...called }) => checkDelivery(agent ?? null, called),
} as const satisfies HandlersIn<"agent">;
