// The files Claude Code keeps of its own processes, as bionic reads them: which session each works on, by the process and the moment it
// began, and where that cannot be told. Nothing else of that folder is opened.
import "./preload.ts";
import { describe, expect, test } from "bun:test";
import { chmodSync, mkdirSync, symlinkSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { type HarnessProcess, harnessProcesses } from "../payload/ts/system/harness-sessions.ts";
import { type World, world } from "./start/planted.ts";
import { harnessFile, keepHarness } from "./support/live-session.ts";
import { CORE } from "./support/recorded-session.ts";
import { valueOf } from "./support/value-of.ts";

const OF = "5f6c0d9e-1111-4222-8333-444455556666";
const readIn = async (one: World): Promise<readonly HarnessProcess[]> => [...valueOf(await harnessProcesses(one.claudeHome))].sort((a, b) => a.pid - b.pid);

describe("the processes of Claude Code", () => {
  test("each is told with its session and the moment it began, and nothing else of its file is", async () => {
    const one = world();
    expect(await readIn(one)).toEqual([]);
    // As Claude Code 2.1.358 writes it, with a day of one figure.
    writeFileSync(harnessFile(one, 412), `{"pid":412,"sessionId":"${OF}","cwd":"/work","startedAt":1798875441000,"procStart":"Sat Jan  2 07:37:21 2027","version":"2.1.358","status":"busy"}`);
    keepHarness(one, CORE, "another");
    expect<unknown>(await readIn(one)).toEqual([{ pid: 412, works: { session: OF, startedAt: "2027-01-02T07:37:21Z" } }, { pid: CORE.pid, works: { session: "another", startedAt: CORE.startedAt } }].sort((a, b) => a.pid - b.pid));
  });
  test("a file that is not as Claude Code writes it tells of its process that its session is not known", async () => {
    const texts = ["", "{", "[]", "null", "7", "{}", `{"sessionId":"${OF}"}`, `{"sessionId":"${OF}","procStart":"yesterday"}`, `{"sessionId":7,"procStart":"Sat Jan  2 07:37:21 2027"}`, `{"procStart":"Sat Jan  2 07:37:21 2027"}`, `{"sessionId":"${OF}","procStart":"Sat Feb 30 07:37:21 2027"}`];
    for (const text of texts) {
      const one = world();
      writeFileSync(harnessFile(one, 7), text);
      expect({ text, read: await readIn(one) }).toEqual({ text, read: [{ pid: 7, works: null }] });
    }
  });
  test("so does one that cannot be read, and what stands in the place of a file is not opened", async () => {
    const one = world();
    keepHarness(one, { ...CORE, pid: 7 }, OF);
    chmodSync(harnessFile(one, 7), 0);
    mkdirSync(harnessFile(one, 8));
    // Whoever opened it would wait for somebody who writes.
    expect(Bun.spawnSync(["/usr/bin/mkfifo", harnessFile(one, 9)]).exitCode).toBe(0);
    symlinkSync(join(one.claudeHome, "gone"), harnessFile(one, 10));
    expect(await readIn(one)).toEqual([7, 8, 9, 10].map((pid) => ({ pid, works: null })));
  });
  test("a file of another name is none of them: the keys that lie beside them are not looked at", async () => {
    const one = world();
    keepHarness(one, { ...CORE, pid: 7 }, OF);
    const beside = ["7.json.key", "7.key", "notes.json", "07.json", "-7.json", "7.json.tmp"];
    for (const name of beside) writeFileSync(join(dirname(harnessFile(one, 7)), name), "{}", { mode: 0 });
    expect((await readIn(one)).map(({ pid, works }) => [pid, works?.session])).toEqual([[7, OF]]);
  });
  test("where the folder is not there or cannot be read, nothing is told, and not that there is no process", async () => {
    const one = world();
    const folder = dirname(harnessFile(one, 7));
    expect(await harnessProcesses(join(one.claudeHome, "no-home"))).toEqual({ ok: false, error: { path: join(one.claudeHome, "no-home/sessions"), code: "ENOENT" } });
    chmodSync(folder, 0);
    expect(await harnessProcesses(one.claudeHome)).toEqual({ ok: false, error: { path: folder, code: "EACCES" } });
    chmodSync(folder, 0o700);
  });
});
