// Makes the pages people and agents read from their templates and the blocks those share, so that a shared text has one copy:
//   bun tools/ts/render.ts           writes each page that is not what its sources give, and the file of their sums, by which the
//                                    doctor's report tells whether an installed page was changed
//   bun tools/ts/render.ts --check   writes nothing, and ends with 1 where a page or the file of sums is not what the sources give
// It works on the files it stands among. Where those of a commit are to be looked at, the commit is written out and its own renderer started.
// A template is a page with marks in it. Three stand on lines of their own:
//   <!-- GENERATED-HEADER -->          the lines that say the page is made; each template has it once, under its settings
//   <!-- INJECT: <name> -->            agents-src/blocks/<name>.md, between two lines that name it
//   <!-- AGENT-ROSTER -->              a row of a table for each role, from the settings of its template
// and @@<NAME>@@ stands for a phrase, in a line of a template or of a block. A mark that means nothing ends the work, and nothing is
// written: a page would have a hole in it, and the check would find it sound.
import { existsSync, mkdirSync, readdirSync, readFileSync, writeFileSync } from "node:fs";
import { basename, dirname, join } from "node:path";
import { digestOf } from "../../payload/ts/core/text/digest.ts";
import { byBytes } from "../../payload/ts/core/text/order.ts";
import { ROLE_NAMES } from "../../payload/ts/domain/agents/roles.ts";
import { readHead } from "../../payload/ts/formats/documents/head.ts";
import { bodyOf } from "../../payload/ts/formats/documents/written-document.ts";
import { textOf } from "../../payload/ts/formats/format.ts";
import { CORE_NOT_STARTED, FIRST_PRINCIPLES, PLAN_EDIT_HOW } from "../../payload/ts/messages/phrases.ts";
import { ROOT } from "./sandbox.ts";

/** Why a page cannot be made. */
class NotMade extends Error {}

// ---- where the sources are read

/** The files of the repository, by their paths in it. */
export interface Tree {
  /** A file's text, and null where it is not there. */
  readonly read: (path: string) => string | null;
  /** What a folder holds, by its names. A folder that is not there holds nothing. */
  readonly names: (folder: string) => readonly string[];
}

export function onDisk(root: string): Tree {
  return {
    read: (path) => {
      if (!existsSync(join(root, path))) return null;
      const text = textOf(readFileSync(join(root, path)));
      if (text === null) throw new NotMade(`${path} is no text`);
      return text;
    },
    names: (folder) => (existsSync(join(root, folder)) ? readdirSync(join(root, folder)) : []),
  };
}

// ---- what is made of what

const TEMPLATES = "agents-src/templates";
const TEMPLATE = ".md.tmpl";
export const PLUGIN = "payload/.claude-plugin/plugin.json";

/** This file, as the pages name it. */
const NAMED = "tools/ts/render.ts";
/** For a page with a limit on its size. */
const inOneLine = (template: string): string => `<!-- GENERATED FILE — DO NOT EDIT. Rendered by ${NAMED} from ${template}. -->`;
const withTheRepair = (template: string): string => `<!-- GENERATED FILE — DO NOT EDIT.
     Rendered by ${NAMED} from ${template} and the shared
     blocks in agents-src/blocks/. Edit those, then re-run \`bun ${NAMED}\`. -->`;
/** For the page of a command: it names no program but those Claude is to start from it. */
const withNoProgram = (template: string): string => `<!-- GENERATED FILE — DO NOT EDIT.
     Rendered from ${template} and the shared blocks in
     agents-src/blocks/. Edit those, then re-render; the render check goes red whenever
     this file and its sources disagree. -->`;

/** A folder of templates, the folder of their pages, and the first lines of each. The file of sums has the pages in this order. */
interface Unit {
  readonly templates: string;
  readonly pages: string;
  readonly header: (template: string) => string;
}
export const UNITS: readonly Unit[] = [
  { templates: TEMPLATES, pages: "agents", header: inOneLine },
  { templates: `${TEMPLATES}/commands`, pages: "payload/commands", header: withNoProgram },
  { templates: `${TEMPLATES}/skills/canonical-sdlc`, pages: "skills/canonical-sdlc", header: inOneLine },
  { templates: `${TEMPLATES}/context`, pages: "payload/context", header: withTheRepair },
  { templates: `${TEMPLATES}/skills/canonical-sdlc/steps`, pages: "skills/canonical-sdlc/steps", header: inOneLine },
];

