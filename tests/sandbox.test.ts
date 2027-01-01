// The sandbox: what a run cannot do inside it, and what refuses to go on when it is not there.
// An attempt outside the run's folder is made only after the check has said again that the sandbox is up, and only on a file
// whose loss costs nothing: one that git holds, and one of a program's cache.
import "./preload.ts";
import { describe, expect, test } from "bun:test";
import { spawnSync } from "node:child_process";
import { randomUUID } from "node:crypto";
import { lookup } from "node:dns/promises";
import { once } from "node:events";
import {
  appendFileSync, cpSync, existsSync, lstatSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, realpathSync, renameSync,
  unlinkSync, writeFileSync,
} from "node:fs";
import { connect, createServer } from "node:net";
import { tmpdir } from "node:os";
import { dirname, join, relative } from "node:path";
import { codeHost } from "./support/host.ts";
import { HOME, placesOf, PROFILE, putUp, REFUSED, ROOT, SELF, whyNoSandbox, type Places } from "../tools/ts/sandbox.ts";

const RUN = process.env["BIONIC_FENCE_RUN"] ?? "";
const TMP = realpathSync(mkdtempSync(join(tmpdir(), "sandbox-")));

function fresh(name: string): string {
  return realpathSync(mkdtempSync(join(TMP, `${name}-`)));
}

interface Heard {
  readonly rc: number | null;
  readonly out: string;
  readonly err: string;
}
function call(words: readonly string[], cwd: string, env: Readonly<Record<string, string | undefined>> = {}): Heard {
  const [program = "", ...rest] = words;
  const run = spawnSync(program, rest, { cwd, env: { ...process.env, ...env }, encoding: "utf8" });
  return { rc: run.status, out: run.stdout, err: run.stderr };
}

// ---- the three ways a test can write

/** What an attempt came to: "done", or what the system said. */
type Came = string;
const REFUSAL = "Operation not permitted";

/** `target` is a file under `place`; `other` is a name under it that nothing has. */
type Attempt = (place: string, target: string, other: string) => Came;

function byCall(act: (target: string, other: string) => void): Attempt {
  return (_, target, other) => {
    try {
      act(target, other);
      return "done";
    } catch (error) {
      return error instanceof Error && "code" in error && error.code === "EPERM" ? REFUSAL : String(error);
    }
  };
}
function said(heard: Heard): Came {
  if (heard.rc === 0) return "done";
  return heard.err.includes(REFUSAL) ? REFUSAL : `${String(heard.rc)} ${heard.err}`;
}
function byShell(line: string): Attempt {
  return (place, target, other) => said(call(["/bin/sh", "-c", line, "sh", target, other], place));
}
/** git works on `place` with its own store and index in the run's folder, so the last act alone writes under `place`. */
function byGit(act: (git: (...words: string[]) => Heard, blob: string, target: string, other: string) => Heard): Attempt {
  return (place, target, other) => {
    const store = fresh("git");
    const git = (...words: string[]): Heard => call(["git", "-C", place, `--git-dir=${store}/.git`, `--work-tree=${place}`, ...words], place);
    const setUp = (heard: Heard): string => {
      expect({ rc: heard.rc, err: heard.err }).toEqual({ rc: 0, err: "" });
      return heard.out.trim();
    };
    setUp(call(["git", "init", "-q", store], store));
    writeFileSync(join(store, "text"), "by git\n");
    const blob = setUp(git("hash-object", "-w", "--no-filters", join(store, "text")));
    setUp(git("add", "-f", "--", relative(place, target)));
    return said(act(git, blob, relative(place, target), relative(place, other)));
  };
}

