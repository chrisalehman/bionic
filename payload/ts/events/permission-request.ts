// The harness's question whether a tool call may run.
import { atPermissionRequest } from "../operations/events/permission-request.ts";
import type { Handler } from "./handler.ts";

export const permissionRequest: Handler<"permission-request"> = (input, { store }) => atPermissionRequest(input, store);