const ROLES = ROLE_NAMES.toSorted(byBytes);
const templateOf = (role: string): string => `${TEMPLATES}/${role}${TEMPLATE}`;
/**
 * The page a file is the template of, and null where it is none. In the folder of the roles only a role's is one. A hidden file is none:
 * an editor leaves such.
 */
export function pageMadeFrom(path: string): string | null {
  const unit = UNITS.find(({ templates }) => templates === dirname(path));
  const name = basename(path);
  if (unit === undefined || !name.endsWith(TEMPLATE) || name.startsWith(".")) return null;
  if (unit.templates === TEMPLATES && !ROLES.some((role) => templateOf(role) === path)) return null;
  return `${unit.pages}/${name.slice(0, -TEMPLATE.length)}.md`;
}

// ---- a page

const PHRASES: ReadonlyMap<string, (from: Tree) => string> = new Map([
  ["PLUGIN_VERSION", versionOf],
  ["PLAN_EDIT_HOW", () => PLAN_EDIT_HOW],
  ["FIRST_PRINCIPLES", () => FIRST_PRINCIPLES],
  ["CORE_NOT_STARTED", () => CORE_NOT_STARTED],
]);
/** The version the plugin's declaration states, or null where it states none. */
export function statedVersion(from: Tree): string | null {
  let stated: unknown = null;
  try {
    stated = JSON.parse(from.read(PLUGIN) ?? "null") as unknown;
  } catch (error) {
    if (!(error instanceof SyntaxError)) throw error;
  }
  const version = typeof stated === "object" && stated !== null && "version" in stated ? stated.version : null;
  return typeof version === "string" && version !== "" ? version : null;
}
function versionOf(from: Tree): string {
  const version = statedVersion(from);
  if (version === null) throw new NotMade(`${PLUGIN} states no version`);
  return version;
}

/** A line that was meant for a mark, however it is written. */
const MARK = /^\s*<!--\s*(?:GENERATED-HEADER|INJECT|AGENT-ROSTER)\b.*$/im;

/** A text with its phrases in it. */
function filled(text: string, from: Tree): string {
  const mark = MARK.exec(text);
  if (mark !== null) throw new NotMade(`no mark is written so: ${mark[0].trim()}`);
  return text.replace(/@@([\w-]+)@@/g, (whole, name: string) => {
    const phrase = PHRASES.get(name);
    if (phrase === undefined) throw new NotMade(`${whole} stands for nothing`);
    return phrase(from);
  });
}

function blockNamed(name: string, from: Tree): readonly string[] {
  const path = `agents-src/blocks/${name}.md`;
  const block = from.read(path);
  if (block === null) throw new NotMade(`it takes the block ${name}, and ${path} is not there`);
  const title = name.toUpperCase();
  return [`<!-- ${title}-BEGIN -->`, filled(block.replace(/\n+$/, ""), from), `<!-- ${title}-END -->`];
}

/** One row for each role: its model, its effort and the first sentence of what it is for. */
const roster = (from: Tree): readonly string[] => ROLES.map((role) => {
  const { stated } = readHead(bodyOf(from.read(templateOf(role)) ?? "").lines.map(({ text }) => text)).head;
  const [model, effort, description] = ["model", "effort", "description"].map((key) => stated.find((one) => one.key === key)?.words ?? "");
  if (!model || !effort || !description) throw new NotMade(`${templateOf(role)} states no model, effort or description`);
  return `| \`${role}\` | ${model} · ${effort} | ${description.replace(/\. .*$/, "")} |`;
});

const HEADER = "<!-- GENERATED-HEADER -->";
function pageOf(template: string, header: string, from: Tree): string {
  // What follows the last line feed is a line only where there is something.
  const lines = (from.read(template) ?? "").replace(/\n$/, "").split("\n");
  const made = lines.flatMap((line) => {
    if (line === HEADER) return [header];
    if (line === "<!-- AGENT-ROSTER -->") return roster(from);
    const [, block] = /^<!-- INJECT: ([\w-]+) -->$/.exec(line) ?? [];
    return block === undefined ? [filled(line, from)] : blockNamed(block, from);
  });
  const headers = lines.filter((line) => line === HEADER).length;
  if (headers !== 1) throw new NotMade(`it has ${headers} lines ${HEADER}, and a page has one`);
  return made.map((line) => `${line}\n`).join("");
}