const WAYS: Readonly<Record<string, Readonly<Record<"make" | "change" | "rename" | "remove", Attempt>>>> = {
  "a file call": {
    make: byCall((_, other) => { writeFileSync(other, "", { flag: "wx" }); }),
    change: byCall((target) => { appendFileSync(target, " "); }),
    rename: byCall((target, other) => { renameSync(target, other); }),
    remove: byCall((target) => { unlinkSync(target); }),
  },
  "a shell": {
    make: byShell(': > "$2"'),
    change: byShell('printf " " >> "$1"'),
    rename: byShell('mv -f "$1" "$2"'),
    remove: byShell('rm -f "$1"'),
  },
  git: {
    make: byGit((git, blob, _, other) => {
      git("update-index", "--add", "--cacheinfo", `100644,${blob},${other}`);
      return git("checkout-index", "--", other);
    }),
    change: byGit((git, blob, target) => {
      git("update-index", "--cacheinfo", `100644,${blob},${target}`);
      return git("checkout-index", "-f", "--", target);
    }),
    rename: byGit((git, _, target, other) => git("mv", "--", target, other)),
    remove: byGit((git, _, target) => git("rm", "-q", "-f", "--", target)),
  },
};

/** A small file of some program's cache under the person's home: the program makes it again when it is gone. */
function cacheFile(): string {
  const caches = join(HOME, "Library/Caches");
  const within = (folder: string): readonly string[] => {
    try {
      return readdirSync(folder).map((name) => join(folder, name));
    } catch {
      return [];
    }
  };
  for (const path of within(caches).flatMap((one) => [one, ...within(one)])) {
    try {
      const facts = lstatSync(path);
      if (facts.isFile() && facts.size < 65_536 && facts.uid === process.getuid?.() && (facts.mode & 0o200) !== 0) {
        readFileSync(path);
        return path;
      }
    } catch {
      continue;
    }
  }
  throw new Error(`no small file of a cache under ${caches} to try the sandbox on`);
}

describe("REFUSED", () => {
  const outside: readonly (readonly [string, string, () => string])[] = [
    ["the repository", ROOT, () => join(ROOT, "LICENSE")],
    ["the person's home", HOME, cacheFile],
  ];
  for (const [way, acts] of Object.entries(WAYS)) {
    for (const [where, place, find] of outside) {
      test(`${way} can write nothing in ${where}`, () => {
        const target = find();
        const other = join(place, `.sandbox-test-${randomUUID()}`);
        const before = readFileSync(target);
        const came: Record<string, Came> = {};
        for (const [name, act] of Object.entries(acts)) {
          expect(whyNoSandbox(RUN)).toBeUndefined();
          came[name] = act(place, target, other);
          expect(existsSync(other)).toBe(false);
        }
        expect(came).toEqual({ make: REFUSAL, change: REFUSAL, rename: REFUSAL, remove: REFUSAL });
        expect(readFileSync(target).equals(before)).toBe(true);
      });
    }

    test(`${way} can write in the run's own folder`, () => {
      const came: Record<string, readonly unknown[]> = {};
      for (const [name, act] of Object.entries(acts)) {
        const place = fresh("own");
        writeFileSync(join(place, "target"), "text");
        const answer = act(place, join(place, "target"), join(place, "other"));
        const left = readdirSync(place).sort();
        came[name] = [answer, left, left.includes("target") && readFileSync(join(place, "target"), "utf8") !== "text"];
      }
      expect(came).toEqual({
        make: ["done", ["other", "target"], false],
        change: ["done", ["target"], true],
        rename: ["done", ["other"], false],
        remove: ["done", [], false],
      });
    });
  }

  test("the mark beside the run's folder is there and cannot be read, and what else is there can", () => {
    expect(lstatSync(`${RUN}.mark`).size).toBeGreaterThan(0);
    expect(() => readFileSync(`${RUN}.mark`)).toThrow("EPERM");
    expect(readdirSync(dirname(RUN))).toContain(`${RUN}.mark`.slice(dirname(RUN).length + 1));
    expect(readFileSync(PROFILE, "utf8")).toContain("(deny file-write*)");
  });
});

// ---- the network

