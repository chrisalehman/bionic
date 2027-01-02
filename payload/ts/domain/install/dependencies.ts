// The plugins and programs bionic is used with: what each is to it, where it comes from, and the changes that put it on a machine and
// take it off again.
import { byBytes } from "../../core/text/order.ts";
import type { SetupChange, SetupOffer } from "./types.ts";

/** Whether something is there. Not known is an answer of its own: what could not be looked at is not missing. */
export type There = boolean | "not-known";

type Source =
  /** A plugin, of bionic's own catalog or of another one, which is named with the repository it is added from. */
  | { readonly from: "catalog"; readonly catalog: string; readonly repository: string | null }
  | { readonly from: "homebrew" | "npm" | "uv" | "pnpm-store" | "npm-status-line"; readonly name: string }
  /** A server of tools for Claude, which npm fetches as it starts. */
  | { readonly from: "npm-server"; readonly name: string }
  | { readonly from: "skill-repository"; readonly name: string };
type OfNoPlugin = Exclude<Source, { readonly from: "catalog" }>;
/** The versions bionic was tried with: this one and the later ones, before the first that may have changed what bionic uses. */
export interface TriedVersions {
  readonly from: string;
  readonly before: string;
}
interface Dependency {
  readonly class: SetupOffer["class"];
  readonly source: Source;
  /** Of a plugin whose pages bionic's own pages name. Any version of the others will do. */
  readonly tried?: TriedVersions;
}

/** bionic's own catalog, and its own id in it. */
const CATALOG = "bionic";
export const BIONIC = "bionic@bionic";
const OURS = { from: "catalog", catalog: CATALOG, repository: null } as const;
const ANTHROPICS = { from: "catalog", catalog: "anthropic-agent-skills", repository: "anthropics/skills" } as const;

/** In the order they are offered in. */
export const DEPENDENCIES = {
  "superpowers": { class: "core", source: OURS, tried: { from: "6.3.0", before: "7.0.0" } },
  "agent-skills": { class: "core", source: OURS, tried: { from: "0.6.0", before: "0.7.0" } },
  "git": { class: "basic", source: { from: "homebrew", name: "git" } },
  "node": { class: "basic", source: { from: "homebrew", name: "node" } },
  "pnpm": { class: "basic", source: { from: "homebrew", name: "pnpm" } },
  "gh": { class: "basic", source: { from: "homebrew", name: "gh" } },
  "jq": { class: "basic", source: { from: "homebrew", name: "jq" } },
  "rg": { class: "basic", source: { from: "homebrew", name: "ripgrep" } },
  "uv": { class: "basic", source: { from: "homebrew", name: "uv" } },
  "docker": { class: "basic", source: { from: "homebrew", name: "docker" } },
  "aws": { class: "basic", source: { from: "homebrew", name: "awscli" } },
  "perl": { class: "basic", source: { from: "homebrew", name: "perl" } },
  "impeccable": { class: "extra", source: OURS, tried: { from: "4.1.0", before: "5.0.0" } },
  "@playwright/cli": { class: "extra", source: { from: "npm", name: "@playwright/cli" } },
  "chrome-devtools": { class: "extra", source: { from: "npm-server", name: "chrome-devtools-mcp@latest" } },
  "motion": { class: "extra", source: { from: "pnpm-store", name: "motion" } },
  "ccstatusline": { class: "extra", source: { from: "npm-status-line", name: "ccstatusline" } },
  "notebooklm": { class: "extra", source: { from: "uv", name: "notebooklm-py" } },
  "context7": { class: "extra", source: { from: "npm-server", name: "@upstash/context7-mcp@latest" } },
  "@pencil.dev/cli": { class: "extra", source: { from: "npm", name: "@pencil.dev/cli" } },
  "humanizer": { class: "extra", source: { from: "skill-repository", name: "blader/humanizer" } },
  "document-skills": { class: "extra", source: ANTHROPICS },
  "example-skills": { class: "extra", source: ANTHROPICS },
} as const satisfies Readonly<Record<string, Dependency>>;
export type DependencyName = keyof typeof DEPENDENCIES;
type Plugin = { [Name in DependencyName]: (typeof DEPENDENCIES)[Name]["source"]["from"] extends "catalog" ? Name : never }[DependencyName];
/** What is no plugin. Whether a plugin is there stands on Claude Code's own list. */
export type Program = Exclude<DependencyName, Plugin>;

