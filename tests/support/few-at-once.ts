// Cases of one test file that run beside each other. Each starts the plugin and, through it, git again and again, and waits most of its time.
import { test } from "bun:test";

/** More of them end no sooner, and each then takes longer. */
const AT_ONCE = 4;
/** How many Bun starts at once. Those past the first few wait for their turn, and that counts in Bun's limit. */
const STARTED = 20;

const waiting: (() => void)[] = [];
let atWork = 0;
async function inTurn(act: () => Promise<void>): Promise<void> {
  if (atWork < AT_ONCE) atWork += 1;
  else await new Promise<void>((resolve) => { waiting.push(resolve); });
  try {
    await act();
  } finally {
    const next = waiting.shift();
    if (next === undefined) atWork -= 1;
    else next();
  }
}
/** A case that shares nothing it changes with another. `limit` is what one may take once its turn came. */
export const besideOthers = (what: string, act: () => Promise<void>, limit: number): void => test.concurrent(what, () => inTurn(act), limit * (1 + STARTED / AT_ONCE));
