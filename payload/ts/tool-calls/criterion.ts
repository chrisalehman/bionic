// The handlers of criterion's tools.
import { prove, setTest, show, waive } from "../operations/tools/criterion.ts";
import type { HandlersIn } from "./handler.ts";

export const criterion = {
  criterion_prove: ({ given: { criterion: which, record }, ...called }) => prove(which, record, called),
  "criterion_set-test": ({ given: { criterion: which, test, why }, ...called }) => setTest(which, test, why, called),
  criterion_waive: ({ given: { criterion: which, why }, ...called }) => waive(which, why, called),
  criterion_show: ({ given: { criterion: which }, ...called }) => show(which, called),
} as const satisfies HandlersIn<"criterion">;
