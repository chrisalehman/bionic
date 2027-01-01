// A whole recording is put in the project's own folder, and one that did not end is not.
import "./preload.ts";
import { afterAll, beforeAll, describe, expect, test } from "bun:test";
import { existsSync, readFileSync, unlinkSync } from "node:fs";
import { join } from "node:path";
import { COMMIT, copy, first, recordTwice, repository, start, TMP, unlock } from "./record/recordings.ts";

afterAll(unlock);
beforeAll(recordTwice, 600_000);

describe("PUT", () => {
  const repo = join(TMP, "put");
  const tools = join(repo, "tools/record");
  const at = join(repo, ".bionic/recordings", COMMIT);
  beforeAll(() => { repository("put"); });

  test("a whole recording is copied to the project's own folder, named by the commit", () => {
    const heard = start(tools, ["put", first]);
    expect({ rc: heard.rc, err: heard.err }).toEqual({ rc: 0, err: `record: the recordings are in ${at}\n` });
    expect(start(tools, ["same", first, at]).rc).toBe(0);
    expect(readFileSync(join(at, "commit"), "utf8").trim()).toBe(COMMIT);
  });

  test("one that did not end is refused and changes nothing", () => {
    const broken = copy("broken");
    unlinkSync(join(broken, "commit"));
    const heard = start(tools, ["put", broken]);
    expect(heard.rc).toBe(1);
    expect(existsSync(join(at, "commit"))).toBe(true);
    expect(readFileSync(join(at, "commit"), "utf8").trim()).toBe(COMMIT);
  });
});