const isDependency = (name: string): name is DependencyName => Object.hasOwn(DEPENDENCIES, name);
export const dependencyNames: readonly DependencyName[] = Object.keys(DEPENDENCIES).filter(isDependency);
export const isPlugin = (name: DependencyName): name is Plugin => DEPENDENCIES[name].source.from === "catalog";

const program = (...words: readonly string[]): SetupChange => ({ changes: "program", words });

// ---- Claude Code's list of plugins

/** One line of Claude Code's list of the plugins installed. */
export interface InstalledPlugin {
  /** `<name>@<catalog>`. */
  readonly id: string;
  readonly enabled: boolean;
}
const nameOf = (id: string): string => id.split("@")[0] ?? "";
/** What bionic's own plugin is called in any catalog. */
export const BIONIC_NAME = nameOf(BIONIC);
const isOfOurCatalog = (id: string): boolean => id.endsWith(`@${CATALOG}`);
const idOf = (name: Plugin): string => `${name}@${DEPENDENCIES[name].source.catalog}`;
/**
 * Of the copies of one plugin the one that is to serve: bionic's own, and else one that is switched on. What switches a copy on and what
 * uninstalls the others both take it from here, so that no copy is offered both.
 */
function servingCopy<Copy extends Pick<InstalledPlugin, "id"> & Partial<InstalledPlugin>>(copies: readonly Copy[]): Copy | undefined {
  const own = copies.filter(({ id }) => isOfOurCatalog(id));
  const among = own.length > 0 ? own : copies;
  return among.find(({ enabled }) => enabled === true) ?? among[0];
}
/** A plugin serves by its name, whichever catalog it is of. Where several copies stand on the list it is the one that is to serve. */
export const pluginNamed = <Plugin extends InstalledPlugin>(name: string, plugins: readonly Plugin[]): Plugin | undefined => servingCopy(plugins.filter(({ id }) => nameOf(id) === name));

/** The versions bionic was tried with of a plugin on the list. Null where it asks for none, and for a plugin it has no use for. */
export function triedVersions(id: string): TriedVersions | null {
  const name = nameOf(id);
  const dependency: Dependency | null = isDependency(name) ? DEPENDENCIES[name] : null;
  return dependency?.tried ?? null;
}

export const switchOn = ({ id }: InstalledPlugin): SetupChange => program("claude", "plugin", "enable", id);

/** A plugin that bionic declares and that is not there, with what it comes back with: Claude Code installs it as it installs bionic. */
export const missingPlugin = ({ plugin, plugins }: { readonly plugin: string; readonly plugins: readonly InstalledPlugin[] }): { readonly plugin: string; readonly bionic: string } | null =>
  pluginNamed(plugin, plugins) === undefined ? { plugin, bionic: BIONIC } : null;