export interface Rendering {
  /** Every page by its path, in the order of the file of sums. One that cannot be made is not there. */
  readonly pages: ReadonlyMap<string, string>;
  readonly faults: readonly string[];
}
export function rendering(from: Tree): Rendering {
  const pages = new Map<string, string>();
  const faults: string[] = [];
  for (const unit of UNITS) {
    const made = from.names(unit.templates).map((name) => `${unit.templates}/${name}`).flatMap((template) => {
      const page = pageMadeFrom(template);
      return page === null ? [] : [{ template, page }];
    });
    if (made.length === 0) faults.push(`${unit.templates}: no template is there`);
    for (const { template, page } of made.toSorted((a, b) => byBytes(a.template.toUpperCase(), b.template.toUpperCase()))) {
      try {
        pages.set(page, pageOf(template, unit.header(template), from));
      } catch (error) {
        if (!(error instanceof NotMade)) throw error;
        faults.push(`${template}: ${error.message}`);
      }
    }
  }
  return { pages, faults };
}

// ---- the file of sums

export const SUMS = "payload/integrity/rendered.sha256";
/** Each page's SHA-256 with its path in the plugin, which reaches the pages outside payload/ by links of the same names. */
export const sumsOf = (pages: Rendering["pages"]): string => `# GENERATED — sha256 of every rendered plugin file, plugin-root-relative.
# Written by ${NAMED} alongside the finals themselves; regenerate with
# \`bun ${NAMED}\`. /bionic:doctor reads it to report whether an installed
# machine's rendered files are stock or locally modified.
${[...pages].map(([path, text]) => `${digestOf(text)}  ${path.replace(/^payload\//, "")}\n`).join("")}`;

// ---- the check

/** What is wrong with each file that is not what its sources give, with the first line that differs. */
export function wrongWith(files: ReadonlyMap<string, string>, held: Tree): readonly string[] {
  const said = (line: string | undefined): string => (line === undefined ? "nothing" : JSON.stringify(line));
  return [...files].flatMap(([path, text]) => {
    const there = held.read(path);
    if (there === null) return [`${path}: it is not there`];
    if (there === text) return [];
    const [has, gives] = [there.split("\n"), text.split("\n")];
    const at = Array.from({ length: Math.max(has.length, gives.length) }, (_, line) => line).findIndex((line) => has[line] !== gives[line]);
    return [`${path}:${at + 1}: it has ${said(has[at])}, and its sources give ${said(gives[at])}`];
  });
}

// ---- the command

function write(files: ReadonlyMap<string, string>, disk: Tree): void {
  const changed = [...files].filter(([path, text]) => disk.read(path) !== text);
  for (const [path, text] of changed) {
    mkdirSync(dirname(join(ROOT, path)), { recursive: true });
    writeFileSync(join(ROOT, path), text);
    console.log(`render: wrote ${path}`);
  }
  if (changed.length === 0) console.log("render: nothing to write");
}

/** Does what the words say and gives the exit code. */
function main([word, ...more]: readonly string[]): number {
  const check = word === "--check";
  if ((word !== undefined && !check) || more.length > 0) {
    console.error(`usage: bun ${NAMED} [--check]`);
    return 2;
  }
  const disk = onDisk(ROOT);
  const { pages, faults } = rendering(disk);
  const files = new Map([...pages, [SUMS, sumsOf(pages)]]);
  const wrong = [...faults];
  // Where a page cannot be made, the file of sums lacks it, and to say that the file is wrong would say it twice.
  if (faults.length === 0 && check) wrong.push(...wrongWith(files, disk));

  for (const one of wrong) console.error(one);
  if (wrong.length > 0) return 1;
  if (check) console.log(`render: ${pages.size} pages and ${SUMS} are what their sources give`);
  else write(files, disk);
  return 0;
}

if (import.meta.main) process.exitCode = main(process.argv.slice(2));
