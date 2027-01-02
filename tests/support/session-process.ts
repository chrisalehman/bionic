// A process that hosts a session, as Claude Code does, for a test of what becomes of its slots once it is dead. It starts one agent in the
// background, whose work never ends, says that agent's id, and ends at the first line it is given with nothing taken back.
import { writeSync } from "node:fs";
import { createInterface } from "node:readline";
import { readJson } from "../../payload/ts/claude-code/protocol.ts";
import { absolutePath, fitted, members, text } from "../../payload/ts/formats/shape.ts";
import { session, SHIPPED } from "../start/planted.ts";
import { valueOf } from "./value-of.ts";

/** The world the session works in, its id, and the brief, the name and the role of the agent. */
const hosted = members({ project: absolutePath, git: absolutePath, claudeHome: absolutePath, session: text, prompt: text, name: text, role: text });

if (import.meta.main) {
  const { session: id, prompt, name, role, ...where } = valueOf(fitted(hosted, valueOf(readJson(process.argv[2] ?? ""))));
  const claude = session(SHIPPED, { session: id }, where);
  const { id: agent, call } = await claude.startAgent({ description: "dig", prompt, subagent_type: role, name, run_in_background: true }, () => new Promise(() => {}));
  writeSync(1, `${agent ?? call.result.text}\n`);
  await createInterface({ input: process.stdin })[Symbol.asyncIterator]().next();
  process.exit(0);
}