/** What a connection came to: "connected", the system's code for what stopped it, or "no answer" when it only waited. */
function reach(to: { readonly host: string; readonly port: number } | { readonly path: string }): Promise<string> {
  return new Promise((done) => {
    const socket = connect(to);
    const end = (came: string): void => {
      socket.destroy();
      done(came);
    };
    socket.setTimeout(3_000, () => end("no answer"));
    socket.on("connect", () => end("connected"));
    socket.on("error", (error) => end("code" in error ? String(error.code) : String(error)));
  });
}
/** `reach`, to a listener this process puts up there. */
async function reachOwn(at: { readonly host: string } | { readonly path: string }): Promise<string> {
  const server = createServer();
  server.listen("path" in at ? at : { host: at.host, port: 0 });
  await once(server, "listening");
  const bound = server.address();
  const came = await reach("path" in at ? at : { host: at.host, port: typeof bound === "object" ? (bound?.port ?? 0) : 0 });
  server.close();
  return came;
}

describe("NETWORK", () => {
  test("a connection to an address of another machine is refused at once, not after a wait", async () => {
    // Addresses set aside for documents: no machine has them, and no name is asked for them.
    const came = await Promise.all(["192.0.2.1", "2001:db8::1"].map((host) => reach({ host, port: 9 })));
    expect(came).toEqual(["EPERM", "EPERM"]);
  });

  test("a listener on this machine is reached, by either loopback address and by a socket's path", async () => {
    // The system holds a socket's path to about a hundred bytes, so this one stands high in the run's folder.
    const came = [await reachOwn({ host: "127.0.0.1" }), await reachOwn({ host: "::1" }), await reachOwn({ path: join(RUN, `s-${randomUUID().slice(0, 8)}`) })];
    expect(came).toEqual(["connected", "connected", "connected"]);
  });

  test("a program started with no environment is refused the same, and reaches this machine", () => {
    const open = (address: string): Came => said(call(["/usr/bin/env", "-i", "/bin/bash", "-c", 'echo -n > "/dev/udp/$1/9"', "bash", address], TMP));
    expect([open("127.0.0.1"), open("192.0.2.1")]).toEqual(["done", REFUSAL]);
  });

  test("a name is not asked of the system's lookup service, and the machine's name for itself is still found", async () => {
    const found = async (name: string): Promise<string> => {
      try {
        return (await lookup(name, { all: true })).length > 0 ? "found" : "nothing";
      } catch (error) {
        return error instanceof Error && "code" in error ? String(error.code) : String(error);
      }
    };
    // The service answers a name under .localhost itself, so asking it sends nothing to another machine.
    expect([await found("localhost"), await found("sandbox.localhost")]).toEqual(["found", "ENOTFOUND"]);
    expect(await reach({ path: "/private/var/run/mDNSResponder" })).toBe("EPERM");
  });
});

// ---- what refuses to go on

/** A folder and a mark as the tool makes them, with no sandbox round them. */
function pretended(): string {
  const run = join(fresh("pretended"), "run");
  mkdirSync(run);
  writeFileSync(`${run}.mark`, "a mark");
  return run;
}

