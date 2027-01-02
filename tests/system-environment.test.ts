// What the program finds on the machine before its first decision: the environment it was started in, the Bun that runs it, and
// what bionic 2.x left. Each case of the environment hands in one of its own, and the last one has the program's own.
import "./preload.ts";
import { describe, expect, expectTypeOf, test } from "bun:test";
import { chmodSync, mkdirSync, mkdtempSync, readdirSync, realpathSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { OLDEST_BUN } from "../payload/ts/core/version.ts";
import { ENVIRONMENT } from "../payload/ts/domain/install/offers.ts";
import { checkBun } from "../payload/ts/system/bun.ts";
import { EARLIER_PLACES, earlierLogIn, earlierRunsIn, MARKS } from "../payload/ts/system/earlier-version.ts";
import { childEnvironment, type Environment, type EnvironmentName, readEnvironment } from "../payload/ts/system/environment.ts";
import { fileAt, FINAL_BUILD } from "../tools/ts/recorded.ts";
import { leftByShell } from "./support/earlier-run.ts";

const TMP = realpathSync(mkdtempSync(join(tmpdir(), "system-")));

/** Every name the design's "The environment" gives, each with a value no other has. */
const LISTED = {
  HOME: "/home", PATH: "/bin:/usr/bin", TMPDIR: "/temp", LANG: "en_US.UTF-8", LC_ALL: "C", CLAUDE_CONFIG_DIR: "/claude",
  CLAUDE_PROJECT_DIR: "/project", CLAUDE_PLUGIN_ROOT: "/plugin", SSH_AUTH_SOCK: "/agent.sock", GH_TOKEN: "gh-token", GITHUB_TOKEN: "github-token",
  USER: "/user", ANTHROPIC_API_KEY: "model-key", ANTHROPIC_AUTH_TOKEN: "model-token", ANTHROPIC_BASE_URL: "https://host.invalid", CLAUDE_CODE_OAUTH_TOKEN: "sign-in-token",
  HTTPS_PROXY: "https://proxy.invalid", HTTP_PROXY: "http://proxy.invalid", NO_PROXY: "near.invalid", NODE_EXTRA_CA_CERTS: "/certificates",
  SHELL: "/bin/zsh", CLAUDE_CODE_ENABLE_TODO_TOOLS: "1", CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS: "0", CLAUDE_CODE_DISABLE_AUTO_MEMORY: "yes",
  BASH_MAX_TIMEOUT_MS: "1800000", CLAUDE_CODE_ENTRYPOINT: "cli", CLAUDE_CODE_SESSION_ATTENDED: "1", CLAUDE_PID: "80955",
};
/** Names a shell, Claude Code, Bun or 2.x sets, and no name of the list. */
const UNLISTED = {
  CLAUDE_CODE_SESSION_ID: "another-session", CLAUDE_CODE_VERSION: "unlisted-version", BIONIC_NOW_EPOCH: "1", BIONIC_CLAUDE_HOME: "/unlisted-home",
  BUN_OPTIONS: "--unlisted", GIT_DIR: "/unlisted-git", GH_HOST: "unlisted-host", AWS_SECRET_ACCESS_KEY: "unlisted-key", home: "/unlisted-case",
};
const PROGRAMS = ["git", "gh", "system", "model"] as const;
const there = (value: string) => ({ ok: true, value }) as const;

describe("NAMES", () => {
  test("those setup has set for every session are the ones setup writes", () => {
    expect(Object.keys(readEnvironment(LISTED).setForSessions).toSorted()).toEqual(Object.keys(ENVIRONMENT).toSorted());
  });

  test("each value is the one its name holds", () => {
    expect(readEnvironment({ ...UNLISTED, ...LISTED })).toEqual({
      home: there("/home"), claudeHome: there("/claude"), project: there("/project"), plugin: there("/plugin"), temp: there("/temp"),
      startedAs: "cli", attended: "1", isInsideAnother: true, longestShellCall: 1_800_000, shell: "/bin/zsh",
      setForSessions: { CLAUDE_CODE_ENABLE_TODO_TOOLS: "1", BASH_MAX_TIMEOUT_MS: "1800000", CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS: "0", CLAUDE_CODE_DISABLE_AUTO_MEMORY: "yes" },
    });
  });

  test("the names asked for are the names of the list and no other", () => {
    const asked = new Set<string>();
    const source = new Proxy<Readonly<Record<string, string>>>({ ...UNLISTED, ...LISTED }, {
      get: (all, name) => {
        asked.add(String(name));
        return typeof name === "string" ? all[name] : undefined;
      },
      ownKeys: () => {
        throw new Error("the whole environment was asked for");
      },
    });
    readEnvironment(source);
    for (const program of PROGRAMS) childEnvironment(program, source);
    expect([...asked].sort()).toEqual(Object.keys(LISTED).sort());
    expectTypeOf<EnvironmentName>().toEqualTypeOf<keyof typeof LISTED>();
  });

  test("a name outside the list, a session's id among them, is in no value", () => {
    const given = (source: Readonly<Record<string, string>>): string =>
      JSON.stringify([readEnvironment(source), ...PROGRAMS.map((program) => childEnvironment(program, source))]);
    expect(given({ ...UNLISTED, ...LISTED })).toBe(given(LISTED));
    for (const value of ["/home", "/claude", "gh-token"]) expect(given(LISTED)).toContain(value);
    expect(given(UNLISTED)).toBe(given({}));
  });

  test("no value of the environment holds a token or the agent's socket, and only the child each is for is given it", () => {
    const secrets = (value: unknown): readonly string[] => [LISTED.SSH_AUTH_SOCK, LISTED.GH_TOKEN, LISTED.GITHUB_TOKEN, LISTED.ANTHROPIC_API_KEY, LISTED.ANTHROPIC_AUTH_TOKEN, LISTED.CLAUDE_CODE_OAUTH_TOKEN].filter((one) => JSON.stringify(value).includes(one));
    expect(secrets(readEnvironment(LISTED))).toEqual([]);
    const shared = { HOME: "/home", PATH: "/bin:/usr/bin", TMPDIR: "/temp", LANG: "en_US.UTF-8", LC_ALL: "C" };
    expect(childEnvironment("system", LISTED)).toEqual(shared);
    expect(childEnvironment("git", LISTED)).toEqual({ ...shared, SSH_AUTH_SOCK: "/agent.sock" });
    expect(childEnvironment("gh", LISTED)).toEqual({ ...shared, GH_TOKEN: "gh-token", GITHUB_TOKEN: "github-token" });
    const { CLAUDE_CONFIG_DIR, USER, ANTHROPIC_API_KEY, ANTHROPIC_AUTH_TOKEN, ANTHROPIC_BASE_URL, CLAUDE_CODE_OAUTH_TOKEN, HTTPS_PROXY, HTTP_PROXY, NO_PROXY, NODE_EXTRA_CA_CERTS } = LISTED;
    expect(childEnvironment("model", LISTED)).toEqual({
      ...shared, CLAUDE_CONFIG_DIR, USER, ANTHROPIC_API_KEY, ANTHROPIC_AUTH_TOKEN, ANTHROPIC_BASE_URL, CLAUDE_CODE_OAUTH_TOKEN, HTTPS_PROXY, HTTP_PROXY, NO_PROXY, NODE_EXTRA_CA_CERTS,
    });
  });

  test("a child is given no name that is absent or empty", () => {
    expect(childEnvironment("gh", { PATH: "/bin", GH_TOKEN: "", LANG: undefined })).toEqual({ PATH: "/bin" });
  });
});

describe("VALUES", () => {
  const folders = [["home", "HOME"], ["claudeHome", "CLAUDE_CONFIG_DIR"], ["project", "CLAUDE_PROJECT_DIR"], ["plugin", "CLAUDE_PLUGIN_ROOT"], ["temp", "TMPDIR"]] as const;

  test("a folder that is no whole path is an error that names its name, never a folder", () => {
    for (const [value, name] of folders) {
      for (const wrong of ["folder", "./folder", "~/folder", " /folder"]) {
        expect({ name, wrong, read: readEnvironment({ ...LISTED, [name]: wrong })[value] }).toEqual({ name, wrong, read: { ok: false, error: { name, why: "not-a-whole-path" } } });
      }
    }
  });

  test("a folder whose name is absent or empty is an error, but for Claude's home and the temp folder", () => {
    for (const source of [{}, { HOME: "", CLAUDE_CONFIG_DIR: "", CLAUDE_PROJECT_DIR: "", CLAUDE_PLUGIN_ROOT: "", TMPDIR: "" }]) {
      const absent = (name: EnvironmentName) => ({ ok: false, error: { name, why: "absent" } }) as const;
      expect(readEnvironment(source)).toEqual({
        home: absent("HOME"), claudeHome: absent("HOME"), project: absent("CLAUDE_PROJECT_DIR"), plugin: absent("CLAUDE_PLUGIN_ROOT"), temp: there("/tmp"),
        startedAs: null, attended: null, isInsideAnother: false, longestShellCall: null, shell: null, setForSessions: {},
      });
    }
  });

  test("Claude's home is the folder its name gives, else .claude in the home", () => {
    const claudeHome = (source: Readonly<Record<string, string>>): Environment["claudeHome"] => readEnvironment(source).claudeHome;
    expect(claudeHome({ HOME: "/home" })).toEqual(there("/home/.claude"));
    expect(claudeHome({ CLAUDE_CONFIG_DIR: "/claude" })).toEqual(there("/claude"));
    expect(claudeHome({ HOME: "home" })).toEqual({ ok: false, error: { name: "HOME", why: "not-a-whole-path" } });
  });

  test("the longest shell call is a whole number of milliseconds, and nothing where the name is absent or holds anything else", () => {
    const longest = (held: string | undefined): number | null => readEnvironment({ BASH_MAX_TIMEOUT_MS: held }).longestShellCall;
    expect(["600000", "1", "0600000", "9007199254740991"].map(longest)).toEqual([600_000, 1, 600_000, 9_007_199_254_740_991]);
    for (const held of [undefined, "", "0", "-1", "+1", "1.5", "6e5", "0x10", " 600000", "600000\n", "600000ms", "ten", "9007199254740992", "٣"]) {
      expect({ held, read: longest(held) }).toEqual({ held, read: null });
    }
  });

  test("with nothing handed in, the environment is the program's own", () => {
    expect(readEnvironment()).toEqual(readEnvironment(process.env));
    expect(readEnvironment().home).toEqual(there(process.env["HOME"] ?? "none"));
    expect(childEnvironment("system")["PATH"]).toBe(process.env["PATH"] ?? "none");
  });
});

describe("BUN", () => {
  test("the Bun that runs this is new enough", () => {
    expect(checkBun()).toEqual(there(Bun.version));
  });

  test("a version is compared number by number, and an older one is an error that names both", () => {
    expect(OLDEST_BUN).toBe("1.5.0");
    for (const found of ["1.5.0", "1.5.1", "1.10.0", "1.5.10", "2.0.0", "10.0.0"]) expect(checkBun(found)).toEqual(there(found));
    for (const found of ["1.4.9", "1.4.10", "1.4.99", "1.0.0", "0.9.9", "0.10.0", ""]) expect(checkBun(found)).toEqual({ ok: false, error: { found, oldest: "1.5.0" } });
  });
});

describe("EARLIER-VERSION", () => {
  /** A project with a git directory and the record folders of the plans named. */
  function project(...plans: readonly string[]): { readonly root: string; readonly git: string; readonly record: (plan: string) => string } {
    const root = mkdtempSync(join(TMP, "project-"));
    const record = (plan: string): string => join(root, ".bionic/docs/record", plan);
    mkdirSync(join(root, ".git"));
    for (const plan of plans) mkdirSync(record(plan), { recursive: true });
    return { root, git: join(root, ".git"), record };
  }

  test("a run the shell left open is found under its plan's name, and one it ended is not", async () => {
    const { root, git, record } = project("wave-open", "wave-delivered", "wave-abandoned", "wave-between");
    for (const state of ["open", "delivered", "abandoned"] as const) leftByShell(root, join(record(`wave-${state}`), "run.log"), state);
    leftByShell(root, join(record("wave-between"), "run.log"), "none"); // as it stands while the shell writes the file of the state again
    expect(await earlierRunsIn(git)).toEqual({ ok: true, value: ["wave-between", "wave-open"] });
  });

  test("the plan's name comes back whole, whatever the shell escaped in it", async () => {
    const plans = ["v2.16.0-fix", "50%", "a%2Fb", "two words"];
    const { root, git, record } = project(...plans);
    for (const plan of plans) leftByShell(root, join(record(plan), "run.log"), "open");
    expect(await earlierRunsIn(git)).toEqual({ ok: true, value: plans.toSorted() });
  });

  test("the sign is one whole line, and a file of another kind is none", async () => {
    const { git } = project();
    const home = join(git, "bionic-seal");
    mkdirSync(home);
    const stem = (plan: string): string => join(home, `${plan}..bionic%2Fdocs%2Frecord%2F${plan}`);
    writeFileSync(`${stem("alone")}.keys`, "step=4\nstate=open\n");
    writeFileSync(`${stem("longer")}.keys`, "step=4\nstate=opened\n");
    writeFileSync(`${stem("inside")}.keys`, "step=state=open\nstate=delivered\n");
    for (const other of [".copy", ".approved", ".moved"]) writeFileSync(`${stem("other")}${other}`, "state=open\n");
    writeFileSync(join(home, ".keys.a1b2c3"), "step=4\nstate=open\n");
    writeFileSync(join(home, "a-name-of-another-form.keys"), "step=4\nstate=open\n");
    expect(await earlierRunsIn(git)).toEqual({ ok: true, value: ["a-name-of-another-form", "alone"] });
  });

  test("a project 2.x never ran in has no run, and a folder that cannot be read is an error and not an answer", async () => {
    const { root, git } = project();
    expect(await earlierRunsIn(git)).toEqual({ ok: true, value: [] });
    const home = join(git, "bionic-seal");
    mkdirSync(home);
    const keys = join(home, "a..bionic%2Fa.keys");
    writeFileSync(keys, "step=4\nstate=delivered\n");
    chmodSync(keys, 0);
    expect(await earlierRunsIn(git)).toEqual({ ok: false, error: { path: keys, code: "EACCES" } });
    chmodSync(home, 0);
    expect(await earlierRunsIn(git)).toEqual({ ok: false, error: { path: `${home}/`, code: "EACCES" } });
    chmodSync(home, 0o700);
    expect(await earlierLogIn(join(keys, "under-a-file"))).toEqual({ ok: false, error: { path: join(keys, "under-a-file/run.log"), code: "ENOTDIR" } });
    expect(readdirSync(root)).toEqual([".git"]);
  });

  test("with no git directory the sign is the log in the plan's record folder", async () => {
    const { record } = project("with", "without");
    writeFileSync(join(record("with"), "run.log"), "");
    expect(await earlierLogIn(record("with"))).toEqual({ ok: true, value: true });
    expect(await earlierLogIn(record("without"))).toEqual({ ok: true, value: false });
    expect(await earlierLogIn(record("no-folder"))).toEqual({ ok: true, value: false });
  });

  test("the marks are the shell's, to the byte", () => {
    const of = (path: string, name: string): readonly string[] => ["START", "END"].map((end) => new RegExp(`^${name}_${end}='(.*)'$`, "m").exec(fileAt(FINAL_BUILD, path))?.[1] ?? "none");
    expect<readonly string[]>([MARKS.shellStart.start, MARKS.shellStart.end]).toEqual(of("payload/scripts/lib/env.sh", "RC"));
    expect<readonly string[]>([MARKS.instructions.start, MARKS.instructions.end]).toEqual(of("payload/scripts/lib/env.sh", "PRINCIPLES"));
    expect<readonly string[]>([MARKS.exports.start, MARKS.exports.end]).toEqual(of("payload/scripts/lib/detect.sh", "BIONIC_ENV"));
  });

  test("each place is one the shell names, and no name of this version begins as one of them", () => {
    const said: Readonly<Record<string, readonly [string, string]>> = {
      ".bionic/tmp/": ["payload/scripts/lib/binding.sh", ".bionic/tmp/engaged-"],
      ".bionic/docs-root-told": ["hooks/engage.sh", "$BDIR/docs-root-told"],
      "bionic-seal/": ["payload/scripts/lib/seal.sh", "SEAL_HOME_NAME=bionic-seal\n"],
      "bionic-stamps": ["payload/scripts/booked.sh", "/bionic-stamps\""],
      "bionic-agent": ["payload/scripts/lib/worktree.sh", "$gd/bionic-agent\""],
      "bionic-tree": ["payload/scripts/lib/worktree.sh", "'%s/bionic-tree'"],
      "bionic/": ["payload/scripts/lib/detect.sh", "'%s/bionic/share"],
      "logs/": ["payload/scripts/lib/root.sh", "'%s/logs/%s-%s/"],
      "bionic-scratch-": ["payload/scripts/lib/roots.sh", "/bionic-scratch-$UID"],
      "bionic-held-": ["payload/scripts/lib/proof.sh", "/bionic-held-$$."],
    };
    const places: readonly string[] = Object.values(EARLIER_PLACES).flat();
    expect(places.toSorted()).toEqual(Object.keys(said).sort());
    for (const [place, [path, text]] of Object.entries(said)) expect({ place, said: fileAt(FINAL_BUILD, path).includes(text) }).toEqual({ place, said: true });
    for (const name of ["bionic-3/runs", "bionic-3-scratch-501", ".bionic/state/", ".bionic/docs/"]) expect(places.filter((place) => name.startsWith(place))).toEqual([]);
  });
});
