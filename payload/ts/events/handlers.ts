// The handler of each listed event. An event of the table without one fails the compiler here.
import { afterFailedShellCommand } from "./after-failed-shell-command.ts";
import { afterToolCall } from "./after-tool-call.ts";
import { agentStart } from "./agent-start.ts";
import { agentStartReviewPages } from "./agent-start-review-pages.ts";
import { agentStartTaskPages } from "./agent-start-task-pages.ts";
import { agentTurnEnd } from "./agent-turn-end.ts";
import { beforeAgentStart } from "./before-agent-start.ts";
import { beforeBionicTool } from "./before-bionic-tool.ts";
import { beforeFileWrite } from "./before-file-write.ts";
import { beforeShellCommand } from "./before-shell-command.ts";
import { beforeSkill } from "./before-skill.ts";
import { beforeTaskStop } from "./before-task-stop.ts";
import { commandPageExpanded } from "./command-page-expanded.ts";
import { permissionRequest } from "./permission-request.ts";
import { promptSubmitted } from "./prompt-submitted.ts";
import { sessionStartAgain } from "./session-start-again.ts";
import { turnEnd } from "./turn-end.ts";
import type { Handlers } from "./handler.ts";

export const HANDLERS: Handlers = {
  "before-shell-command": beforeShellCommand,
  "before-file-write": beforeFileWrite,
  "before-agent-start": beforeAgentStart,
  "before-task-stop": beforeTaskStop,
  "before-skill": beforeSkill,
  "before-bionic-tool": beforeBionicTool,
  "after-tool-call": afterToolCall,
  "after-failed-shell-command": afterFailedShellCommand,
  "agent-start": agentStart,
  "agent-start-task-pages": agentStartTaskPages,
  "agent-start-review-pages": agentStartReviewPages,
  "turn-end": turnEnd,
  "agent-turn-end": agentTurnEnd,
  "prompt-submitted": promptSubmitted,
  "command-page-expanded": commandPageExpanded,
  "permission-request": permissionRequest,
  "session-start-again": sessionStartAgain,
};