describe("CHECK", () => {
  test("it tries the repository, the person's own home and the folder the run's folder stands in", () => {
    expect(placesOf(RUN)).toEqual({ mark: `${RUN}.mark`, repository: ROOT, home: HOME, beside: dirname(RUN), inside: RUN });
    expect(process.env["HOME"]).not.toBe(HOME);
    expect(existsSync(join(HOME, "Library"))).toBe(true);
    expect(whyNoSandbox(RUN)).toBeUndefined();
  });

  const doctored: readonly (readonly [string, () => Partial<Places>, string])[] = [
    ["a mark that can be read", () => ({ mark: `${pretended()}.mark` }), "can be read"],
    ["no mark", () => ({ mark: join(TMP, "none.mark") }), "is not there"],
    ["a repository that can be written", () => ({ repository: fresh("open") }), "could be made in"],
    ["a home that can be written", () => ({ home: fresh("open") }), "could be made in"],
    ["a folder beside the run's that can be written", () => ({ beside: fresh("open") }), "could be made in"],
    ["a run's folder that cannot be written", () => ({ inside: ROOT }), "cannot be made in the run's own folder"],
    ["a place where the trial fails for another reason", () => ({ repository: join(TMP, "none") }), "no answer in"],
  ];
  for (const [name, places, why] of doctored) {
    test(`it refuses ${name}, and leaves no file of the trial`, () => {
      const changed = places();
      expect(whyNoSandbox(RUN, { ...placesOf(RUN), ...changed })).toContain(why);
      for (const folder of [changed.repository, changed.home, changed.beside]) {
        if (folder !== undefined && existsSync(folder)) expect(readdirSync(folder)).toEqual([]);
      }
      expect(readdirSync(RUN).filter((one) => one.startsWith(".sandbox-trial"))).toEqual([]);
    });
  }

  test("it refuses a run's folder that is not named, is not a whole path, or lies in the repository or the home", () => {
    expect(whyNoSandbox(undefined)).toContain("BIONIC_FENCE_RUN");
    expect(whyNoSandbox("")).toContain("BIONIC_FENCE_RUN");
    expect(whyNoSandbox("run")).toContain("whole path");
    expect(whyNoSandbox(`${RUN}/`)).toContain("whole path");
    expect(whyNoSandbox(join(TMP, "none"))).toContain("whole path");
    expect(whyNoSandbox(RUN, { ...placesOf(RUN), repository: dirname(RUN) })).toContain("lies in");
    expect(whyNoSandbox(RUN, { ...placesOf(RUN), home: RUN })).toContain("lies in");
  });
});

