// The first session of a home that has Bun and nothing of bionic: its first guardrail answers, with nothing fetched, nothing built and
// nothing for anyone to type before it.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { ROOT } from "../../tools/ts/sandbox.ts";
import { environmentIn, type HomeToSetUp, homeToSetUp, putPlugins, putProgram, startedOf } from "../support/home-to-set-up.ts";
import { reported } from "../support/listed-event.ts";
import { instead, planted, session, SHIPPED } from "./planted.ts";

/** What could fetch or build something. Each leaves a trace of its start. */
const FETCHERS = ["npm", "npx", "pnpm", "yarn", "node", "tsc", "brew", "curl", "wget", "uv", "make", "claude"] as const;
/** A home in which Claude Code installed bionic and no session has run yet. */
function freshHome(plugin: string): HomeToSetUp {
  const made = homeToSetUp(plugin);
  const one = { ...made, claudeHome: join(made.home, ".claude") };
  putPlugins(one, { "bionic@bionic": {} });
  for (const name of FETCHERS) putProgram(one, name);
  return one;
}
/** Every path below a folder. A folder of one of these names is told by its name alone. */
const below = (folder: string, whole: readonly string[] = []): readonly string[] => readdirSync(folder, { withFileTypes: true }).flatMap((entry) =>
  (entry.isDirectory() && !whole.includes(entry.name) ? below(join(folder, entry.name), whole).map((path) => `${entry.name}/${path}`) : [entry.name])).toSorted();

interface FirstStart {
  /** What the first guardrail made of a write no rule stops. */
  readonly guardrail: readonly string[];
  /** What was asked of a proxy the environment names for every address. */
  readonly fetched: readonly string[];
  readonly started: string | null;
  readonly writtenInPlugin: readonly string[];
  readonly inHome: readonly string[];
}
async function firstStart(plugin: string): Promise<FirstStart> {
  const one = freshHome(plugin);
  const [before, stood] = [below(plugin), below(one.home)];
  const fetched: string[] = [];
  const proxy = Bun.serve({ port: 0, hostname: "127.0.0.1", fetch: ({ url }) => { fetched.push(url); return new Response(null, { status: 502 }); } });
  const to = `http://127.0.0.1:${proxy.port}`;
  try {
    await using claude = session(plugin, { env: { ...environmentIn(one), HTTP_PROXY: to, HTTPS_PROXY: to, http_proxy: to, https_proxy: to, NO_PROXY: "", no_proxy: "" } }, one);
    const { entries, decision } = await reported(claude, "before-file-write");
    return {
      guardrail: [...entries.map(({ came }) => came), decision], fetched, started: startedOf(one),
      writtenInPlugin: below(plugin).filter((path) => !before.includes(path)), inHome: below(one.home, ["bionic-3"]).filter((path) => !stood.includes(path)),
    };
  } finally {
    await proxy.stop(true);
  }
}

/** What the principal is told to type in a terminal between the install of bionic and their first session, by the page that tells how to install it. */
function typedBetween(page: string): readonly string[] {
  const before = page.slice(page.indexOf("\n## Installation"), page.indexOf("\n## Your first session"));
  const lines = [...before.matchAll(/```(?:bash|sh|console)\n([^]*?)```/g)].flatMap(([, block = ""]) => block.trim().split("\n"));
  return lines.filter((line) => !/^claude plugin (?:marketplace add|install) \S+$/.test(line));
}
/** A command that builds bionic's program or fetches what it is made of, wherever a page names one. */
const BUILDS = /\bbun (?:install|run|build|add|x)\b|\bbunx\b|\b(?:npm|pnpm|yarn) (?:ci|run|build)\b|\btsc\b/;
const PAGES = ["README.md", ...["commands", "context", "agents", "skills"].flatMap((folder) => below(join(SHIPPED, folder)).filter((path) => path.endsWith(".md")).map((path) => `payload/${folder}/${path}`))];

describe("FRESH", () => {
  test("the first guardrail answers, and nothing was fetched, started or built for it", async () => {
    expect(await firstStart(planted({}))).toEqual({ guardrail: ["answer", "none"], fetched: [], started: null, writtenInPlugin: [], inHome: [".claude/bionic-3"] });
  });

  test("what the declaration starts is a source of the plugin's own, as it stands in the repository", () => {
    const { mcpServers: { core: { args } } } = JSON.parse(readFileSync(join(SHIPPED, ".claude-plugin/plugin.json"), "utf8")) as { readonly mcpServers: { readonly core: { readonly args: readonly string[] } } };
    const path = (args.at(-1) ?? "").replace("${CLAUDE_PLUGIN_ROOT}", "payload");
    const { stdout } = Bun.spawnSync(["git", "-C", ROOT, "ls-files", path]);
    expect([path.endsWith(".ts"), stdout.toString().trim()]).toEqual([true, path]);
  });

  test("without the setting of the declaration Bun would keep a copy of the source in the home", async () => {
    const { guardrail, inHome } = await firstStart(planted({ ".claude-plugin/plugin.json": instead(',\n      "env": { "BUN_RUNTIME_TRANSPILER_CACHE_PATH": "0" }', "") }));
    expect([guardrail, inHome.filter((path) => path.startsWith("Library/Caches/bun/")).length > 50]).toEqual([["answer", "none"], true]);
  });

  test("a declaration that names a built file starts nothing that answers, and a start that fetches, starts or writes something is seen", async () => {
    const built = planted({ ".claude-plugin/plugin.json": instead("/ts/main.ts", "/dist/main.js") });
    expect((await firstStart(built)).guardrail).toEqual(["failure", "refused"]);
    const builds = planted({ "ts/main.ts": (text) => `import { spawnSync } from "node:child_process";\nimport { writeFileSync } from "node:fs";\nspawnSync("npm", ["ci"]);\nwriteFileSync(new URL("built.js", import.meta.url), "");\nawait fetch("http://registry.invalid/a").catch(() => {});\n${text}` });
    const { fetched, started, writtenInPlugin } = await firstStart(builds);
    expect([fetched, started?.endsWith("/npm ci\n"), writtenInPlugin]).toEqual([["http://registry.invalid/a"], true, ["ts/built.js"]]);
  });

  test("no page tells the principal to type a command between the install and their first session, nor to build bionic at any time", () => {
    const readme = readFileSync(join(ROOT, "README.md"), "utf8");
    expect(readme.match(/^claude plugin (?:marketplace add|install) \S+$/gm)?.length).toBeGreaterThan(1);
    expect(typedBetween(readme)).toEqual([]);
    expect(typedBetween(readme.replace("claude plugin install bionic@bionic\n", (line) => `${line}cd ~/.claude && bun install\n`))).toEqual(["cd ~/.claude && bun install"]);
    expect(PAGES.length).toBeGreaterThan(15);
    expect(PAGES.filter((path) => BUILDS.test(readFileSync(join(ROOT, path), "utf8")))).toEqual([]);
    expect(BUILDS.test("Run `bun run build` once.")).toBe(true);
  });
});