/** The plugins that stand on the list from more than one catalog, of which a session loads one. */
export function pluginsTwice(plugins: readonly InstalledPlugin[]): readonly { readonly plugin: string; readonly ids: readonly string[] }[] {
  const ids = plugins.map(({ id }) => id).filter((id) => nameOf(id) !== "").toSorted(byBytes);
  return [...new Set(ids.map(nameOf))].map((plugin) => ({ plugin, ids: ids.filter((id) => nameOf(id) === plugin) })).filter((one) => one.ids.length > 1);
}
/** An id as Claude Code writes one. Any other is given to no program, which could take it for an option. */
const IS_ID = /^[A-Za-z0-9_][A-Za-z0-9@._-]*$/;
/** The copies to uninstall: those of other catalogs, where bionic's own is among them. Null where nothing says which one the principal wants. */
export function otherCopies(ids: readonly string[]): readonly SetupChange[] | null {
  const kept = servingCopy(ids.map((id) => ({ id })))?.id;
  const others = ids.filter((id) => id !== kept);
  return kept === undefined || !isOfOurCatalog(kept) || !others.every((id) => IS_ID.test(id)) ? null : others.map((id) => program("claude", "plugin", "uninstall", id));
}

// ---- putting one on the machine

/** A copy of a plugin that an install left on the disk. */
export interface PluginCopy {
  readonly id: string;
  readonly path: string;
  /** The name of its folder, which is its version, and the version its own declaration says. Null where it says none. */
  readonly folder: string;
  readonly declares: string | null;
}
/** What is on the disk beside the lists, for the changes that depend on it. */
export interface OnDisk {
  /** The newest first. */
  readonly copies: readonly PluginCopy[];
  /** The catalogs Claude Code knows. Null where that could not be read. */
  readonly catalogs: readonly string[] | null;
  /** The folder of the principal's own skills. */
  readonly skills: string;
  /** Where the status line's layout is read from, and whether one is there and is bionic's. */
  readonly layout: { readonly path: string; readonly is: "absent" | "ours" | "other" };
}

/** A copy that says it is the version its folder is named for is whole. Where none does, the newest is taken. */
function copyOf(id: string, copies: readonly PluginCopy[]): PluginCopy | undefined {
  const own = copies.filter((copy) => copy.id === id);
  return own.find(({ folder, declares }) => declares === folder) ?? own[0];
}

/** What puts one on the machine, in order. Of one that is more than its program the rest may be missing alone: `there` is whether the program is. */
export function toInstall(name: DependencyName, plugins: readonly InstalledPlugin[] | null, { copies, catalogs, skills, layout }: OnDisk, there: There): readonly SetupChange[] {
  if (isPlugin(name)) {
    const id = idOf(name);
    const copy = plugins === null ? undefined : copyOf(id, copies);
    // It only fell off the list, so nothing is fetched.
    if (copy !== undefined) return [{ changes: "plugin-list", plugin: id, copy: copy.path }, { changes: "claude-setting", member: ["enabledPlugins", id], to: true }];
    const { catalog, repository } = DEPENDENCIES[name].source;
    const add = repository === null || catalogs?.includes(catalog) === true ? [] : [program("claude", "plugin", "marketplace", "add", repository)];
    return [...add, program("claude", "plugin", "install", id, "--scope", "user", "--yes")];
  }
  const source: OfNoPlugin = DEPENDENCIES[name].source;
  switch (source.from) {
    case "homebrew": return [program("brew", "install", source.name, "--quiet")];
    case "npm": return [program("npm", "install", "-g", source.name, "--silent")];
    case "uv": return [program("uv", "tool", "install", source.name, "--quiet"), program(name, "skill", "install")];
    case "pnpm-store": return [program("pnpm", "store", "add", `${source.name}@latest`)];
    case "npm-server": return [program("claude", "mcp", "add", name, "-s", "user", "--", "npx", "-y", source.name)];
    case "skill-repository": return [program("git", "clone", "--depth", "1", `https://github.com/${source.name}.git`, `${skills}/${name}`)];
    // The command names the program itself, so that no package is looked up each time the line is drawn.
    case "npm-status-line": return [
      ...(there === true ? [] : [program("npm", "install", "-g", source.name, "--silent")]),
      { changes: "claude-setting", member: ["statusLine", "type"], to: "command" },
      { changes: "claude-setting", member: ["statusLine", "command"], to: source.name },
      ...(layout.is === "ours" ? [] : [{ changes: "status-line-layout", path: layout.path, over: layout.is === "other" } as const]),
    ];
  }
}

