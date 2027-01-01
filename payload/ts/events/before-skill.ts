// Activation by a skill of bionic's.
import { beforeSkillStart } from "../operations/events/before-skill.ts";
import { type Handler, SILENT } from "./handler.ts";

export const beforeSkill: Handler<"before-skill"> = async (input, course) => ({ ...SILENT, ...(await beforeSkillStart(input, course)) });
