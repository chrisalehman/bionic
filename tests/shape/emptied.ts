// Loaded before a test file whose subject is emptied: each file of the program that the folder $BIONIC_TEST_EMPTIED holds is read from
// there. Such a file does its work while it loads, since others are built from what it gives, and nothing from the first test on.
import { plugin } from "bun";
import { beforeAll } from "bun:test";
import { readdirSync, readFileSync } from "node:fs";
import { join, relative } from "node:path";

/** The name of the mark in the global object that says the work is over. */
export const OVER = "bionicTestEmptied";

const folder = process.env["BIONIC_TEST_EMPTIED"];
const root = process.env["BIONIC_TEST_ROOT"];
if (folder !== undefined && root !== undefined) {
  const files = readdirSync(folder, { recursive: true, encoding: "utf8" }).filter((name) => name.endsWith(".ts"));
  const named = files.map((name) => RegExp.escape(join(root, name)));
  plugin({
    name: "emptied",
    setup(build) {
      build.onLoad({ filter: new RegExp(`^(?:${named.join("|")})$`) }, ({ path }) => ({ contents: readFileSync(join(folder, relative(root, path)), "utf8"), loader: "ts" }));
    },
  });
  beforeAll(() => {
    Object.defineProperty(globalThis, OVER, { value: true, configurable: true });
  });
}
