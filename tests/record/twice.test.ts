// Two makings are the same but for the listed fields, and the comparison that says so sees a difference where there is one.
import "../preload.ts";
import { afterAll, beforeAll, describe, expect, test } from "bun:test";
import { spawnSync } from "node:child_process";
import { appendFileSync, existsSync, mkdirSync, readdirSync, readFileSync, renameSync, utimesSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { ROOT } from "../../tools/ts/sandbox.ts";
import { calls, COMMIT, content, copy, first, type Heard, lines, put, RECORD, record, recordTwice, replace, repository, second, start, TMP, unlock } from "./recordings.ts";

afterAll(unlock);
beforeAll(recordTwice, 600_000);

describe("TWICE", () => {
  const same = (a: string, b: string): Heard => start(RECORD, ["same", a, b]);
  const all = /^all: (\d+) calls, (\d+) the same, 0 of them [a-z, ]+, (\d+) differ/m;

  test("two makings differ in the listed fields and in nothing else", () => {
    const heard = same(first, second);
    expect(heard.out).toMatch(all);
    const [, made, alike] = all.exec(heard.out) ?? [];
    expect(Number(made)).toBe(calls(first, "log").length + calls(first, "doctor").length);
    expect({ alike, rc: heard.rc, out: heard.rc === 0 ? "" : heard.out }).toEqual({ alike: made, rc: 0, out: "" });
  });

  const planted: readonly (readonly [string, (made: string) => void, RegExp])[] = [
    ["a changed word of an answer", (made) => {
      const [, , call] = calls(made, "log");
      if (call === undefined) throw new Error("no third call");
      const id = put(made, `${content(made, call.out)}x`);
      replace(made, "log", 2, (line) => line.replace(`"out":{"id":"${call.out}"`, `"out":{"id":"${id}"`));
    }, /^log call 3 .*: out$/m],
    ["a changed exit code", (made) => { replace(made, "log", 2, (line) => line.replace(/"code":\d+/, '"code":97')); }, /^log call 3 .*: code$/m],
    ["a file more in the folder after", (made) => {
      const [, , call] = calls(made, "log");
      if (call === undefined) throw new Error("no third call");
      const id = put(made, `f 0644 1800032400.000000 ${put(made, "new\n")} a-new-file\n${content(made, call.after)}`);
      replace(made, "log", 2, (line) => line.replace(`"after":"${call.after}"`, `"after":"${id}"`));
    }, /^log call 3 .*: after \(a-new-file/m],
    ["a file's time", (made) => {
      const [, , call] = calls(made, "log");
      if (call === undefined) throw new Error("no third call");
      const id = put(made, content(made, call.after).replace(/^(d \d+ )(\d+)/, (_, head: string, time: string) => `${head}${Number(time) + 1}`));
      replace(made, "log", 2, (line) => line.replace(`"after":"${call.after}"`, `"after":"${id}"`));
    }, /^log call 3 .*: after \(h \(time\)/m],
    ["a call left out", (made) => { replace(made, "log", calls(made, "log").length - 1, () => undefined); }, /^log call \d+ .*: call$/m],
  ];
  for (const [name, plant, seen] of planted) {
    test(`the comparison sees ${name}`, () => {
      const made = copy(`plant-${name.replaceAll(/\W/g, "-")}`, second);
      plant(made);
      const heard = same(first, made);
      expect(heard.out).toMatch(seen);
      expect(heard.rc).toBe(1);
    });
  }

  test("a call that its test killed in one making is said and shifts no other", () => {
    const made = copy("killed", second);
    replace(made, "log", 2, () => undefined);
    appendFileSync(join(made, "unended.tsv"), "log\t3\n");
    const heard = same(first, made);
    expect(heard).toMatchObject({ rc: 0, err: "" });
    expect(heard.out).toMatch(/^log call 3 .*: not ended in the second, for its test killed it$/m);
    expect(same(made, first).out).toMatch(/^log call 3 .*: not ended in the first, for its test killed it$/m);
    // A call that is gone and was not killed is one difference, and the calls after it are still held to their own.
    const gone = copy("gone", second);
    replace(gone, "log", 2, () => undefined);
    expect(same(first, gone).out).toMatch(/^log: \d+ calls, 1 differ$/m);
  });

  test("calls compared without times may differ in a time that stands in a name and in a commit's short name, and in no other number", () => {
    const list = join(TMP, "loose.tsv");
    writeFileSync(list, "beside\ttest\tlog .*\tthe test starts several at once\n");
    const answering = (name: string, text: string): string => {
      const made = copy(`loose-${name}`, second);
      const [, , call] = calls(made, "log");
      if (call === undefined) throw new Error("no third call");
      const id = put(made, text);
      replace(made, "log", 2, (line) => line.replace(`"out":{"id":"${call.out}"`, `"out":{"id":"${id}"`));
      return made;
    };
    const loosely = (a: string, b: string): Heard => {
      const heard = spawnSync("/usr/bin/perl", [`-I${RECORD}`, join(RECORD, "finish.pl"), "same", a, b, list], { encoding: "utf8" });
      return { rc: heard.status ?? -1, out: heard.stdout, err: heard.stderr };
    };
    const one = answering("one", "ruling r1800032409 of claim_1800032409.state\n");
    expect(loosely(one, answering("two", "ruling r1800032412 of claim_1800032411.state\n"))).toMatchObject({ rc: 0, err: "" });
    expect(loosely(one, answering("three", "ruling r2800032409 of claim_1800032409.state\n")).out).toMatch(/^log call 3 .*: out$/m);
    // A commit's name holds its time, and an answer often gives the first seven or twelve digits of it alone.
    const landed = answering("landed", "landed @ efb3d21, tag at efb3d21883da, 1234567 bytes, defaced\n");
    expect(loosely(landed, answering("later", "landed @ 78152ba, tag at 78152babf24b, 1234567 bytes, defaced\n"))).toMatchObject({ rc: 0, err: "" });
    expect(loosely(landed, answering("longer", "landed @ efb3d21, tag at efb3d21883da, 1234568 bytes, defaced\n")).out).toMatch(/^log call 3 .*: out$/m);
    expect(loosely(landed, answering("worded", "landed @ efb3d21, tag at efb3d21883da, 1234567 bytes, effaced\n")).out).toMatch(/^log call 3 .*: out$/m);
  });

  test("the doctor's cost of a program start may differ in its width too, on a loaded machine, and its verdict may not", () => {
    const page = (name: string, row: string): string => {
      const made = copy(`starts-${name}`, second);
      const at = calls(made, "doctor").findIndex(({ door }) => door === "payload/scripts/doctor.sh");
      const own = content(made, calls(made, "doctor")[at]?.out ?? "");
      const other = own.replace(/^.* starts .*$/m, row);
      expect(other).not.toBe(own);
      const id = put(made, other);
      replace(made, "doctor", at, (line) => line.replace(/"out":\{"id":"[0-9a-f]{40}"/, `"out":{"id":"${id}"`));
      return made;
    };
    const fits = "every timed wall fits its limit at this cost";
    const quick = page("quick", `  v starts     0.1 ms   ${fits}`);
    for (const [name, cost] of [["two", "10.0 ms  "], ["three", "100.0 ms "]] as const) expect(same(quick, page(name, `  v starts     ${cost}${fits}`))).toMatchObject({ rc: 0, err: "" });
    for (const [name, row] of [["word", "  v starts     10.0 ms  1 timed wall(s) would overrun at this cost"], ["mark", `  x starts     10.0 ms  ${fits}`]] as const) {
      const heard = same(quick, page(name, row));
      expect(heard.rc).toBe(1);
      expect(heard.out).toMatch(/^doctor call \d+ payload\/scripts\/doctor\.sh : out$/m);
      expect(heard.out).toMatch(/^all: .* 1 differ in out 1$/m);
    }
  });

  test("a call whose input is a word drawn at random is still held to all it answers and does", () => {
    const list = join(TMP, "input.tsv");
    writeFileSync(list, "typed\tinput\tlog 3\tthe test types back a word that is drawn at random\n");
    const given = (name: string, at: number, text: string): string => {
      const made = copy(`input-${name}`, second);
      const id = put(made, text);
      replace(made, "log", at, (line) => line.replace(/"stdin":\{[^}]*\}/, `"stdin":{"id":"${id}","kind":"pipe"}`));
      expect(calls(made, "log")[at]?.line).toContain(id);
      return made;
    };
    const held = (a: string, b: string): Heard => {
      const heard = spawnSync("/usr/bin/perl", [`-I${RECORD}`, join(RECORD, "finish.pl"), "same", a, b, list], { encoding: "utf8" });
      expect(heard.stderr).toBe("");
      expect(heard.stdout).toMatch(new RegExp(`^log: ${calls(first, "log").length} calls, `, "m"));
      return { rc: heard.status ?? -1, out: heard.stdout, err: heard.stderr };
    };
    const one = given("one", 2, "cbkfjl\n");
    const two = given("two", 2, "odcjej\n");
    expect(held(one, two).out).not.toMatch(/^log call 3 .*\bstdin\b/m);
    expect(held(given("fourth", 3, "cbkfjl\n"), given("fourth-too", 3, "odcjej\n")).out).toMatch(/^log call 4 .*\bstdin\b/m);
    const other = put(two, `f 0644 1800032400.000000 ${put(two, "x\n")} beside\n`);
    replace(two, "log", 2, (line) => line.replace(/"after":"[0-9a-f]{40}"/, `"after":"${other}"`));
    expect(held(one, two).out).toMatch(/^log call 3 .*\bafter\b/m);
  });

  test("where a commit holds the run's own path its name may differ, in an answer and in a folder, and nothing beside it", () => {
    const list = join(TMP, "linked.tsv");
    writeFileSync(list, "linked\tcommit\tlog 3\tthe test commits a link that names a folder by its whole path\n");
    const linked = (name: string, at: number, commit: string, clock: string, mode = "0644"): string => {
      const made = copy(`linked-${name}`, second);
      const entry = (kind: string, how: string, text: string, called: string): string => `${kind} ${how} 1800032400.000000 ${put(made, text)} ${called}\n`;
      const git = entry("d", "0755", entry("d", "0755", entry("f", "0444", `the object ${commit}`, commit), "objects") + entry("f", "0644", Buffer.from(commit, "hex").toString("latin1"), "index"), ".git");
      const after = put(made, git + entry("f", mode, `${commit} ${clock}\n`, "ref"));
      const out = put(made, `kept commit=${commit.slice(0, 12)} at ${clock}\n`);
      replace(made, "log", at, (line) => line.replace(/"out":\{"id":"[0-9a-f]{40}"/, `"out":{"id":"${out}"`).replace(/"after":"[0-9a-f]{40}"/, `"after":"${after}"`));
      return made;
    };
    const held = (a: string, b: string): string => {
      const heard = spawnSync("/usr/bin/perl", [`-I${RECORD}`, join(RECORD, "finish.pl"), "same", a, b, list], { encoding: "utf8" });
      expect(heard.stderr).toBe("");
      expect(heard.stdout).toMatch(new RegExp(`^log: ${calls(first, "log").length} calls, `, "m"));
      return /^log call .*$/m.exec(heard.stdout)?.[0] ?? "";
    };
    const [x, y] = ["a12247d578dbcaea6fd89db4fb65124136e57939", "a73970e09d5314b4ac1e203daf4e0d6e82c67947"] as const;
    const one = linked("one", 2, x, "1800032410");
    expect(held(one, linked("two", 2, y, "1800032410"))).toBe("");
    expect(held(one, linked("later", 2, y, "1800032411"))).toMatch(/^log call 3 .*: out, after \(ref\)$/);
    expect(held(one, linked("open", 2, y, "1800032410", "0666"))).toMatch(/^log call 3 .*: after \(ref \(kind or mode\)\)$/);
    expect(held(linked("fourth", 3, x, "1800032410"), linked("fourth-too", 3, y, "1800032410"))).toMatch(/^log call 4 .*: out, after \(/);
  });

  test("without the stand-in clock two makings differ", () => {
    const tools = join(TMP, "real-clock/tools/record");
    repository("real-clock");
    const standIn = readFileSync(join(tools, "standin.pl"), "utf8");
    const real = standIn.replace("  go('-r', int(World::now()), @ARGV);", "  go(@ARGV);");
    expect(real).not.toBe(standIn);
    writeFileSync(join(tools, "standin.pl"), real);
    const heard = same(first, record("third", tools, ["log.test.sh"]));
    expect(heard.rc).toBe(1);
    expect(Number(all.exec(heard.out)?.[3])).toBeGreaterThan(0);
  }, 300_000);

  /** What the pinned clock says after a sleep of three seconds that was ended early, and after one of two that ran out. */
  function clock(name: string, tools: string, file = "a.test.sh"): readonly number[] {
    const world = join(TMP, name, "r01");
    mkdirSync(world, { recursive: true });
    expect(start(tools, ["stand-ins", world, "1800032400"]).rc).toBe(0);
    // It is ended once it has said when it would end, which on a busy machine takes a while.
    const script = `sleep 3 & p=$!; until [ -s '${world}/o/clock' ]; do /bin/sleep 0.05; done; kill $p; /bin/sleep 3.2; date +%s; sleep 2; date +%s\n`;
    writeFileSync(join(world, file), script);
    const heard = spawnSync("/bin/bash", [join(world, file)], { encoding: "utf8", env: { ...process.env, PATH: `${join(world, "b")}:/usr/bin:/bin` } });
    return heard.stdout.trim().split("\n").map(Number);
  }
  test("a sleep moves the clock at its end, and one ended early never does", () => {
    expect(clock("clock", RECORD)).toEqual([1800032400, 1800032402]);
    // The same of a program beside the test: a script of its own may sleep, and then ask how long it took.
    expect(clock("clock-beside", RECORD, "planted.sh")).toEqual([1800032400, 1800032402]);
    repository("late-clock");
    const tools = join(TMP, "late-clock/tools/record");
    const world = readFileSync(join(tools, "World.pm"), "utf8");
    writeFileSync(join(tools, "World.pm"), world.replace('"x $who\\n"', '""'));
    expect(clock("late", tools)).toEqual([1800032403, 1800032405]);
  }, 60_000);

  test("a sleep that only keeps a process alive never moves the clock, in a test, in a door and beside them", () => {
    // What a sleep of <n> seconds says of the clock at its start: the pinned second it would move it to, and how many looks it
    // counts. Each has a world of its own, for a sleep that is ended writes in its world's clock a moment later.
    const says = (name: string, n: number, env: Readonly<Record<string, string>> = {}): readonly [string, string] => {
      const world = join(TMP, `alive-${name}-${n}`, "r01");
      mkdirSync(world, { recursive: true });
      expect(start(RECORD, ["stand-ins", world, "1800032400"]).rc).toBe(0);
      const said = join(world, "o/clock");
      writeFileSync(join(world, name), `sleep ${n} & p=$!; for i in {1..30}; do [ -s o/clock ] || [ -s o/naps ] || /bin/sleep 0.1; done; kill $p\n`);
      expect(spawnSync("/bin/bash", [name], { cwd: world, env: { PATH: `${join(world, "b")}:/usr/bin:/bin`, ...env } }).status).toBe(0);
      const naps = join(world, "o/naps");
      return [/^\d+\.\d+ (\d+)\./.exec(readFileSync(said, "utf8"))?.[1] ?? "", existsSync(naps) ? readFileSync(naps, "utf8").trim() : ""];
    };
    expect([says("a.test.sh", 5), says("a.test.sh", 600)]).toEqual([["1800032405", ""], ["", ""]]);
    expect([says("door.sh", 5, { REC_IN: "0001" }), says("door.sh", 60, { REC_IN: "0001" })]).toEqual([["1800032405", ""], ["", ""]]);
    // A stand-in runner sleeps a second over and over until it is ended, so a second beside the test is a look.
    expect([says("other.sh", 1), says("other.sh", 2), says("other.sh", 12), says("other.sh", 600)]).toEqual([["", "0 1"], ["1800032402", ""], ["1800032412", ""], ["", ""]]);
  }, 60_000);

  test("a random number of a test is the world's next, in a prelude too, and is taken out again of what is kept", () => {
    const text = 'echo "a$RANDOM" $RANDOM "b\\$RANDOM" $(echo "$RANDOM") "$(bash -c \'echo $RANDOM\')"\n';
    const heard = (name: string): readonly string[] => {
      const world = join(TMP, name, "r01");
      mkdirSync(world, { recursive: true });
      expect(start(RECORD, ["stand-ins", world, "1800032400"]).rc).toBe(0);
      const perl = (what: string, input: string): string => spawnSync("/usr/bin/perl", [`-I${RECORD}`, "-MWorld", "-e", `World::enter(shift); local $/; print World::${what}`, world], { encoding: "utf8", input }).stdout;
      const tapped = perl('tapped(<STDIN>, "p/tests/a.prelude.sh")', text);
      expect(perl("untapped(<STDIN>)", tapped)).toBe(text);
      return spawnSync("/bin/bash", ["-c", tapped], { encoding: "utf8", env: { PATH: "/usr/bin:/bin" } }).stdout.trim().split(" ");
    };
    const one = heard("random-one");
    expect(one).toEqual(["a10001", "10002", "b$RANDOM", "10003", "10004"]);
    expect(heard("random-two")).toEqual(one);
  }, 60_000);

  test("a door a test starts in the root folder reads its here-documents, and the text kept says what the test says", () => {
    const world = join(TMP, "root", "r01");
    mkdirSync(world, { recursive: true });
    expect(start(RECORD, ["stand-ins", world, "1800032400"]).rc).toBe(0);
    const text = "said=\"$( cd / && env A=1 bash -c 'pwd; cat <<< held' 2>&1 )\"; echo \"$said\"\ncd /usr && pwd\n";
    const heard = spawnSync("/usr/bin/perl", [`-I${RECORD}`, "-MWorld", "-e", 'World::enter(shift); my $t = World::tapped(shift, "p/tests/a.test.sh"); print $t, "==\\n", World::untapped($t)', world, text], { encoding: "utf8" });
    const [tapped = "", kept] = heard.stdout.split("==\n");
    expect(kept).toBe(text);
    expect(spawnSync("/bin/bash", ["-c", tapped], { encoding: "utf8", env: { PATH: "/usr/bin:/bin" } }).stdout).toBe(`${world}\nheld\n/usr\n`);
  }, 60_000);

  test("two builds a test starts at once go one after the other, and the text kept says what the test says", () => {
    const world = join(TMP, "builds", "r01");
    mkdirSync(world, { recursive: true });
    expect(start(RECORD, ["stand-ins", world, "1800032400"]).rc).toBe(0);
    const text = "x\ntt_build 1900 & tt_build 11700 & wait\ny & z & wait\n";
    const heard = spawnSync("/usr/bin/perl", [`-I${RECORD}`, "-MWorld", "-e", 'World::enter(shift); my $t = World::tapped(shift, "p/tests/a.test.sh"); print $t, "==\\n", World::untapped($t)', world, text], { encoding: "utf8" });
    expect(heard.stdout.split("==\n")).toEqual(["x\ntt_build 1900; tt_build 11700\ny & z & wait\n", text]);
  }, 60_000);

  test("a sum of a text with a field that cannot repeat is compared by that text", () => {
    // A door that prints a sum, its length and a file's name made of it, recorded alone in a world of its own.
    const summed = (name: string, text: string): string => {
      const world = join(TMP, name, "r01");
      for (const one of ["p/hooks", "t", "h", "o"]) mkdirSync(join(world, one), { recursive: true });
      const door = join(world, "p/hooks/door.sh");
      const body = `s="$(printf '%s' "${text}" | cksum | tr ' ' -)"; echo "digest=$s"; : > "$TMPDIR/claim-of-\${s%-*}"\n`;
      writeFileSync(door, `#!/bin/bash\n${body}`);
      for (const [file, holds] of [["test", "a"], ["commit", COMMIT]] as const) writeFileSync(join(world, "o", file), holds);
      expect(start(RECORD, ["stand-ins", world, "1800032400"]).rc).toBe(0);
      // The clock starts at a whole second. A folder made just before it may be of the second before, so each is dated after it.
      for (const one of ["p/hooks", "p", "t", "h"]) utimesSync(join(world, one), new Date(), new Date());
      writeFileSync(door, `#!/bin/bash\n[ "\${BASH_SOURCE[0]}" != "$0" ] || . ${world}/o/tap.sh; ${body}`);
      expect(spawnSync("/bin/bash", [door], { cwd: world, env: { PATH: `${join(world, "b")}:/usr/bin:/bin`, TMPDIR: join(world, "t") } }).status).toBe(0);
      const kept = join(TMP, `${name}-kept`);
      mkdirSync(join(kept, "calls"), { recursive: true });
      expect(spawnSync("/usr/bin/perl", [`-I${RECORD}`, join(RECORD, "finish.pl"), "world", world, kept, "a"], { encoding: "utf8" })).toMatchObject({ status: 0, stderr: "" });
      for (const file of ["commit", "made-in"]) writeFileSync(join(kept, file), COMMIT);
      return kept;
    };
    const one = summed("sum-one", "a run of pid 4711");
    const out = content(one, calls(one, "a")[0]?.out ?? "");
    expect(out).toMatch(/^digest=\d+-17\n$/);
    const other = summed("sum-two", "a run of pid 53280");
    expect(content(other, calls(other, "a")[0]?.out ?? "")).toMatch(/^digest=\d+-18\n$/);
    expect(same(one, other)).toMatchObject({ rc: 0 });
    // Another text is another sum: in the answer, and in the name of the file beside the door's own text.
    expect(same(one, summed("sum-three", "a job of pid 4711")).out).toMatch(/^a call 1 .*: out, before \(p\/hooks\/door\.sh\), after \(p\/hooks\/door\.sh and 2 more\)$/m);
  }, 60_000);

  test("a sum taken again of the same text is noted once", () => {
    const world = join(TMP, "sums-twice", "r01");
    mkdirSync(world, { recursive: true });
    expect(start(RECORD, ["stand-ins", world, "1800032400"]).rc).toBe(0);
    const line = "for i in 1 2 3; do echo \"in $PWD\" | cksum; echo pid 4711 | cksum; echo plain | cksum; done | sort -u | grep -c .";
    const heard = spawnSync("/bin/bash", ["-c", line], { cwd: world, encoding: "utf8", env: { PATH: `${join(world, "b")}:/usr/bin:/bin` } });
    expect(heard.stdout.trim()).toBe("3");
    expect(lines(join(world, "o/sums")).map((one) => one.split("\t")[2])).toEqual(["cksum", "cksum-hex", "cksum", "cksum-hex"]);
  }, 60_000);

  test("a text is searched once for what cannot repeat, whether it holds such a field or not", () => {
    const world = join(TMP, "searched", "r01");
    mkdirSync(world, { recursive: true });
    expect(start(RECORD, ["stand-ins", world, "1800032400"]).rc).toBe(0);
    // Each sum is taken in a process of its own, as a door's are; each search of a text asks for the fields once.
    const searches = (kind: string, sum: string, text: string): string[] => [1, 2, 3].map(() => {
      const program = "my $n = 0; { no warnings; my $f = \\&World::fields; *World::fields = sub { $n++; $f->() } } World::enter(shift); World::summed(@ARGV); print $n";
      const heard = spawnSync("/usr/bin/perl", [`-I${RECORD}`, "-MWorld", "-e", program, world, kind, sum, text], { encoding: "utf8" });
      expect(heard).toMatchObject({ status: 0, stderr: "" });
      return heard.stdout;
    });
    expect(searches("cksum", "1001", "a run of pid 4711")).toEqual(["1", "0", "0"]);
    expect(searches("cksum", "1002", "a script that holds no such field")).toEqual(["1", "0", "0"]);
    expect(searches("sha256", "ab".repeat(32), "another text that holds none")).toEqual(["1", "0", "0"]);
    // Only the text with the field is noted, so what is kept of a run is the same as if every text were searched each time.
    expect(lines(join(world, "o/sums")).map((one) => one.split("\t")[0])).toEqual(["1001", "000003e9"]);
  }, 60_000);

  test("a world's store of git is the same where the repository borrows its objects from one the sandbox closes", () => {
    const repo = repository("borrower");
    writeFileSync(join(repo, ".git/objects/info/alternates"), `${spawnSync("git", ["rev-parse", "--path-format=absolute", "--git-common-dir"], { cwd: ROOT, encoding: "utf8" }).stdout.trim()}/objects\n`);
    const tags = spawnSync("git", ["for-each-ref", "--format=create %(refname) %(objectname)", "refs/tags"], { cwd: ROOT, encoding: "utf8" }).stdout;
    expect(spawnSync("git", ["update-ref", "--stdin"], { cwd: repo, input: tags }).status).toBe(0);
    // A run of the sandbox makes the commit's repository once. Without it, this one is made from the repository that borrows.
    const own = join(process.env["BIONIC_FENCE_RUN"] ?? "", "g");
    const aside = `${own}.aside`;
    const open = (at: string): void => { expect(spawnSync("/bin/chmod", ["-R", "u+w", at]).status).toBe(0); };
    open(own);
    renameSync(own, aside);
    let heard: Heard;
    try {
      heard = same(first, record("borrowed", join(repo, "tools/record"), ["log.test.sh"]));
    } finally {
      if (existsSync(own)) { open(own); renameSync(own, join(TMP, "made-anew")); }
      renameSync(aside, own);
    }
    expect({ rc: heard.rc, out: heard.rc === 0 ? "" : heard.out }).toEqual({ rc: 0, out: "" });
  }, 300_000);

  test("a script of the test's own that sleeps a second to be found at work is found for three", () => {
    const world = join(TMP, "work", "r01");
    mkdirSync(world, { recursive: true });
    expect(start(RECORD, ["stand-ins", world, "1800032400"]).rc).toBe(0);
    writeFileSync(join(world, "one.sh"), "sleep 1\n");
    const took = (words: readonly string[]): number => {
      const began = performance.now();
      expect(spawnSync("/bin/bash", words, { cwd: world, env: { PATH: `${join(world, "b")}:/usr/bin:/bin` } }).status).toBe(0);
      return performance.now() - began;
    };
    expect(took(["one.sh"])).toBeGreaterThan(3000);
    expect(took(["-c", "sleep 1; :"])).toBeLessThan(2900);
  }, 60_000);

  test("diff compares what is no file, such as a pipe, as it does outside the sandbox, which closes /tmp", () => {
    const world = join(TMP, "piped-diff", "r01");
    mkdirSync(world, { recursive: true });
    expect(start(RECORD, ["stand-ins", world, "1800032400"]).rc).toBe(0);
    for (const [name, text] of [["one", "a\n"], ["two", "b\n"]] as const) writeFileSync(join(world, name), text);
    const said = (line: string): string => {
      const heard = spawnSync("/bin/bash", ["-c", line], { cwd: world, encoding: "utf8", env: { PATH: `${join(world, "b")}:/usr/bin:/bin` } });
      return `${heard.status} ${heard.stdout}${heard.stderr}`;
    };
    const change = "@@ -1 +1 @@\n-a\n+b\n";
    expect(said("echo b | diff -u --label was --label is one -")).toBe(`1 --- was\n+++ is\n${change}`);
    expect(said("echo b | diff -u one -")).toMatch(/^1 --- one\t.*\n\+\+\+ -\t.*\n@@ -1 \+1 @@\n-a\n\+b\n$/);
    expect(said("echo b | diff -q - one")).toBe("1 Files - and one differ\n");
    expect(said("echo a | diff one -")).toBe("0 ");
    expect(said("echo b | diff one - absent")).toMatch(/^2 usage: diff /);
    // Bash names a pipe of its own /dev/fd/<n>.
    expect(said("diff <(echo a) <(echo b); diff -q one <(echo a)")).toBe("0 1c1\n< a\n---\n> b\n");
    expect(said("diff -q <(echo b) one")).toMatch(/^1 Files \/dev\/fd\/\d+ and one differ\n$/);
    // A device is no file either, and diff keeps what it reads from one in the same way.
    expect(said("diff -u --label was --label is /dev/null one")).toBe("1 --- was\n+++ is\n@@ -0,0 +1 @@\n+a\n");
    // Where both are files the system's diff answers for itself, a `-` that is a label and no file among its words.
    expect(said("echo c | diff -u -L - --label is one two")).toBe(`1 --- -\n+++ is\n${change}`);
    expect(readdirSync(join(world, "o")).filter((name) => name.startsWith("in."))).toEqual([]);
  }, 60_000);

  test("a process stopped for good while it holds a lock keeps no other waiting", () => {
    const world = join(TMP, "stopped-lock", "r01");
    mkdirSync(world, { recursive: true });
    expect(start(RECORD, ["stand-ins", world, "1800032400"]).rc).toBe(0);
    const held = `/usr/bin/perl -MFcntl=:flock -e 'open my $h, ">>", "o/naps.lock" or die; flock $h, LOCK_EX; print "held\\n"; close STDOUT; sleep 60' > held & h=$!
      until [ -s held ]; do /bin/sleep 0.05; done; kill -STOP $h; sleep 0.1; echo $?; kill -KILL $h`;
    const began = performance.now();
    const heard = spawnSync("/bin/bash", ["-c", held], { cwd: world, encoding: "utf8", env: { PATH: `${join(world, "b")}:/usr/bin:/bin` }, timeout: 20_000 });
    expect({ out: heard.stdout, quick: performance.now() - began < 8000 }).toEqual({ out: "0\n", quick: true });
  }, 60_000);

  test("a second slept in a line given to a shell moves the clock inside a door, and one in a loop does not", () => {
    const world = join(TMP, "line", "r01");
    mkdirSync(world, { recursive: true });
    expect(start(RECORD, ["stand-ins", world, "1800032400"]).rc).toBe(0);
    const said = (line: string): number => {
      const heard = spawnSync("/bin/bash", ["-c", line], { cwd: world, encoding: "utf8", env: { PATH: `${join(world, "b")}:/usr/bin:/bin`, REC_IN: "0001" } });
      return Number(heard.stdout.trim()) - 1800032400;
    };
    expect([said("for i in 1 2; do sleep 1; done; date +%s"), said("sleep 1; date +%s")]).toEqual([0, 1]);
  }, 60_000);

  test("a trace of git begins with the words the test gave it", () => {
    const world = join(TMP, "traced-git", "r01");
    mkdirSync(world, { recursive: true });
    expect(start(RECORD, ["stand-ins", world, "1800032400"]).rc).toBe(0);
    const line = "git init -q r && GIT_TRACE2_EVENT=$PWD/trace git -C r status --porcelain && git -C r log --oneline; cat trace";
    const heard = spawnSync("/bin/bash", ["-c", line], { cwd: world, encoding: "utf8", env: { PATH: `${join(world, "b")}:/usr/bin:/bin`, HOME: world } });
    expect(heard.stdout).toMatch(/"argv":\["git","-C","r",.*"status","--porcelain"\]/);
  }, 60_000);

  test("git's first branch is main in every home, unless the test itself says otherwise", () => {
    const world = join(TMP, "branch", "r01");
    mkdirSync(join(world, "empty"), { recursive: true });
    expect(start(RECORD, ["stand-ins", world, "1800032400"]).rc).toBe(0);
    const branch = (name: string, env: Readonly<Record<string, string>>): string => {
      const path = `${join(world, "b")}:/usr/bin:/bin`;
      return spawnSync("/bin/bash", ["-c", `git init -q '${world}/${name}' && git -C '${world}/${name}' symbolic-ref --short HEAD`], { encoding: "utf8", env: { PATH: path, HOME: join(world, "empty"), ...env } }).stdout.trim();
    };
    writeFileSync(join(world, "trunk.config"), "[init]\n\tdefaultBranch = trunk\n");
    expect([branch("none", {}), branch("own", { GIT_CONFIG_GLOBAL: join(world, "trunk.config") }), branch("off", { GIT_CONFIG_GLOBAL: "/dev/null", GIT_CONFIG_NOSYSTEM: "1" })]).toEqual(["main", "trunk", "master"]);
  }, 60_000);

  test("what git stores holds neither the run's path nor the recorder's words, and gives both back", () => {
    const world = join(TMP, "stored", "r01");
    const door = "#!/bin/bash\n# a door\necho $PPID.json\n";
    mkdirSync(join(world, "p/hooks"), { recursive: true });
    writeFileSync(join(world, "p/hooks/door.sh"), door);
    expect(start(RECORD, ["stand-ins", world, "1800032400"]).rc).toBe(0);
    const heard = spawnSync("/bin/bash", ["-c", `cd '${world}' && git init -q r && git init -q r2 && cd r && mkdir hooks && cp ../p/hooks/door.sh hooks/ && echo 'at ${world}/r' > plan
      git config user.name a; git config user.email a@example.invalid; git add . && git commit -qm 'in ${world}' && git worktree add -q ../w 2>/dev/null; cd ../w || exit 1
      git status --porcelain; cat plan hooks/door.sh; echo ==; git show HEAD:plan; git log --format=%s; echo ==; /usr/bin/git show HEAD:plan HEAD:hooks/door.sh; /usr/bin/git log --format=%s`],
      { encoding: "utf8", env: { ...process.env, PATH: `${join(world, "b")}:/usr/bin:/bin` } });
    const [files, printed, stored] = heard.stdout.split("==\n");
    const tapped = door.replace("echo $PPID.json", `[ "\${BASH_SOURCE[0]}" != "$0" ] || . ${world}/o/tap.sh; echo \${REC_PPID:-$PPID}.json`);
    const run = dirname(world);
    const fixed = readFileSync(join(world, "o/clock.start"), "utf8").split("\n")[2] ?? "";
    expect({ files, printed, err: heard.stderr }).toEqual({ files: `at ${world}/r\n${tapped}`, printed: `at ${world}/r\nin ${world}\n`, err: "" });
    expect(stored).toBe(`at ${world}/r\n${door}in ${world}\n`.replaceAll(run, fixed));
  });

  test("each listed field has a pattern the judge can read, and its reason", () => {
    const rows = lines(join(RECORD, "cannot-repeat.tsv")).filter((one) => !one.startsWith("#")).map((one) => one.split("\t"));
    expect(rows.length).toBeGreaterThan(3);
    for (const [name, where, pattern, reason, more] of rows) {
      expect({ name, where: ["text", "line", "file", "time", "input", "commit", "test"].includes(where ?? ""), more }).toEqual({ name, where: true, more: undefined });
      expect(() => new RegExp(pattern ?? "(", "gm")).not.toThrow();
      expect(reason ?? "").toMatch(/\w+ \w+ \w+/);
    }
  });
});
