// The record of what was measured for one criterion: five lines, each with its label where it begins. It is read as it stands and never
// written. Whether the lines are whole and what they come to is for the rules to say.
import { trimmed } from "../../core/text/blanks.ts";
import { bodyOf } from "./written-document.ts";

export const MEASUREMENT_LINES = ["criterion", "head", "target", "measured", "result"] as const;
export type MeasurementLine = (typeof MEASUREMENT_LINES)[number];
/** What a line says has no blanks about it, and is empty where nothing stands there. */
export interface MeasurementSays {
  readonly name: MeasurementLine;
  readonly says: string;
}

/** Its lines that begin with one of the five names, in their order, one that stands there twice among them. */
export const measurementIn = (text: string): readonly MeasurementSays[] => bodyOf(text).lines.flatMap(({ text: line }) => {
  const name = MEASUREMENT_LINES.find((one) => line.startsWith(`${one}:`));
  return name === undefined ? [] : [{ name, says: trimmed(line.slice(name.length + 1)) }];
});
