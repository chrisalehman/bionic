// The guardrail on a call of one of bionic's own tools.
import type { Handler } from "./handler.ts";

export const beforeBionicTool: Handler<"before-bionic-tool"> = async () => "not-built";
