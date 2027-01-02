// What kind of agent one is, by the type the harness gives it. The type comes with every event, so it is known of an agent whose start
// is on no list.
import type { ReadOnlyRole, Role } from "./types.ts";

const ROLES = {
  "implementor": "writes", "senior-implementor": "writes",
  "researcher": "reads", "test-runner": "reads", "auditor": "reads", "critic": "reads",
} as const satisfies { readonly [One in Role]: One extends ReadOnlyRole ? "reads" : "writes" };
const isRole = (name: string): name is Role => Object.hasOwn(ROLES, name);
/** Every role, by its name without the prefix. */
export const ROLE_NAMES: readonly Role[] = Object.keys(ROLES).filter(isRole);

const PREFIX = "bionic:";
/** The role of an agent of bionic's, and null for any other agent. */
export function roleOf(agentType: string | null): Role | null {
  const name = agentType?.startsWith(PREFIX) === true ? agentType.slice(PREFIX.length) : "";
  return isRole(name) ? name : null;
}

/** The type the harness gives an agent of a role. */
export const agentTypeOf = (role: Role): string => `${PREFIX}${role}`;

/** Agents of the harness's own that change no file. */
const OTHER_READERS = ["Explore", "Plan"];
/** The types an agent may start: those of agents that change no file. */
export const READ_ONLY_TYPES: readonly string[] = [...Object.entries(ROLES).flatMap(([role, does]) => (does === "reads" ? [`${PREFIX}${role}`] : [])), ...OTHER_READERS];
/** Whether the agent changes no file. One of an unknown type, or of none, may. */
export const isReadOnly = (agentType: string | null): boolean => agentType !== null && READ_ONLY_TYPES.includes(agentType);
