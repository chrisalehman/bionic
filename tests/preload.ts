// Ends a test run that is not inside the sandbox, before any test. Bun loads this file first when it is started in the
// repository's folder, where it reads bunfig.toml. It reads none from another folder, so each test file imports this one
// before anything else.
import { writeSync } from "node:fs";
import { REFUSED, whyNoTest } from "../tools/ts/sandbox.ts";

const why = whyNoTest();
if (why !== undefined) {
  writeSync(2, `no test was run: ${why}\nstart it with: bun tools/ts/sandbox.ts bun test <file>\n`);
  process.exit(REFUSED);
}
