// One command makes the recordings of the named commit: each call names it, every door is counted, and a making that cannot be whole
// is refused.
import "../preload.ts";
import { afterAll, beforeAll, describe, expect, test } from "bun:test";
import { spawnSync } from "node:child_process";
import { appendFileSync, existsSync, mkdirSync, readdirSync, readFileSync, unlinkSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { REFUSED, ROOT } from "../../tools/ts/sandbox.ts";
import { calls, COMMIT, content, copy, field, first, type Heard, lines, RECORD, record, recordTwice, replace, repository, start, TMP, unlock, unnamed } from "./recordings.ts";

const SCRIPTS = join(RECORD, "scripts.tsv");
afterAll(unlock);
beforeAll(recordTwice, 600_000);

describe("COMMIT", () => {
  test("one command records the shell of the named commit, and each recording names it", () => {
    expect(readFileSync(join(first, "commit"), "utf8").trim()).toBe(COMMIT);
    expect(lines(join(first, "ran.tsv")).map((one) => one.split("\t").slice(0, 2).join(" ")).sort()).toEqual(["doctor recorded", "log recorded"]);
    expect(calls(first, "doctor").length).toBeGreaterThan(4);
    expect(calls(first, "log").length).toBeGreaterThan(10);
    expect(unnamed(first)).toEqual([]);
    expect(readFileSync(join(first, "logs/log.log"), "utf8")).toContain(`head=${COMMIT} `);
  });

  test("a recording that leaves the commit out is seen", () => {
    const made = copy("no-commit");
    replace(made, "log", 2, (line) => line.replace(`"commit":"${COMMIT}",`, ""));
    expect(unnamed(made).length).toBe(1);
  });

  test("every door is counted and no other: the registrations, the verbs and the scripts run by name", () => {
    const doors = lines(join(first, "doors.tsv")).map((one) => one.split("\t")).filter(([name]) => name?.startsWith("no door named") === false);
    const shell = (...words: readonly string[]): string => spawnSync("git", ["-C", ROOT, ...words], { encoding: "utf8" }).stdout;
    const registered = [...shell("show", `${COMMIT}:hooks/hooks.json`).matchAll(/"command": "/g)].length;
    const of = (kind: string): readonly string[] => doors.flatMap(([name = ""]) => (name.startsWith(`${kind} `) ? [name.slice(kind.length + 1)] : []));
    const [verbs, scripts] = [of("verb"), of("script")];
    expect({ registered, verbs: verbs.length, scripts, all: doors.length }).toEqual({ registered: 26, verbs: 55, scripts: lines(SCRIPTS).filter((one) => !one.startsWith("#")), all: registered + verbs.length + scripts.length });
    // None is counted that the commit does not have.
    const poker = shell("show", `${COMMIT}:hooks/session-poker.sh`);
    expect(verbs.filter((verb) => !new RegExp(`^ {2}(?:[a-z|-]+\\|)?${verb}(?:\\|[a-z|-]+)?\\)`, "m").test(poker))).toEqual([]);
    const files = shell("ls-tree", "-r", "--name-only", COMMIT, "hooks/", "payload/scripts/").split("\n");
    expect(scripts.filter((script) => !files.includes(script))).toEqual([]);
    const started = calls(first, "doctor").filter((one) => one.door === "payload/scripts/doctor.sh").length;
    expect(started).toBeGreaterThan(0);
    expect(doors.find(([name]) => name === "script payload/scripts/doctor.sh")?.[1]).toBe(String(started));
  });

  test("a script of the list with no recording needs a reason, and a list that names none is refused", () => {
    const made = copy("owed");
    const shell = (path: string): string => spawnSync("git", ["-C", ROOT, "show", `${COMMIT}:${path}`], { encoding: "utf8" }).stdout;
    writeFileSync(join(made, "hooks.json"), shell("hooks/hooks.json"));
    writeFileSync(join(made, "verbs.sh"), shell("hooks/session-poker.sh"));
    const list = join(TMP, "owed.tsv");
    const table = join(TMP, "scripts.tsv");
    const counted = (): Heard => {
      const heard = spawnSync("/usr/bin/perl", [`-I${RECORD}`, join(RECORD, "finish.pl"), "doors", made, list, table, "whole"], { encoding: "utf8" });
      return { rc: heard.status, out: heard.stdout, err: heard.stderr };
    };
    writeFileSync(list, "");
    writeFileSync(table, `${readFileSync(SCRIPTS, "utf8")}payload/scripts/planted.sh\n`);
    const owed = [...counted().err.matchAll(/^record: no recording of: (.*), and unrecorded\.tsv does not say why$/gm)].map((one) => one[1] ?? "");
    expect(owed).toContain("script payload/scripts/planted.sh");
    expect(owed).toContain("script payload/scripts/booked.sh");
    writeFileSync(list, owed.filter((one) => !one.endsWith("planted.sh")).map((one) => `${one}\tno test here starts it\n`).join(""));
    const without = counted();
    expect(without.rc).toBe(1);
    expect(without.err).toContain("no recording of: script payload/scripts/planted.sh, and unrecorded.tsv does not say why");
    appendFileSync(list, "script payload/scripts/planted.sh\tno test here starts it\n");
    expect(counted().rc).toBe(0);
    // Everything else has its reason by now, so what is refused below is the list alone.
    writeFileSync(table, "# a list that names no script\n\n");
    expect(counted()).toEqual({ rc: 1, out: "", err: `record: no script to count is named in ${table}\n` });
    unlinkSync(table);
    expect(counted()).toEqual({ rc: 1, out: "", err: `record: the table of scripts cannot be read: ${table}\n` });
  });

  test("a call holds the script's own text and none of the recorder's", () => {
    const [door] = calls(first, "doctor");
    const folder = (id: string, name: string): string => {
      const line = content(first, id).split("\n").find((one) => one.endsWith(` ${name}`));
      return line?.split(" ")[3] ?? "";
    };
    const kept = content(first, folder(folder(folder(door?.after ?? "", "p"), "hooks"), "session-start.sh"));
    const shell = spawnSync("git", ["-C", ROOT, "show", `${COMMIT}:hooks/session-start.sh`], { encoding: "latin1", maxBuffer: 1 << 26 }).stdout;
    expect(shell.length).toBeGreaterThan(1000);
    expect(kept).toBe(shell);
  });

  test("each call says how many lines its test had written, so it stands between two known checks", () => {
    const said = readFileSync(join(first, "output/log.txt"), "utf8").split("\n");
    const at = calls(first, "log").map((one) => Number(field(one.line, /"line":(\d+)/)));
    expect(said.filter((one) => one.startsWith("PASS: ")).length).toBeGreaterThan(100);
    expect(at).toEqual([...at].sort((a, b) => a - b));
    const between = (n: number): readonly (string | undefined)[] => [said[(at[n - 1] ?? 0) - 1], said[at[n - 1] ?? 0]].map((one) => one?.slice(0, 12));
    // Two calls, each made for the check that comes after it.
    expect({ eighth: between(8), eleventh: between(11) }).toEqual({ eighth: ["PASS: MV-3 …", "PASS: MV-4 c"], eleventh: ["PASS: MV-4b ", "PASS: MV-5 t"] });
  });

  test("a commit the repository does not hold is refused, and nothing is recorded", () => {
    const repo = repository("other-commit");
    writeFileSync(join(repo, "tools/record/COMMIT"), `${"0".repeat(40)}\n`);
    const keep = join(TMP, "other-keep");
    mkdirSync(keep);
    const heard = start(join(repo, "tools/record"), ["log.test.sh"], { BIONIC_SANDBOX_KEEP: keep });
    expect(heard.err).toContain(`this repository does not hold the commit ${"0".repeat(40)}`);
    expect({ rc: heard.rc, kept: readdirSync(keep) }).toEqual({ rc: 2, kept: [] });
  });

  test("a making that was stopped is gone on with: what it has whole is taken over, the rest is recorded", () => {
    const stopped = copy("stopped");
    const row = lines(join(stopped, "ran.tsv")).find((one) => one.startsWith("doctor\t")) ?? "";
    writeFileSync(join(stopped, "ran.tsv"), `${row}\n`);
    // The file under way when it stopped: three whole calls of it, and no word that it ended.
    writeFileSync(join(stopped, "calls/log.jsonl"), calls(first, "log").slice(0, 3).map((one) => `${one.line}\n`).join(""));
    unlinkSync(join(stopped, "commit"));
    const made = record("gone-on", RECORD, ["--after", stopped, "log.test.sh", "doctor.test.sh"]);
    expect(lines(join(made, "ran.tsv")).find((one) => one.startsWith("doctor\t"))).toBe(row);
    expect(readFileSync(join(made, "calls/doctor.jsonl"), "utf8")).toBe(readFileSync(join(first, "calls/doctor.jsonl"), "utf8"));
    expect(start(RECORD, ["same", first, made])).toMatchObject({ rc: 0 });
    expect(start(RECORD, ["--after", join(TMP, "nowhere"), "log.test.sh"]).rc).toBe(2);
  }, 300_000);

  test("a file that fails a check is recorded only where each such check is listed as the recorder's own doing", () => {
    // Inside the sandbox this file fails eight checks: it empties its environment, and bash then writes where the sandbox is closed.
    const row = (name: string, listed: string): readonly string[] => {
      const tools = join(repository(name), "tools/record");
      writeFileSync(join(tools, "disturbed.tsv"), listed);
      const made = record(name.replace("lists", "made"), tools, ["detect-probes.test.sh"]);
      return [...(lines(join(made, "ran.tsv"))[0] ?? "").split("\t").slice(0, 3), String(existsSync(join(made, "calls/detect-probes.jsonl")))];
    };
    expect(row("lists-some", "detect-probes\t^the planted registry\ta reason\nlog\t.\tanother\n")).toEqual(["detect-probes", "not-recorded", "0", "false"]);
    expect(row("lists-all", "detect-probes\t.\ta reason\n")).toEqual(["detect-probes", "recorded", "0", "true"]);
  }, 300_000);

  test("a door is started once: one with a line of the test's own before the tap runs untouched and is noted", () => {
    const world = join(TMP, "door", "r01");
    for (const one of ["p/hooks", "t", "h"]) mkdirSync(join(world, one), { recursive: true });
    const door = "#!/bin/bash\n# a door\n\n  # and what it does\necho door >> \"$1\"\n";
    mkdirSync(join(world, "o"));
    writeFileSync(join(world, "p/hooks/door.sh"), door);
    writeFileSync(join(world, "o/test"), "a");
    writeFileSync(join(world, "o/commit"), COMMIT);
    expect(start(RECORD, ["stand-ins", world, "1800032400"]).rc).toBe(0);
    const tapped = door.replace("echo", `[ "\${BASH_SOURCE[0]}" != "$0" ] || . ${world}/o/tap.sh; echo`);
    const run = (name: string, text: string): { readonly said: string; readonly recorded: number; readonly traced: string } => {
      writeFileSync(join(world, "p/hooks/door.sh"), text);
      const out = join(world, "t", name);
      expect(spawnSync("/bin/bash", [join(world, "p/hooks/door.sh"), out], { cwd: world, env: { PATH: `${join(world, "b")}:/usr/bin:/bin` } }).status).toBe(0);
      const traced = join(world, "o/traced");
      return { said: readFileSync(out, "utf8"), recorded: readdirSync(join(world, "o/calls")).length, traced: existsSync(traced) ? readFileSync(traced, "utf8") : "" };
    };
    expect(run("one", tapped)).toEqual({ said: "door\n", recorded: 1, traced: "" });
    expect(run("two", tapped.replace("# a door", 'echo plant >> "$1"'))).toEqual({ said: "plant\ndoor\n", recorded: 1, traced: `a\tdoor.sh ${join(world, "t/two")}\n` });
  }, 60_000);

  test("doors started at once move the clock by a second each, in the order of their numbers", () => {
    const world = join(TMP, "at-once", "r01");
    for (const one of ["p/hooks", "t", "h", "o"]) mkdirSync(join(world, one), { recursive: true });
    writeFileSync(join(world, "p/hooks/door.sh"), "#!/bin/bash\n");
    writeFileSync(join(world, "o/test"), "a");
    writeFileSync(join(world, "o/commit"), COMMIT);
    expect(start(RECORD, ["stand-ins", world, "1800032400"]).rc).toBe(0);
    writeFileSync(join(world, "p/hooks/door.sh"), `#!/bin/bash\n[ "\${BASH_SOURCE[0]}" != "$0" ] || . ${world}/o/tap.sh; :\n`);
    const all = "for i in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16; do /bin/bash p/hooks/door.sh & done; wait";
    expect(spawnSync("/bin/bash", ["-c", all], { cwd: world, env: { PATH: `${join(world, "b")}:/usr/bin:/bin` } }).status).toBe(0);
    const said = readdirSync(join(world, "o/calls")).filter((one) => one.endsWith(".json")).sort().map((one) => readFileSync(join(world, "o/calls", one), "utf8"));
    expect(said.map((one) => [Number(field(one, /"n":([0-9]+)/)), Number(field(one, /"clock":([0-9]+)/))]))
      .toEqual(Array.from({ length: 16 }, (_, i) => [i + 1, 1800032401 + i]));
  }, 60_000);

  test("what a door asked of npm is kept with its call, in the fixed form", () => {
    const world = join(TMP, "asked-of-npm", "r01");
    for (const one of ["p/hooks", "t", "h", "o"]) mkdirSync(join(world, one), { recursive: true });
    writeFileSync(join(world, "p/hooks/door.sh"), "#!/bin/bash\n");
    writeFileSync(join(world, "o/test"), "a");
    writeFileSync(join(world, "o/commit"), COMMIT);
    expect(start(RECORD, ["stand-ins", world, "1800032400"]).rc).toBe(0);
    writeFileSync(join(world, "p/hooks/door.sh"), `#!/bin/bash\n[ "\${BASH_SOURCE[0]}" != "$0" ] || . ${world}/o/tap.sh; npm root "$PWD"\n`);
    expect(spawnSync("/bin/bash", [join(world, "p/hooks/door.sh")], { cwd: world, env: { PATH: `${join(world, "b")}:/usr/bin:/bin` } }).status).toBe(1);
    const kept = join(TMP, "npm-kept");
    mkdirSync(join(kept, "calls"), { recursive: true });
    const heard = spawnSync("/usr/bin/perl", [`-I${RECORD}`, join(RECORD, "finish.pl"), "world", world, kept, "a"], { encoding: "utf8" });
    expect({ rc: heard.status, err: heard.stderr }).toEqual({ rc: 0, err: "" });
    const fixed = readFileSync(join(world, "o/clock.start"), "utf8").split("\n")[2] ?? "";
    expect(field(calls(kept, "a")[0]?.line ?? "", /"node":\["([^"]*)"/)).toBe(`npm root ${world.replace(dirname(world), fixed)}`);
  }, 60_000);

  test("outside the sandbox nothing is recorded, whatever the environment says", () => {
    const keep = join(TMP, "no-sandbox");
    mkdirSync(keep);
    const heard = start(RECORD, ["log.test.sh"], { BIONIC_SANDBOX_KEEP: keep, BIONIC_FENCE_RUN: TMP });
    expect(heard.rc).toBe(REFUSED);
    expect(heard.err).toContain("not inside the sandbox");
    expect(readdirSync(keep)).toEqual([]);
  });
});
