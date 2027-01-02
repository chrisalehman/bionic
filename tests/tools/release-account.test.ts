// The release of a project that goes to its code host as an account of its own. bionic asks a token for the one host it knows accounts of, so
// the remote here has that host's address. No push reaches it: git is sent to a proxy at which nothing listens, and a test has no network.
import "../preload.ts";
import { expect, test } from "bun:test";
import { spawnSync } from "node:child_process";
import { mkdirSync, mkdtempSync, readdirSync, readFileSync, realpathSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { WITH_BUN, type World } from "../start/planted.ts";
import type { ClaudeCode } from "../stub/claude-code.ts";
import { headOf, open, TESTS } from "../support/guarded-command.ts";
import { type Answer, type StandIn, ghStandIn } from "../support/gh-stand-in.ts";
import { git } from "../support/host.ts";
import { NONE_OPEN, page, readyWorld, VERSION } from "../support/release-world.ts";
import { runEntriesOf } from "../support/run-on-disk.ts";
import { answer, message, not } from "../support/tool-answers.ts";

const LIMIT = 60_000;
const PROXY = "http://127.0.0.1:9";
const accountWorld = (): World => readyWorld({ configuration: `regression-command: ${TESTS}\nhost-account: shop-bot\n`, then: (one) => {
  page(one);
  git(one.project, "config", "http.proxy", PROXY);
  git(one.project, "config", "remote.origin.url", "https://github.com/shop/app.git");
  git(one.project, "config", "remote.origin.pushurl", "https://github.com/shop/app.git");
} });

/** Made up here. The one gh gives is the only one a push may go by; the others stand where the person's own would. */
const tokenOf = (digits: string): string => ["gho", digits.repeat(9)].join("_");
const [GIVEN, IN_THE_ENVIRONMENT, OF_A_HELPER] = [tokenOf("4711"), tokenOf("1174"), tokenOf("7141")];
interface Account {
  readonly one: World;
  readonly gh: StandIn;
  readonly claude: ClaudeCode;
  /** The environment of each push git was started for. */
  readonly pushes: () => readonly string[];
  /** Whether the person's own helper was asked for a token. */
  readonly isHelperAsked: () => boolean;
}
/** The session in a home made for it, whose git has a helper, whose environment holds a token, and with a git before the real one that keeps what a push is started with. */
function account(answers: readonly Answer[]): Account {
  const one = accountWorld();
  const gh = ghStandIn(answers);
  const place = realpathSync(mkdtempSync(join(tmpdir(), "account-")));
  const [home, bin, kept] = [join(place, "home"), join(place, "bin"), join(place, "kept")];
  for (const folder of [home, bin, kept]) mkdirSync(folder);
  writeFileSync(join(bin, "git"), `#!/bin/sh\ncase " $* " in *" push "*) env > "$(mktemp '${kept}/push.XXXXXX')" ;; esac\nPATH='${WITH_BUN}' exec git "$@"\n`, { mode: 0o755 });
  writeFileSync(join(bin, "helper"), `#!/bin/sh\necho asked > '${kept}/helper'\necho username=somebody\necho password=${OF_A_HELPER}\n`, { mode: 0o755 });
  writeFileSync(join(home, ".gitconfig"), `[credential]\n\thelper = ${join(bin, "helper")}\n[http]\n\tproxy = ${PROXY}\n`);
  const env = { HOME: home, PATH: `${bin}:${dirname(gh.program)}:${WITH_BUN}`, GH_TOKEN: IN_THE_ENVIRONMENT, GITHUB_TOKEN: IN_THE_ENVIRONMENT };
  const names = (): readonly string[] => readdirSync(kept);
  return { one, gh, claude: open(one, { env }), isHelperAsked: () => names().includes("helper"), pushes: () => names().filter((name) => name !== "helper").map((name) => readFileSync(join(kept, name), "utf8")) };
}
const headerOf = (token: string): string => Buffer.from(`x-access-token:${token}`).toString("base64");

test("the token gh gives for the project's account goes to the push alone, and is in no answer, no file and no word of a command", async () => {
  const { one, gh, claude: opened, pushes, isHelperAsked } = account([{ to: ["auth", "token"], out: `${GIVEN}\n` }, ...NONE_OPEN]);
  await using claude = opened;
  const [text, failed] = await answer(claude, "release_publish", { version: VERSION });
  // It ends at the proxy, so nothing was asked of the host itself.
  expect([failed, text.includes("was not pushed")]).toEqual([true, true]);
  expect(text).toMatch(/127\.0\.0\.1 port 9\b/);
  expect(gh.asked().map(({ words }) => words.slice(0, 2).join(" "))).toEqual(["auth token", "auth token", "pr list"]);
  expect(pushes().map((env) => [GIVEN, IN_THE_ENVIRONMENT, OF_A_HELPER].map((token) => env.includes(headerOf(token)) || env.includes(token)))).toEqual([[true, false, false]]);
  expect(isHelperAsked()).toBe(false);
  await claude.endCore();
  const holding = (word: string): string => spawnSync("grep", ["-rlF", "-e", word, one.project, one.git, one.claudeHome, dirname(gh.program)], { encoding: "utf8" }).stdout;
  expect(holding("host-account: shop-bot")).toContain(".bionic/config.yaml");
  // The stand-in gives the token from its file of answers, and that is the one place it stands in.
  expect([holding(GIVEN).trimEnd(), holding(headerOf(GIVEN)), text.includes(GIVEN), text.includes(headerOf(GIVEN))]).toEqual([join(dirname(gh.program), "answers.json"), "", false, false]);
}, LIMIT);

test("where gh gives no token for the account nothing is pushed, whatever others the environment and the person's helper hold", async () => {
  const { one, gh, claude: opened, pushes, isHelperAsked } = account([{ to: ["auth", "token"], err: "no such account", code: 1 }, ...NONE_OPEN]);
  const [before, entries] = [headOf(one.project), runEntriesOf(one)];
  await using claude = opened;
  expect(await answer(claude, "release_publish", { version: VERSION })).toEqual(not(message("release-host-not-answered", { asked: "token", why: "no-token", said: "no such account", account: "shop-bot" })));
  expect([headOf(one.project), runEntriesOf(one), gh.asked().map(({ words }) => words.slice(0, 2).join(" ")), pushes(), isHelperAsked()]).toEqual([before, entries, ["auth token"], [], false]);
}, LIMIT);
