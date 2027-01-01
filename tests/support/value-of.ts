// What the tests build their cases from.
import type { Result } from "../../payload/ts/core/result.ts";

/** The value of a result a case is built from. A case built from an error is a fault of the test. */
export function valueOf<T>(result: Result<T, unknown>): T {
  if (!result.ok) throw new Error(`this case is built from an error: ${JSON.stringify(result.error)}`);
  return result.value;
}