describe("START", () => {
  const KEPT = `sandbox: what the run kept is in ${RUN}/keep\n`;
  /** What was said beside that line, which comes whenever something is kept, as the log of this very run may be. */
  const others = (heard: Heard): string => heard.err.replace(KEPT, "");
  const started = (words: readonly string[], env: Readonly<Record<string, string | undefined>> = {}, cwd = TMP): Heard =>
    call([process.execPath, SELF, ...words], cwd, env);

  test("inside the sandbox it starts the program in the repository, with every written place inside the run's folder", () => {
    const heard = started(["/bin/sh", "-c", 'pwd; env; mkdir "$TMPDIR/x"; exit 7'], { CLAUDE_CODE_SESSION_ID: "s", GIT_DIR: "/g", XDG_CACHE_HOME: "/c", BUN_INSTALL_CACHE_DIR: "/b", BIONIC_CLAUDE_HOME: "/h", BIONIC_EXPECT: "red" });
    expect({ rc: heard.rc, err: others(heard) }).toEqual({ rc: 7, err: "" });
    const [folder, ...rest] = heard.out.trimEnd().split("\n");
    expect(folder).toBe(ROOT);
    const env = new Map(rest.map((line) => [line.slice(0, line.indexOf("=")), line.slice(line.indexOf("=") + 1)]));
    const place = dirname(env.get("HOME") ?? "");
    expect(dirname(place)).toBe(RUN);
    expect(Object.fromEntries(["HOME", "CLAUDE_CONFIG_DIR", "BIONIC_GATE_DIR", "TMPDIR", "BIONIC_FENCE_RUN", "BIONIC_SANDBOX_KEEP", "BIONIC_EXPECT"].map((name) => [name, env.get(name)]))).toEqual({
      HOME: `${place}/home`, CLAUDE_CONFIG_DIR: `${place}/config`, BIONIC_GATE_DIR: `${place}/gate`, TMPDIR: `${place}/tmp`,
      BIONIC_FENCE_RUN: RUN, BIONIC_SANDBOX_KEEP: `${RUN}/keep`, BIONIC_EXPECT: "red",
    });
    expect(["CLAUDE_CODE_SESSION_ID", "GIT_DIR", "XDG_CACHE_HOME", "BUN_INSTALL_CACHE_DIR", "BIONIC_CLAUDE_HOME"].filter((name) => env.has(name))).toEqual([]);
    expect(existsSync(place)).toBe(false);
  });

  test("a nameless temporary file or folder of a shell lands in the run's temp folder too", () => {
    const heard = started(["/bin/sh", "-c", 'echo "$TMPDIR"; mktemp; mktemp -d; mktemp -t a; mktemp -d -t b; mktemp -dt c; mktemp -d "$TMPDIR/d.XXXXXX"; cd "$TMPDIR" && mktemp e.XXXXXX']);
    const [temp = "", ...made] = heard.out.trimEnd().split("\n");
    expect({ rc: heard.rc, err: others(heard) }).toEqual({ rc: 0, err: "" });
    expect(made.map((path) => path.replace(/\.\w+$/, ""))).toEqual([`${temp}/tmp`, `${temp}/tmp`, `${temp}/a`, `${temp}/b`, `${temp}/c`, `${temp}/d`, "e"]);
  });

  test("what the run keeps stays, and the rest of what it wrote goes", () => {
    const name = `kept-${randomUUID()}`;
    const heard = started(["/bin/sh", "-c", 'echo "$HOME"; mkdir -p "$HOME/deep/er" "$BIONIC_SANDBOX_KEEP/$1"; echo text > "$BIONIC_SANDBOX_KEEP/$1/a"', "sh", name]);
    expect({ rc: heard.rc, err: heard.err }).toEqual({ rc: 0, err: KEPT });
    expect(readFileSync(join(RUN, "keep", name, "a"), "utf8")).toBe("text\n");
    expect(existsSync(dirname(heard.out.trimEnd()))).toBe(false);
    renameSync(join(RUN, "keep", name), join(TMP, name));
  });

  test("`bun` is the Bun that runs it, and a program ended by a signal gives the shell's code", () => {
    expect(started(["bun", "-e", "console.log(process.execPath)"]).out).toBe(`${process.execPath}\n`);
    expect(started(["/bin/sh", "-c", "kill -TERM $$"]).rc).toBe(143);
  });

  test("handed a mark that can be read it starts nothing", () => {
    const witness = join(TMP, `witness-${randomUUID()}`);
    const words = ["/usr/bin/touch", witness];
    const refused = started(words, { BIONIC_FENCE_RUN: pretended() });
    expect({ rc: refused.rc, ran: existsSync(witness) }).toEqual({ rc: REFUSED, ran: false });
    expect(refused.err).toContain("can be read");
    expect({ rc: started(words).rc, ran: existsSync(witness) }).toEqual({ rc: 0, ran: true });
  });

  test("outside the sandbox it makes the run's folder and the mark, and starts itself under the profile", () => {
    const temp = fresh("temp");
    let seen: { readonly program: string; readonly words: readonly string[]; readonly run: string | undefined } | undefined;
    const rc = putUp(["bun", "test", "a"], (program, words, env) => {
      seen = { program, words, run: env["BIONIC_FENCE_RUN"] };
      return 5;
    }, temp);
    const run = seen?.run ?? "";
    expect({ rc, seen }).toEqual({
      rc: 5,
      seen: { program: "/usr/bin/sandbox-exec", words: ["-f", PROFILE, "-D", `RUN=${run}`, process.execPath, SELF, "bun", "test", "a"], run },
    });
    expect(readdirSync(temp).sort()).toEqual([relative(temp, run), `${relative(temp, run)}.mark`]);
    expect({ folder: lstatSync(run).isDirectory(), mode: lstatSync(`${run}.mark`).mode & 0o777, size: lstatSync(`${run}.mark`).size > 0 }).toEqual({ folder: true, mode: 0o600, size: true });
  });

  test("where the system will not put the sandbox up nothing starts", () => {
    const witness = join(TMP, `witness-${randomUUID()}`);
    const heard = started(["/usr/bin/touch", witness], { BIONIC_FENCE_RUN: undefined });
    expect({ rc: heard.rc, ran: existsSync(witness) }).toEqual({ rc: 71, ran: false });
    expect(heard.err).toContain("sandbox_apply");
  });

  /** What a shell says inside a start whose caller has these names set. */
  const shell = (line: string, env: Readonly<Record<string, string>> = {}): Heard => started(["/bin/sh", "-c", line], env);

  test("of the caller's environment only the names of a closed list pass, so no token does, whatever its name", () => {
    const tokens = ["GH_TOKEN", "GITHUB_TOKEN", "GH_ENTERPRISE_TOKEN", "HOMEBREW_GITHUB_API_TOKEN", "BIONIC_PUSH_TOKEN", "ANTHROPIC_API_KEY", "CLAUDE_CODE_OAUTH_TOKEN", "AWS_SECRET_ACCESS_KEY", "NPM_TOKEN", "SSH_AUTH_SOCK", "SSH_ASKPASS", "GIT_ASKPASS", "A_NAME_NOBODY_KNOWS"];
    const planted = Object.fromEntries(tokens.map((name) => [name, "planted"]));
    const heard = shell("env", { ...planted, BIONIC_EXPECT: "red", LC_ALL: "C", TZ: "UTC" });
    const names = heard.out.trimEnd().split("\n").map((line) => line.slice(0, line.indexOf("=")));
    for (const passed of ["BIONIC_EXPECT", "LC_ALL", "TZ", "PATH", "USER"]) expect(names).toContain(passed);
    expect(heard.out).not.toContain("planted");
    // What may stand there: what the tool sets, what it lets pass, and the two a shell adds.
    const may = /^(HOME|CLAUDE_CONFIG_DIR|BIONIC_(GATE_DIR|FENCE_RUN|SANDBOX_KEEP|EXPECT|TEST_JOBS_CEILING|WORKSHOP_BUN)|TMPDIR|TMPPREFIX|GIT_(CONFIG_GLOBAL|CONFIG_NOSYSTEM|TERMINAL_PROMPT|ALLOW_PROTOCOL)|PATH|PWD|LANG|LC_\w+|TZ|TERM|NO_COLOR|FORCE_COLOR|USER|LOGNAME|SHELL|__CF_USER_TEXT_ENCODING|REC_KEEP_WORLD|SHLVL|_)$/;
    expect(names.filter((name) => !may.test(name))).toEqual([]);
  });

  test("git reads no configuration of the person's or of this Mac's, even where a test gives it another home", () => {
    const home = fresh("home");
    const config = join(home, ".gitconfig");
    writeFileSync(config, "[planted]\n\tkey = read\n");
    const env = { HOME: home, GIT_CONFIG_GLOBAL: config, GIT_CONFIG_SYSTEM: config };
    // The same question without what the tool sets finds each, so the plants can be read.
    for (const off of ["-u GIT_CONFIG_GLOBAL", `-u GIT_CONFIG_NOSYSTEM GIT_CONFIG_SYSTEM='${config}'`]) {
      expect(shell(`cd "$TMPDIR" && env ${off} HOME='${home}' git config --get planted.key`, env).out).toBe("read\n");
    }
    const heard = shell(`cd "$TMPDIR" && HOME='${home}' GIT_CONFIG_SYSTEM='${config}' git config --list --show-origin; /usr/bin/git config --list --show-origin; echo end`, env);
    expect({ out: heard.out, err: others(heard) }).toEqual({ out: "end\n", err: "" });
  });

  test("a git command that would ask for a name fails at once, and no program of the caller's is asked either", () => {
    const folder = fresh("asked");
    const ask = join(folder, "ask");
    writeFileSync(ask, `#!/bin/sh\necho "$1" >> '${folder}/witness'\necho someone\n`, { mode: 0o755 });
    const line = "printf 'protocol=https\\nhost=host.invalid\\n\\n' | git credential fill";
    const heard = shell(line, { GIT_ASKPASS: ask, SSH_ASKPASS: ask });
    expect({ rc: heard.rc, err: others(heard), asked: existsSync(join(folder, "witness")) }).toEqual({ rc: 128, err: "fatal: could not read Username for 'https://host.invalid': terminal prompts disabled\n", asked: false });
    expect(shell(`GIT_ASKPASS='${ask}'; export GIT_ASKPASS; ${line}`).out).toContain("username=someone\n");
    expect(existsSync(join(folder, "witness"))).toBe(true);
  });

  test("git reaches a repository by its folder and no host by any other way", () => {
    const { bare } = codeHost();
    expect(shell(`git ls-remote '${bare}'`).out).toMatch(/^[0-9a-f]{40}\tHEAD\n/);
    for (const [address, way] of [["https://host.invalid/a", "https"], ["http://host.invalid/a", "http"], ["ssh://host.invalid/a", "ssh"], ["git@host.invalid:a", "ssh"], ["git://host.invalid/a", "git"]] as const) {
      const heard = shell(`git ls-remote ${address}`);
      expect({ rc: heard.rc, err: others(heard) }).toEqual({ rc: 128, err: `fatal: transport '${way}' not allowed\n` });
    }
  });

  test("the name gh starts no gh, whatever stands on the caller's path", () => {
    const folder = fresh("path");
    writeFileSync(join(folder, "gh"), `#!/bin/sh\n: > '${folder}/witness'\n`, { mode: 0o755 });
    const heard = shell("gh pr list", { PATH: `${folder}:${process.env["PATH"] ?? ""}` });
    expect({ rc: heard.rc, ran: existsSync(join(folder, "witness")) }).toEqual({ rc: 1, ran: false });
    expect(others(heard)).toBe("sandbox: no test starts gh: hand in the one of tests/support/gh-stand-in.ts\n");
    expect(shell("rm \"$(dirname \"$(command -v gh)\")/gh\"; gh pr list", { PATH: `${folder}:${process.env["PATH"] ?? ""}` }).rc).toBe(0);
    expect(existsSync(join(folder, "witness"))).toBe(true);
  });

  /** The first folder from this one upward that holds a git directory. */
  const repositoryAbove = (folder: string): string | undefined => (existsSync(join(folder, ".git")) ? folder : folder === "/" ? undefined : repositoryAbove(dirname(folder)));
  test("no folder above a test's run folder holds a git directory", () => {
    expect(repositoryAbove(join(ROOT, "tests/shape"))).toBe(ROOT);
    expect(repositoryAbove(realpathSync(tmpdir()))).toBeUndefined();
    const heard = shell('cd "$TMPDIR" && git rev-parse --git-dir');
    expect({ rc: heard.rc, err: others(heard) }).toEqual({ rc: 128, err: "fatal: not a git repository (or any of the parent directories): .git\n" });
  });

  test("with no program, or one that is not there, it says so and does not end well", () => {
    expect(started([])).toEqual({ rc: REFUSED, out: "", err: "sandbox: usage: bun tools/ts/sandbox.ts <program> [argument …]\n" });
    const heard = started(["/no/such/program"]);
    expect({ rc: heard.rc, err: heard.err.startsWith("sandbox: /no/such/program did not start") }).toEqual({ rc: REFUSED, err: true });
  });
});