/** The command that brings a program up to date. Null where the program it came from has none for one alone. */
export function toUpgrade(name: DependencyName): readonly string[] | null {
  const { source }: Dependency = DEPENDENCIES[name];
  switch (source.from) {
    case "homebrew": return ["brew", "upgrade", source.name];
    case "npm": return ["npm", "install", "-g", `${source.name}@latest`];
    default: return null;
  }
}

/** Whether a command draws the status line with the program bionic installs, by its name. */
export const drawsOurStatusLine = (command: string | null): boolean => command?.includes(DEPENDENCIES.ccstatusline.source.name) === true;

// ---- taking one off the machine

/** What becomes of a dependency when bionic is taken off. */
export type Removal =
  | { readonly is: "not-there" | "not-known" }
  | { readonly is: "stays"; readonly because: "shared-with-other-programs" | "goes-with-bionic" | "of-another-catalog" }
  /** The principal is told what takes it off, and nothing is asked. */
  | { readonly is: "left-to-the-principal"; readonly because: "not-known-to-be-ours" | "in-a-shared-store"; readonly with: readonly SetupChange[] }
  | { readonly is: "offered"; readonly changes: readonly SetupChange[] };

export interface ToRemove {
  readonly name: DependencyName;
  readonly plugins: readonly InstalledPlugin[] | null;
  /** Whether anything of it is there, for one that is no plugin. */
  readonly there: There;
  /** Whether something kept says that bionic put it there, for one that is no plugin. A plugin's own id says it. */
  readonly byBionic: boolean;
  /** The command that draws the status line now. */
  readonly statusLine: string | null;
  readonly disk: {
    readonly skills: string;
    /** The folder the status line's layout is in, which is that program's alone. */
    readonly layoutFolder: string;
  };
}

/** A program looks the same whoever installed it, so only what bionic can be shown to have put there is offered. */
export function removalOf({ name, plugins, there, byBionic, statusLine, disk }: ToRemove): Removal {
  if (isPlugin(name)) {
    if (plugins === null) return { is: "not-known" };
    const found = pluginNamed(name, plugins);
    if (found === undefined) return { is: "not-there" };
    if (!plugins.some(({ id }) => id === idOf(name))) return { is: "stays", because: "of-another-catalog" };
    return DEPENDENCIES[name].class === "core" ? { is: "stays", because: "goes-with-bionic" } : { is: "offered", changes: [program("claude", "plugin", "uninstall", idOf(name), "--yes")] };
  }
  if (there !== true) return { is: there === false ? "not-there" : "not-known" };
  const source: OfNoPlugin = DEPENDENCIES[name].source;
  const offer = (...changes: readonly SetupChange[]): Removal => (byBionic ? { is: "offered", changes } : { is: "left-to-the-principal", because: "not-known-to-be-ours", with: changes });
  const skill: SetupChange = { changes: "folder-goes", path: `${disk.skills}/${name}` };
  switch (source.from) {
    case "homebrew": return { is: "stays", because: "shared-with-other-programs" };
    // Other projects link into the store, and its own program finds what none of them uses.
    case "pnpm-store": return { is: "left-to-the-principal", because: "in-a-shared-store", with: [program("pnpm", "store", "prune")] };
    case "npm": return offer(program("npm", "uninstall", "-g", source.name));
    case "uv": return offer(program("uv", "tool", "uninstall", source.name), skill);
    case "npm-server": return offer(program("claude", "mcp", "remove", name, "-s", "user"));
    case "skill-repository": return offer(skill);
    case "npm-status-line": return offer(
      program("npm", "uninstall", "-g", source.name),
      ...(drawsOurStatusLine(statusLine) ? [{ changes: "claude-setting", member: ["statusLine"], to: null } as const] : []),
      { changes: "folder-goes", path: disk.layoutFolder },
    );
  }
}
