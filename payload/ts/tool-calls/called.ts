// A call of one of bionic's own tools, with what the tool's line in the table says of it, for the event before the call: who may call
// it, whether it directs something under the principal's name, and what they type to say the same themselves.
import type { BionicToolCall } from "../core/calls.ts";
import type { ToolToCome } from "../operations/caller.ts";
import { BEFORE } from "./before.ts";
import { isDirecting, type Line } from "./line.ts";
import { isToolName, readCall, TABLE, type ToolName } from "./table.ts";

/** Each argument on a line of its own, as the principal is shown a call and as an override of it is known by. */
export const shownArguments = (given: BionicToolCall["arguments"]): readonly string[] => Object.entries(given).map(([name, value]) => `${name}: ${JSON.stringify(value)}`);

/** Null where the table shows no such tool. A call whose arguments cannot be read directs nothing: its tool does nothing. */
export function calledTool({ tool, arguments: given }: BionicToolCall): ToolToCome | null {
  if (!isToolName(tool)) return null;
  const line: Line = TABLE[tool];
  const read = readCall(tool, given);
  const directs = read.ok && isDirecting(line, { ...read.value });
  return { tool, arguments: given, does: line.says, shown: shownArguments(given), mayCall: line.mayCall, onlyReads: line.onlyReads, directs, typed: directs ? repliesAs(tool, given) : [], beforeQuestion: beforeQuestionOf(tool, given) };
}
function beforeQuestionOf<Name extends ToolName>(tool: Name, given: BionicToolCall["arguments"]): ToolToCome["beforeQuestion"] {
  const [before, read] = [BEFORE[tool], readCall(tool, given)];
  return before === undefined || !read.ok ? null : (call) => before(read.value, call);
}

/** The exact replies that say what the call would record, each in its long form. None where no reply can: only an approval and a ruling are read from what is typed. */
function repliesAs(tool: ToolName, given: BionicToolCall["arguments"]): readonly string[] {
  if (tool === "approval_record") {
    const read = readCall(tool, given);
    return read.ok && read.value.undo === null ? [`approve ${read.value.name}`] : [];
  }
  if (tool !== "decision_rule") return [];
  const read = readCall(tool, given);
  if (!read.ok) return [];
  const ruling = read.value;
  if ("each" in ruling) return ruling.each.map(({ decision, answer }) => `${decision}: ${answer}`);
  const answer = "option" in ruling ? ruling.option : "yes" in ruling ? "yes" : "no" in ruling ? "no" : null;
  return answer === null ? [] : [`${ruling.decision}: ${answer}`];
}
