// The harness's question whether a tool call may run.
import type { Handler } from "./handler.ts";

export const permissionRequest: Handler<"permission-request"> = async () => "not-built";
