// A whole recording is put in the project's own folder, and one that did not end is not.
import "./preload.ts";
import { beforeAll, describe, expect, test } from "bun:test";
import { existsSync, readFileSync, rmSync } from "node:fs";
import { join } from "node:path";
import { COMMIT, RECORD, start, workshop } from "./record/recorder.ts";

describe("PUT", () => {
  const { TMP, record, repository, copy } = workshop();
  const repo = join(TMP, "put");
  const tools = join(repo, "tools/record");
  const at = join(repo, ".bionic/recordings", COMMIT);
  let made = "";
  beforeAll(() => {
    repository("put");
    made = record("made", RECORD, ["log.test.sh"]);
  }, 300_000);

  test("a whole recording is copied to the project's own folder, named by the commit", () => {
    const heard = start(tools, ["put", made]);
    expect({ rc: heard.rc, err: heard.err }).toEqual({ rc: 0, err: `record: the recordings are in ${at}\n` });
    expect(start(tools, ["same", made, at]).rc).toBe(0);
    expect(readFileSync(join(at, "commit"), "utf8").trim()).toBe(COMMIT);
  });

  test("one that did not end is refused and changes nothing", () => {
    const broken = copy("broken", made);
    rmSync(join(broken, "commit"));
    const heard = start(tools, ["put", broken]);
    expect(heard.rc).toBe(1);
    expect(existsSync(join(at, "commit"))).toBe(true);
    expect(readFileSync(join(at, "commit"), "utf8").trim()).toBe(COMMIT);
  });
});
