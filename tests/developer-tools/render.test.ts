// The pages as the renderer makes them: those the repository holds are what their templates and blocks give, and no shell file is read.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { spawnSync } from "node:child_process";
import { cpSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, realpathSync, symlinkSync, unlinkSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { OLDEST_BUN } from "../../payload/ts/core/version.ts";
import { ROLE_NAMES } from "../../payload/ts/domain/agents/roles.ts";
import { CORE_NOT_STARTED, FIRST_PRINCIPLES, PLAN_EDIT_HOW } from "../../payload/ts/messages/phrases.ts";
import { pagesIn } from "../../tools/ts/renames.ts";
import { onDisk, rendering, SUMS, sumsOf, type Tree, UNITS, wrongWith } from "../../tools/ts/render.ts";
import { writeTree } from "../../tools/ts/recorded.ts";
import { ROOT } from "../../tools/ts/sandbox.ts";
import { git } from "../support/host.ts";

const PLUGIN = "payload/.claude-plugin/plugin.json";

describe("RENDER", () => {
  const fresh = rendering(onDisk(ROOT));

  test("every page the repository holds is the one its template and blocks give", () => {
    expect(fresh.faults).toEqual([]);
    expect([...fresh.pages.keys()].filter((path) => path.startsWith("agents/"))).toEqual([...ROLE_NAMES].sort().map((role) => `agents/${role}.md`));
    for (const one of ["payload/commands/help.md", "payload/context/survival.md", "skills/canonical-sdlc/SKILL.md", "skills/canonical-sdlc/steps/9.md"]) expect([...fresh.pages.keys()]).toContain(one);
    expect(wrongWith(fresh.pages, onDisk(ROOT))).toEqual([]);
  });

  test("a page that says it was made has a template", () => {
    const made = UNITS.flatMap(({ pages }) => readdirSync(join(ROOT, pages)).map((name) => `${pages}/${name}`)).filter((path) => path.endsWith(".md") && readFileSync(join(ROOT, path), "utf8").includes("<!-- GENERATED FILE"));
    expect(made.sort()).toEqual([...fresh.pages.keys()].sort());
  });

  test("the tool that looks at the pages somebody writes passes over each that is made", () => {
    const written = pagesIn(UNITS.flatMap(({ templates, pages }) => [templates, pages]).flatMap((folder) => readdirSync(join(ROOT, folder)).map((name) => `${folder}/${name}`)));
    expect(written.filter((path) => fresh.pages.has(path))).toEqual([]);
    for (const one of ["skills/canonical-sdlc/operational-rules.md", "agents-src/templates/skills/canonical-sdlc/SKILL.md.tmpl"]) expect(written).toContain(one);
  });

  test("the file of sums has the sum of each page", () => {
    expect(readFileSync(join(ROOT, SUMS), "utf8")).toBe(sumsOf(fresh.pages));
    expect(sumsOf(new Map([["payload/a.md", "a\n"], ["agents/b.md", ""]])).split("\n").slice(4)).toEqual([
      "87428fc522803d31065e7bce3cf03fe475096631e5e07bbd7a0fde60c4cf25c7  a.md", "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855  agents/b.md", "",
    ]);
  });

  // The program's pages and its shell messages say both, so while the shell's copies stand they are held to these.
  test("the two phrases are those the shell's messages say", () => {
    for (const [path, name, phrase] of [["payload/scripts/lib/plan-read.sh", "PLAN_EDIT_HOW", PLAN_EDIT_HOW], ["payload/scripts/lib/opinion.sh", "FIRST_PRINCIPLES", FIRST_PRINCIPLES]] as const) {
      expect(readFileSync(join(ROOT, path), "utf8").split("\n").filter((line) => line.startsWith(`${name}=`))).toEqual([`${name}='${phrase}'`]);
    }
  });

  test("the file the pages name is the renderer, and no page names a file that is not there", () => {
    const named = [...fresh.pages.values(), sumsOf(fresh.pages)].flatMap((text) => [...text.matchAll(/(?:Rendered by|Written by|re-run `bun|^# `bun) ([^\s`]+)/gm)].map(([, path]) => path));
    expect(new Set(named)).toEqual(new Set(["tools/ts/render.ts"]));
    expect(named.length).toBeGreaterThan(fresh.pages.size);
  });

  test("the renderer reads the templates, the blocks and the plugin's declaration, and nothing else", () => {
    const disk = onDisk(ROOT);
    const read = new Set<string>();
    rendering({ ...disk, read: (path) => (read.add(path), disk.read(path)) });
    expect([...read].filter((path) => !/^agents-src\/(?:templates\/.+\.md\.tmpl|blocks\/[\w-]+\.md)$/.test(path))).toEqual([PLUGIN]);
    expect(read.size).toBeGreaterThan(fresh.pages.size);
  });
});

describe("the making of a page", () => {
  const ROLE = (name: string): string => `---\nname: ${name}\ndescription: What ${name} does, a: b. More of it.\nmodel: opus\neffort: high\n---\n<!-- GENERATED-HEADER -->\n`;
  const SKILL = "agents-src/templates/skills/canonical-sdlc/SKILL.md.tmpl";
  const FILES: Readonly<Record<string, string>> = {
    [PLUGIN]: '{ "version": "3.0.0-$&" }',
    "agents-src/blocks/one-block.md": "First @@PLAN_EDIT_HOW@@.\n\nlast\n\n\n",
    ...Object.fromEntries(ROLE_NAMES.map((name) => [`agents-src/templates/${name}.md.tmpl`, ROLE(name)])),
    "agents-src/templates/commands/help.md.tmpl": "<!-- GENERATED-HEADER -->\n<!-- AGENT-ROSTER -->\n@@PLUGIN_VERSION@@ and @@PLUGIN_VERSION@@\n",
    [SKILL]: "<!-- GENERATED-HEADER -->\n<!-- INJECT: one-block -->\n@@FIRST_PRINCIPLES@@\r\nno line end",
    "agents-src/templates/skills/canonical-sdlc/dispatch.md.tmpl": "<!-- GENERATED-HEADER -->\n",
    "agents-src/templates/context/survival.md.tmpl": "<!-- GENERATED-HEADER -->\n",
    "agents-src/templates/context/survival-2.md.tmpl": "<!-- GENERATED-HEADER -->\n",
    "agents-src/templates/skills/canonical-sdlc/steps/0.md.tmpl": "<!-- GENERATED-HEADER -->\n",
  };
  /** The tree with files changed, or taken out where null is given. */
  function tree(changes: Readonly<Record<string, string | null>> = {}): Tree {
    const files = new Map(Object.entries({ ...FILES, ...changes }).filter((one): one is [string, string] => one[1] !== null));
    return {
      read: (path) => files.get(path) ?? null,
      names: (folder) => [...files.keys()].filter((path) => path.startsWith(`${folder}/`)).map((path) => path.slice(folder.length + 1)).filter((name) => !name.includes("/")),
    };
  }

  test("the header, a block, the roles and the phrases each stand where the template has their mark", () => {
    const { pages, faults } = rendering(tree());
    expect(faults).toEqual([]);
    expect(pages.get("skills/canonical-sdlc/SKILL.md")).toBe([
      `<!-- GENERATED FILE — DO NOT EDIT. Rendered by tools/ts/render.ts from ${SKILL}. -->`,
      "<!-- ONE-BLOCK-BEGIN -->", `First ${PLAN_EDIT_HOW}.`, "", "last", "<!-- ONE-BLOCK-END -->", `${FIRST_PRINCIPLES}\r`, "no line end", "",
    ].join("\n"));
    expect(pages.get("payload/commands/help.md")).toBe([
      "<!-- GENERATED FILE — DO NOT EDIT.",
      "     Rendered from agents-src/templates/commands/help.md.tmpl and the shared blocks in",
      "     agents-src/blocks/. Edit those, then re-render; the render check goes red whenever",
      "     this file and its sources disagree. -->",
      ...["auditor", "critic", "implementor", "researcher", "senior-implementor", "test-runner"].map((name) => `| \`${name}\` | opus · high | What ${name} does, a: b |`),
      "3.0.0-$& and 3.0.0-$&", "",
    ].join("\n"));
    expect(pages.get("payload/context/survival.md")).toBe([
      "<!-- GENERATED FILE — DO NOT EDIT.",
      "     Rendered by tools/ts/render.ts from agents-src/templates/context/survival.md.tmpl and the shared",
      "     blocks in agents-src/blocks/. Edit those, then re-run `bun tools/ts/render.ts`. -->", "",
    ].join("\n"));
  });

  test("the sentence for a core that did not start stands where its mark is, and names the oldest Bun the core runs on", () => {
    const { pages, faults } = rendering(tree({ "agents-src/templates/commands/help.md.tmpl": "<!-- GENERATED-HEADER -->\n@@CORE_NOT_STARTED@@\n" }));
    expect(faults).toEqual([]);
    expect(pages.get("payload/commands/help.md")?.split("\n").slice(4)).toEqual([CORE_NOT_STARTED, ""]);
    expect(CORE_NOT_STARTED.match(/Bun \S+ or later/g)).toEqual([`Bun ${OLDEST_BUN} or later`]);
  });

  test("the pages come in one order on every machine, a small letter beside its large one", () => {
    expect([...rendering(tree()).pages.keys()].slice(ROLE_NAMES.length)).toEqual([
      "payload/commands/help.md", "skills/canonical-sdlc/dispatch.md", "skills/canonical-sdlc/SKILL.md",
      "payload/context/survival-2.md", "payload/context/survival.md", "skills/canonical-sdlc/steps/0.md",
    ]);
  });

  test("a template beside the roles that is no role, a hidden file and a file of another name give no page", () => {
    const { pages, faults } = rendering(tree({ "agents-src/templates/helper.md.tmpl": ROLE("helper"), "agents-src/templates/context/.survival.md.tmpl": "", "agents-src/templates/context/more.md": "" }));
    expect([...pages.keys()]).toEqual([...rendering(tree()).pages.keys()]);
    expect(faults).toEqual([]);
  });

  const CRITIC = "agents-src/templates/critic.md.tmpl";
  const HELP = "agents-src/templates/commands/help.md.tmpl";
  const line = (text: string): string => `<!-- GENERATED-HEADER -->\n${text}\n`;
  const faulty: readonly (readonly [name: string, changes: Readonly<Record<string, string | null>>, faults: readonly string[]])[] = [
    ["a block that is not there", { [SKILL]: line("<!-- INJECT: none -->") }, [`${SKILL}: it takes the block none, and agents-src/blocks/none.md is not there`]],
    ["no header", { [SKILL]: "words\n" }, [`${SKILL}: it has 0 lines <!-- GENERATED-HEADER -->, and a page has one`]],
    ["two headers", { [SKILL]: line("<!-- GENERATED-HEADER -->") }, [`${SKILL}: it has 2 lines <!-- GENERATED-HEADER -->, and a page has one`]],
    ["a name that stands for nothing", { [SKILL]: line("so @@PLUGIN_VERSON@@") }, [`${SKILL}: @@PLUGIN_VERSON@@ stands for nothing`]],
    ["such a name in small letters", { [SKILL]: line("so @@plugin-version@@") }, [`${SKILL}: @@plugin-version@@ stands for nothing`]],
    ["such a name in a block", { "agents-src/blocks/one-block.md": "@@constructor@@" }, [`${SKILL}: @@constructor@@ stands for nothing`]],
    ...["<!-- INJECT:one-block -->", "<!-- INJECT: one-block-->", "  <!-- INJECT: one-block -->", "<!--INJECT: one-block -->", "<!-- INJECT: one-block --> ", "<!-- INJECT: one-block -->\r", "<!-- inject: one-block -->", "<!-- INJECT -->", "<!-- INJECT: -->", "<!-- AGENT-ROSTER-->", "<!-- AGENT-ROSTER: all -->", " <!-- GENERATED-HEADER -->"]
      .map((mark): readonly [string, Readonly<Record<string, string>>, readonly string[]] => [`the mark ${JSON.stringify(mark)}`, { [SKILL]: line(mark) }, [`${SKILL}: no mark is written so: ${mark.trim()}`]]),
    ["a mark in a block", { "agents-src/blocks/one-block.md": "so\n<!-- INJECT: one-block -->\n" }, [`${SKILL}: no mark is written so: <!-- INJECT: one-block -->`]],
    ["a plugin that is not there", { [PLUGIN]: null }, [`${HELP}: ${PLUGIN} states no version`]],
    ["a plugin with no version", { [PLUGIN]: '{ "name": "bionic" }' }, [`${HELP}: ${PLUGIN} states no version`]],
    ["a plugin with an empty version", { [PLUGIN]: '{ "version": "" }' }, [`${HELP}: ${PLUGIN} states no version`]],
    ["a role with no template", { [CRITIC]: null }, [`${HELP}: ${CRITIC} states no model, effort or description`]],
    ["a role that lacks a setting", { [CRITIC]: ROLE("critic").replace("effort: high\n", "") }, [`${HELP}: ${CRITIC} states no model, effort or description`]],
    ["a role with an empty setting", { [CRITIC]: ROLE("critic").replace("model: opus", "model:") }, [`${HELP}: ${CRITIC} states no model, effort or description`]],
    ["a folder with no template", { "agents-src/templates/skills/canonical-sdlc/steps/0.md.tmpl": null }, ["agents-src/templates/skills/canonical-sdlc/steps: no template is there"]],
  ];
  for (const [name, changes, faults] of faulty) {
    test(`it says what is wrong: ${name}`, () => {
      expect(rendering(tree(changes)).faults).toEqual(faults);
    });
  }

  test("a page that differs is named with its first line that does, and one that is not there is named too", () => {
    const pages = new Map([["a.md", "one\ntwo\n"], ["b.md", "one\n"], ["c.md", "one\n"], ["d.md", "one\n"]]);
    expect(wrongWith(pages, tree({ "a.md": "one\n2\n", "c.md": "one\n", "d.md": "one" }))).toEqual([
      'a.md:2: it has "2", and its sources give "two"', "b.md: it is not there", 'd.md:2: it has nothing, and its sources give ""',
    ]);
  });
});

describe("the command", () => {
  /** What the renderer needs, and the pages: a repository of its own with no shell file in it. */
  function copied(): { readonly root: string; readonly render: (...words: readonly string[]) => { readonly code: number | null; readonly out: string; readonly err: string } } {
    const root = realpathSync(mkdtempSync(join(tmpdir(), "render-")));
    const needed = [PLUGIN, SUMS, "payload/ts", "tools/ts", "agents-src/blocks", "agents-src/templates", ...rendering(onDisk(ROOT)).pages.keys()];
    for (const path of needed) cpSync(join(ROOT, path), join(root, path), { recursive: true });
    expect(readdirSync(root, { recursive: true, encoding: "utf8" }).filter((path) => path.endsWith(".sh"))).toEqual([]);
    return {
      root,
      render: (...words) => {
        const ran = spawnSync(process.execPath, [join(root, "tools/ts/render.ts"), ...words], { cwd: tmpdir(), encoding: "utf8" });
        return { code: ran.status, out: ran.stdout, err: ran.stderr };
      },
    };
  }
  const BLOCK = "agents-src/blocks/severity.md";
  const PAGE = "payload/context/severity.md";
  function committed(root: string): void {
    for (const words of [["init", "-q"], ["config", "user.name", "a"], ["config", "user.email", "a@localhost"], ["add", "-A"], ["commit", "-q", "-m", "all"]]) git(root, ...words);
  }
  /** The files the check names, each with the line that differs. */
  const named = (err: string): readonly (string | undefined)[] => err.trimEnd().split("\n").map((line) => /^([^:]+):\d+: /.exec(line)?.[1]);
  const change = (root: string, path: string, text: string): void => { writeFileSync(join(root, path), text, { flag: "a" }); };

  test("with no shell file there it makes the pages and the sums, and the check finds each that is not what its sources give", () => {
    const { root, render } = copied();
    expect(render("--check")).toEqual({ code: 0, out: `render: ${rendering(onDisk(root)).pages.size} pages and ${SUMS} are what their sources give\n`, err: "" });

    change(root, BLOCK, "one more line\n");
    const before = readFileSync(join(root, PAGE), "utf8");
    const found = render("--check");
    expect([found.code, named(found.err)]).toEqual([1, [PAGE, SUMS]]);
    expect(readFileSync(join(root, PAGE), "utf8")).toBe(before);

    expect(render()).toEqual({ code: 0, out: `render: wrote ${PAGE}\nrender: wrote ${SUMS}\n`, err: "" });
    expect(readFileSync(join(root, PAGE), "utf8")).toContain("one more line\n");
    expect(render("--check").code).toBe(0);
    expect(render()).toEqual({ code: 0, out: "render: nothing to write\n", err: "" });

    change(root, PAGE, "by hand\n");
    expect(render("--check").err).toStartWith(`${PAGE}:`);
  }, 30_000);

  test("where one page cannot be made, none is written", () => {
    const { root, render } = copied();
    change(root, BLOCK, "one more line\n");
    change(root, "agents-src/blocks/survival.md", "@@NONE@@\n");
    const before = readFileSync(join(root, PAGE), "utf8");
    for (const words of [[], ["--check"]]) {
      const { code, err } = render(...words);
      expect(code).toBe(1);
      expect(err).toContain("agents-src/templates/context/survival.md.tmpl: @@NONE@@ stands for nothing\n");
    }
    expect(readFileSync(join(root, PAGE), "utf8")).toBe(before);
  }, 30_000);

  test("a source that is no text is named, and no sign stands for what was lost", () => {
    const { root } = copied();
    writeFileSync(join(root, BLOCK), Uint8Array.of(0x61, 0xff, 0x0a));
    expect(rendering(onDisk(root)).faults).toEqual([`agents-src/templates/context/severity.md.tmpl: ${BLOCK} is no text`]);
  });

  // The one look at a commit: it is written out whole, and the renderer in it is started on the files it has. So whatever a page is made with is the commit's.
  test("the last commit has every page as its own renderer makes it, and a change to any module that renderer stands on is found", () => {
    const root = join(mkdtempSync(join(tmpdir(), "commit-")), "tree");
    writeTree("HEAD", root);
    const check = (): readonly (string | number | null | undefined)[] => {
      const { status, stderr } = spawnSync(process.execPath, ["--no-install", join(root, "tools/ts/render.ts"), "--check"], { encoding: "utf8" });
      return [status, ...(stderr === "" ? [] : named(stderr))];
    };
    expect(check()).toEqual([0]);
    for (const [path, from, to, found] of [
      ["payload/ts/formats/documents/head.ts", "words: trimmed(", 'words: "so " + trimmed(', ["payload/commands/help.md", SUMS]],
      ["payload/ts/core/text/digest.ts", 'hash.update(part, "utf8")', 'hash.update(`${part} `, "utf8")', [SUMS]],
    ] as const) {
      const text = readFileSync(join(root, path), "utf8");
      expect(text.split(from)).toHaveLength(2);
      writeFileSync(join(root, path), text.replace(from, to));
      expect(check()).toEqual([1, ...found]);
      writeFileSync(join(root, path), text);
    }
  }, 60_000);

  // The release check has fifteen other parts, which take a quarter of a minute. Its part on the pages is taken out of it as it stands, with
  // the two functions it calls and the line that starts it.
  test("the release check refuses a page changed by hand, and what it cannot render", () => {
    const script = readFileSync(join(ROOT, "tests/lib/release-check.sh"), "utf8");
    const part = (from: string, to: string): string => {
      const [at, end] = [script.indexOf(`\n${from}`), script.indexOf(to, script.indexOf(`\n${from}`))];
      if (at === -1 || end === -1) throw new Error(`the release check has no part ${from}`);
      return script.slice(at, end + to.length);
    };
    const pages = `set -u -o pipefail; HERE=$1 head=HEAD status=0 refusals=0
${part("head_tree() {", "\n}\n")}${part("fold_rc() {", "\n}\n")}${part("render_check() {", "\n( set +u; render_check ); fold_rc $?\n")}
echo "status $status, refusals $refusals"`;
    const { root } = copied();
    committed(root);
    const path = process.env["PATH"] ?? "";
    const gate = (programs = `${dirname(process.execPath)}:${path}`): readonly string[] =>
      spawnSync("bash", ["-c", pages, "bash", join(ROOT, "tests/lib")], { cwd: root, encoding: "utf8", env: { ...process.env, PATH: programs } }).stdout.trimEnd().split("\n");
    const commit = (): void => { git(root, "commit", "-q", "-a", "-m", "a change"); };
    const passes = ["render: every generated page at HEAD matches its render", "status 0, refusals 0"];
    const refuses = [`release-check: a generated page differs from its render at HEAD: agents/critic.md ${PAGE} ${SUMS}`, "status 1, refusals 0"];
    expect(gate()).toEqual(passes);

    change(root, PAGE, "by hand\n");
    change(root, "agents/critic.md", "by hand\n");
    change(root, SUMS, "by hand\n");
    // What is not committed is not what is released.
    expect(gate()).toEqual(passes);
    commit();
    expect(gate()).toEqual(refuses);
    // The check's own renderer looks, also where the commit has one that finds nothing, or none.
    writeFileSync(join(root, "tools/ts/render.ts"), "");
    commit();
    expect(gate()).toEqual(refuses);
    unlinkSync(join(root, "tools/ts/render.ts"));
    commit();
    expect(gate()).toEqual(refuses);

    // With no Bun on the path it is the project's own, and with none there either nothing passes.
    expect(gate(path)).toEqual(["release-check: refused — tools/ts/render.ts cannot render HEAD by the Bun ''", "status 0, refusals 1"]);
    mkdirSync(join(root, ".bionic/tools/bun-1"), { recursive: true });
    symlinkSync(process.execPath, join(root, ".bionic/tools/bun-1/bun"));
    expect(gate(path)).toEqual(refuses);

    change(root, BLOCK, "@@NONE@@\n");
    commit();
    expect(gate()).toEqual([`release-check: refused — tools/ts/render.ts cannot render HEAD by the Bun '${process.execPath}'`, "status 0, refusals 1"]);
  }, 60_000);

  // The shell's dispatch hook adds to a task's files the pages made from a template among them. It reads the folders out of the renderer's own text.
  test("the hook that adds a template's page to a task's files has the folders the renderer has", () => {
    const hook = readFileSync(join(ROOT, "hooks/dispatch-preflight.sh"), "utf8");
    const [at, end] = [hook.indexOf("\ndp_rendered_twins() {"), hook.indexOf("\nDP_TWINS_EOF\nfi\n")];
    expect([at > 0, end > at]).toEqual([true, true]);
    const rule = `. "$BIONIC_ROOT/payload/scripts/lib/units.sh"\n${hook.slice(at, end)}\nDP_TWINS_EOF\nfi\nprintf '%s\\n' "$C_FILES" "$DP_TWINS_SAID"`;
    const added = (files: string, root = ROOT): readonly string[] =>
      spawnSync("bash", ["-c", rule], { encoding: "utf8", env: { ...process.env, BIONIC_ROOT: root, C_FILES: files } }).stdout.trimEnd().split("\n");

    const templates = UNITS.map((unit) => `${unit.templates}/a.md.tmpl`);
    const pages = UNITS.map((unit) => `${unit.pages}/a.md`);
    expect(added(templates.join(","))).toEqual([
      [...templates, ...pages, SUMS].join(","),
      ...templates.map((template, one) => `rendered: ${template} renders ${pages[one] ?? ""}, added to this row's Files`),
      `rendered: tools/ts/render.ts rewrites ${SUMS} with any template, added to this row's Files`,
    ]);
    expect(added("agents/a.md,agents-src/blocks/a.md")).toEqual(["agents/a.md,agents-src/blocks/a.md"]);
  });

  test("it takes one word of its own or none", () => {
    for (const words of [["--chek"], ["--check", "--check"], [""]]) {
      expect(spawnSync(process.execPath, [join(ROOT, "tools/ts/render.ts"), ...words], { encoding: "utf8" })).toMatchObject({ status: 2, stdout: "", stderr: "usage: bun tools/ts/render.ts [--check]\n" });
    }
  });
});
