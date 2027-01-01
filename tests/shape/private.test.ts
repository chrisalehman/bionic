// What may stand in no tracked file: a path of this machine and the lines of the private list.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { spawnSync } from "node:child_process";
import { mkdtempSync, readFileSync, writeFileSync } from "node:fs";
import { tmpdir, userInfo } from "node:os";
import { dirname, join } from "node:path";
import { ROOT } from "../../tools/ts/sandbox.ts";

/** What git answers of this repository, or nothing where it refuses the question. */
function git(cwd: string, ...args: readonly string[]): string | undefined {
  const ran = spawnSync("git", args, { cwd, encoding: "utf8" });
  return ran.status === 0 ? ran.stdout.trim() : undefined;
}
/** The main checkout, whose untracked project folder every work tree shares. */
const mainCheckout = (): string => dirname(git(ROOT, "rev-parse", "--path-format=absolute", "--git-common-dir") ?? "");

describe("PRIVATE", () => {
  // The scan reads every tracked file, and builds a repository of its own to prove that it can find each entry.
  const LONG = 240_000;

  /** The list of what may stand in no file, by the path the project's release check is given. It is kept outside every checkout. */
  function privateList(): string {
    const config = readFileSync(join(mainCheckout(), ".bionic/config.yaml"), "utf8");
    return /^release-check: bash tests\/lib\/release-check\.sh (\S+)$/m.exec(config)?.[1] ?? "";
  }
  /** The release check's own search for private names, over what the clone holds at its head and over no history. */
  const scan = (clone: string): ReturnType<typeof spawnSync> =>
    spawnSync("bash", ["tests/lib/name-scan.sh", privateList()], { cwd: clone, encoding: "utf8", env: { ...process.env, BIONIC_CHECK_BASE: git(clone, "rev-parse", "HEAD") } });

  test("no tracked file holds a path of this machine or a line the private list keeps out, and a planted one is found", () => {
    const clone = join(mkdtempSync(join(tmpdir(), "private-")), "clone");
    expect(git(ROOT, "clone", "-q", "--shared", "--no-checkout", ROOT, clone)).toBe("");
    expect(git(clone, "checkout", "-q", git(ROOT, "rev-parse", "HEAD") ?? "")).toBe("");
    const clean = scan(clone);
    expect(String(clean.stdout)).toMatch(/^entries=[1-9]\d* hits=0 /m);
    expect(clean.status).toBe(0);

    writeFileSync(join(clone, "planted.ts"), `// kept in ${userInfo().homedir}/notes\n`);
    expect(git(clone, "add", "planted.ts")).toBe("");
    expect(git(clone, "-c", "user.name=planted", "-c", "user.email=planted@example.invalid", "commit", "-q", "--no-verify", "-m", "planted")).toBe("");
    const found = scan(clone);
    expect(String(found.stdout)).toMatch(/^HIT entry=\d+ at blob [0-9a-f]{12} line 1$/m);
    expect(found.status).toBe(1);
  }, LONG);
});