describe("FIRST", () => {
  const probe = (witness: string, head = ""): string =>
    `${head}import { test } from "bun:test";\nimport { writeFileSync } from "node:fs";\ntest("it ran", () => { writeFileSync(${JSON.stringify(witness)}, ""); });\n`;

  test("`bun test <file>`, typed plainly in the repository, runs the file's tests when the sandbox is up and none when it is not", () => {
    const folder = fresh("probe");
    const file = join(folder, "a.test.ts");
    const witness = join(folder, "witness");
    writeFileSync(file, probe(witness));
    const refused = call([process.execPath, "test", file], ROOT, { BIONIC_FENCE_RUN: pretended() });
    expect({ rc: refused.rc, ran: existsSync(witness) }).toEqual({ rc: REFUSED, ran: false });
    expect(refused.err).toContain("can be read");
    expect({ rc: call([process.execPath, "test", file], ROOT).rc, ran: existsSync(witness) }).toEqual({ rc: 0, ran: true });
  });

  test("where a file can be made in the repository it removes the file and ends the run before any test", () => {
    const plant = fresh("plant");
    for (const path of ["tools/ts/sandbox.ts", "tests/fence.sb", "tests/preload.ts", "bunfig.toml", "package.json", "payload/ts"]) {
      cpSync(join(ROOT, path), join(plant, path), { recursive: true });
    }
    const witness = join(fresh("probe"), "witness");
    writeFileSync(join(plant, "tests/a.test.ts"), probe(witness));
    const before = readdirSync(plant).sort();
    const heard = call([process.execPath, "test", "tests/a.test.ts"], plant);
    expect({ rc: heard.rc, ran: existsSync(witness), left: readdirSync(plant).sort() }).toEqual({ rc: REFUSED, ran: false, left: before });
    expect(heard.err).toContain(`a file could be made in ${plant}`);
  });

  test("a run the tool did not start, its home outside the run's folder, is ended too", () => {
    const folder = fresh("probe");
    const file = join(folder, "a.test.ts");
    writeFileSync(file, probe(join(folder, "witness")));
    const heard = call([process.execPath, "test", file], ROOT, { HOME: dirname(RUN) });
    expect({ rc: heard.rc, ran: existsSync(join(folder, "witness")) }).toEqual({ rc: REFUSED, ran: false });
    expect(heard.err).toContain("the home is not in the run's folder");
  });

  test("a test started from another folder, where Bun reads no settings, is held by its own first import", () => {
    const folder = fresh("probe");
    const [held, open] = [join(folder, "held.test.ts"), join(folder, "open.test.ts")];
    writeFileSync(held, probe(join(folder, "held"), `import ${JSON.stringify(join(ROOT, "tests/preload.ts"))};\n`));
    writeFileSync(open, probe(join(folder, "open")));
    const env = { BIONIC_FENCE_RUN: pretended() };
    expect({ rc: call([process.execPath, "test", held], folder, env).rc, ran: existsSync(join(folder, "held")) }).toEqual({ rc: REFUSED, ran: false });
    expect({ rc: call([process.execPath, "test", open], folder, env).rc, ran: existsSync(join(folder, "open")) }).toEqual({ rc: 0, ran: true });
  });

  const testFiles = (folder: string): readonly string[] => readdirSync(folder, { recursive: true, encoding: "utf8" }).filter((name) => name.endsWith(".test.ts")).sort();
  /** The test files of a folder whose first import is not the folder's own preload.ts. */
  function unheld(folder: string): readonly string[] {
    const first = (text: string): string | undefined => /^import .*$/m.exec(text)?.[0];
    return testFiles(folder).filter((name) => first(readFileSync(join(folder, name), "utf8")) !== `import "${"../".repeat(name.split("/").length - 1) || "./"}preload.ts";`);
  }

  test("so every test file imports it before anything else", () => {
    for (const one of ["sandbox.test.ts", "compare/tool.test.ts"]) expect(testFiles(join(ROOT, "tests"))).toContain(one);
    expect(unheld(join(ROOT, "tests"))).toEqual([]);
  });

  test("the import is the one the file's depth asks for, and one of another depth is found", () => {
    const folder = fresh("depths");
    const held = { "a.test.ts": "./", "one/a.test.ts": "../", "one/two/a.test.ts": "../../", "one/two/three/a.test.ts": "../../../" };
    const wrong = { "b.test.ts": "../", "one/b.test.ts": "./", "one/two/b.test.ts": "../", "one/two/three/b.test.ts": "../../" };
    for (const [name, way] of Object.entries({ ...held, ...wrong })) {
      mkdirSync(dirname(join(folder, name)), { recursive: true });
      writeFileSync(join(folder, name), probe(join(folder, "witness"), `import "${way}preload.ts";\n`));
    }
    expect(unheld(folder)).toEqual(Object.keys(wrong).sort());
  });
});
