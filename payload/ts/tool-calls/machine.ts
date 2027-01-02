// The handlers of the tools on the machine.
import { freeNow, shareOfTheMachine } from "../operations/tools/machine.ts";
import type { HandlersIn } from "./handler.ts";

export const machine = {
  machine_share: ({ given: { share, reserve }, ...called }) => shareOfTheMachine({ share: share ?? null, keptBack: reserve ?? null }, called),
  machine_probe: freeNow,
} as const satisfies HandlersIn<"machine">;
