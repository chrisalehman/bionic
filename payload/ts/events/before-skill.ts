// Activation by a skill of bionic's.
import type { Handler } from "./handler.ts";

export const beforeSkill: Handler<"before-skill"> = async () => "not-built";
