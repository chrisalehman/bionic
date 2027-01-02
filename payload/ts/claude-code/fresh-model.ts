// Claude Code as a program that answers one question: how it is started, in which form it knows the call of a shell, and where its answer
// stands in what it prints. It is started with no settings, no session and no server of a project's, and a model that is named here.
import type { FreshModel } from "../system/fresh-model.ts";
import { toolsOf } from "./events-in.ts";
import { CLAUDE_CODE_EVENT } from "./answers.ts";
import { isObject } from "../formats/shape.ts";
import { readJson } from "./protocol.ts";

/** What it may do with the code it is asked about: read and search it. */
const READS = ["Read", "Grep", "Glob"];

export const FRESH_MODEL: FreshModel = {
  program: "claude",
  words: (looksAt) => [
    "-p", "--model", "claude-opus-5-6", "--setting-sources", "", "--tools", looksAt === "code" ? READS.join(",") : "", "--no-session-persistence",
    "--system-prompt", "You answer the question you are given.", "--output-format", "json", ...(looksAt === "code" ? ["--strict-mcp-config"] : []),
  ],
  asReported: (command) => `{"hook_event_name": "${CLAUDE_CODE_EVENT["shell-command"]}", "tool_name": "${toolsOf("shell-command")[0]}", "tool_input": {"command": ${JSON.stringify(command)}}}`,
  answerIn: ({ raw }) => {
    const printed = readJson(raw);
    const answer = printed.ok && isObject(printed.value) ? printed.value["result"] : undefined;
    return typeof answer === "string" ? { raw: answer } : null;
  },
};
