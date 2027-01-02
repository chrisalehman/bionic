// What stands on the machine, for setup, for the health report and for what takes bionic off: the files the principal and Claude Code
// keep there, read and never written. None of the programs bionic is used with is asked, so what only one of them could say is not known.
import type { SessionId } from "../core/ids.ts";
import { type Result, succeeded } from "../core/result.ts";
import { digestOf, digestOfValue } from "../core/text/digest.ts";
import type { Json } from "../core/text/json.ts";
import { folderOf, nameIn, pathIn } from "../core/text/paths.ts";
import { BIONIC, DEPENDENCIES, dependencyNames, isPlugin, type OnDisk, type PluginCopy, type Program, type There } from "../domain/install/dependencies.ts";
import { type Catalog, type Health, MEMORY_OFF } from "../domain/install/health-rules.ts";
import { type Marks, markedText } from "../domain/install/marked-text.ts";
import { type ClaudeSettings, type Machine, TOPIC_NAME } from "../domain/install/offers.ts";
import { shellStartFile } from "../domain/install/rules.ts";
import type { ChangedPlaces } from "../domain/install/shown.ts";
import type { FileAt } from "../domain/install/text-files.ts";
import type { ListedPlugin } from "../domain/install/versions.ts";
import { liveSession } from "../formats/home-store/live-session.ts";
import type { MachineSettings } from "../formats/home-store/machine-settings.ts";
import { monitorPass } from "../formats/home-store/monitor-pass.ts";
import { isMembers, type Members, othersObject } from "../formats/others-object.ts";
import { sessionRecord } from "../formats/records/session-record.ts";
import { isList } from "../formats/shape.ts";
import { checkBun } from "../system/bun.ts";
import { foldersIn, type Homes, principalsFile } from "../system/claude-home.ts";
import { EARLIER_PLACES, MARKS } from "../system/earlier-version.ts";
import type { Environment, NoFolder } from "../system/environment.ts";
import { readBytes } from "../system/files.ts";
import { COMMANDS } from "../system/git.ts";
import { topicAt } from "../system/notification.ts";
import { filesUnder, resolved, standing } from "../system/paths.ts";
import { isRunning, readProcesses } from "../system/processes.ts";
import { isProgramThere, placesOfPrograms } from "../system/programs.ts";
import { deadlineIn } from "../system/signals.ts";
import type { Store } from "../system/store.ts";
import type { Means } from "./apply.ts";
import { checkoutOf, known, projectHere } from "./checkout.ts";
import { ask } from "./git-answers.ts";
import { idsKept, recordAt, valueAt } from "./kept.ts";
import { configurationOf } from "./run-read.ts";
import { livenessOfSessions, SYSTEM_MS } from "./sessions.ts";

// ---- where it stands

/** The folders a reading of the machine starts from, and the shell whose start file is meant. */
export interface Places extends Homes {
  /** The folder bionic runs from. */
  readonly plugin: string;
  readonly project: string;
  /** Null where it is not known. */
  readonly temp: string | null;
  readonly shell: string | null;
}
export function placesOf({ home, claudeHome, plugin, project, temp, shell }: Pick<Environment, "home" | "claudeHome" | "plugin" | "project" | "temp" | "shell">): Result<Places, NoFolder> {
  if (!home.ok) return home;
  if (!claudeHome.ok) return claudeHome;
  if (!plugin.ok) return plugin;
  return project.ok ? succeeded({ home: home.value, claudeHome: claudeHome.value, plugin: plugin.value, project: project.value, temp: temp.ok ? temp.value : null, shell }) : project;
}

const settingsFile = ({ claudeHome }: Pick<Homes, "claudeHome">): string => pathIn(claudeHome, "settings.json");
const pluginListFile = ({ claudeHome }: Pick<Homes, "claudeHome">): string => pathIn(claudeHome, "plugins/installed_plugins.json");
/** The files of the principal's and of Claude Code's that are read here and written elsewhere. */
export function changedPlaces(places: Places): ChangedPlaces {
  const startFile = shellStartFile.decide(places.shell);
  return {
    settings: settingsFile(places), pluginList: pluginListFile(places),
    shellStart: startFile === null ? null : pathIn(places.home, startFile), instructions: pathIn(places.claudeHome, "CLAUDE.md"),
  };
}
const catalogsFile = ({ claudeHome }: Pick<Homes, "claudeHome">): string => pathIn(claudeHome, "plugins/known_marketplaces.json");
const skillsFolder = ({ claudeHome }: Pick<Homes, "claudeHome">): string => pathIn(claudeHome, "skills");
/** bionic's own layout of the status line, as it ships. */
export const shippedLayout = ({ plugin }: Pick<Places, "plugin">): string => pathIn(plugin, "ccstatusline/settings.json");

// ---- a file of settings

/** A file others keep an object in, with the text it was read from: null and nothing in it where none is there. */
export interface ObjectFile {
  readonly text: string | null;
  readonly holds: Members;
}
/** Null where something is there that is no object as JSON writes one. */
export async function objectAt(path: string): Promise<ObjectFile | null> {
  const file = await principalsFile(path);
  if (file.is === "absent") return { text: null, holds: {} };
  if (file.is === "no-text") return null;
  const holds = othersObject(file.text);
  return holds === null ? null : { text: file.text, holds };
}
/** What stands under a name, and never what every object has by itself. */
export const under = (holds: Members | null, name: string): Json => (holds !== null && Object.hasOwn(holds, name) ? holds[name] ?? null : null);
function objectIn(holds: Members | null, name: string): Members | null {
  const found = under(holds, name);
  return isMembers(found) ? found : null;
}
function textIn(holds: Members | null, name: string): string | null {
  const found = under(holds, name);
  return typeof found === "string" ? found : null;
}
/** What Claude Code hands on under a name, where a number or a yes may stand as such. */
function writtenIn(holds: Members | null, name: string): string | null {
  const found = under(holds, name);
  return found === null || typeof found === "object" ? null : String(found);
}

function claudeSettings({ holds }: ObjectFile): ClaudeSettings {
  const environment = objectIn(holds, "env");
  return {
    environment: Object.fromEntries(Object.keys(environment ?? {}).flatMap((name) => {
      const value = writtenIn(environment, name);
      return value === null ? [] : [[name, value]];
    })),
    permissionMode: textIn(objectIn(holds, "permissions"), "defaultMode"),
    statusLine: textIn(objectIn(holds, "statusLine"), "command"),
  };
}

// ---- Claude Code's plugins

/** The project's own settings, the one that decides first before the other. */
const projectSettings = ({ project }: Pick<Places, "project">): readonly string[] => [".claude/settings.local.json", ".claude/settings.json"].map((name) => pathIn(project, name));

/** Claude Code's list of what it installed, for this project. What is switched on stands in its settings, the project's before the principal's. Null where either cannot be read. */
async function listedPlugins(places: Places, settings: ObjectFile | null): Promise<readonly ListedPlugin[] | null> {
  const [list, own] = await Promise.all([objectAt(pluginListFile(places)), Promise.all(projectSettings(places).map(objectAt))]);
  if (list === null || settings === null) return null;
  const switches = [...own, settings].map((one) => objectIn(one?.holds ?? null, "enabledPlugins"));
  return Object.entries(objectIn(list.holds, "plugins") ?? {}).flatMap(([id, held]) => {
    const installs = (isList(held) ? held : [held]).filter(isMembers).filter((one) => [null, places.project].includes(textIn(one, "projectPath")));
    const serves = installs.find((one) => textIn(one, "scope") === "user") ?? installs[0];
    const decides = switches.find((one) => one !== null && Object.hasOwn(one, id)) ?? null;
    return serves === undefined ? [] : [{ id, enabled: under(decides, id) === true, version: textIn(serves, "version"), folder: textIn(serves, "installPath") }];
  });
}

interface PluginOfCatalog {
  readonly plugin: string;
  readonly catalog: string;
}
const partsOf = (id: string): PluginOfCatalog => ({ plugin: id.slice(0, id.lastIndexOf("@")), catalog: id.slice(id.lastIndexOf("@") + 1) });
interface EntryInCatalog {
  /** The folder the catalog's copy on this machine stands in. */
  readonly folder: string;
  readonly entry: Members;
}
/** What the catalog says of one of its plugins. Null where it says nothing that can be read. */
async function entryInCatalog(homes: Pick<Homes, "claudeHome">, { plugin, catalog }: PluginOfCatalog): Promise<EntryInCatalog | null> {
  const folder = textIn(objectIn((await objectAt(catalogsFile(homes)))?.holds ?? null, catalog), "installLocation");
  if (folder === null) return null;
  const all = under((await objectAt(pathIn(folder, ".claude-plugin/marketplace.json")))?.holds ?? null, "plugins");
  const entry = isList(all) ? all.filter(isMembers).find((one) => textIn(one, "name") === plugin) : undefined;
  return entry === undefined ? null : { folder, entry };
}
/** The commit a catalog names for one of its plugins. Null where it names none. */
export const commitInCatalog = async (homes: Pick<Homes, "claudeHome">, id: string): Promise<string | null> => textIn(objectIn((await entryInCatalog(homes, partsOf(id)))?.entry ?? null, "source"), "sha");
const versionIn = async (folder: string): Promise<string | null> => textIn((await objectAt(pathIn(folder, ".claude-plugin/plugin.json")))?.holds ?? null, "version");

/** Every copy of a plugin bionic is used with that an install left on the disk. */
async function copiesOnDisk({ claudeHome }: Places): Promise<readonly PluginCopy[]> {
  const found = await Promise.all(dependencyNames.filter(isPlugin).map(async (name) => {
    const { catalog } = DEPENDENCIES[name].source;
    const all = pathIn(claudeHome, `plugins/cache/${catalog}/${name}`);
    return Promise.all(known(await foldersIn(all)).map(async (folder) => ({ id: `${name}@${catalog}`, path: pathIn(all, folder), folder, declares: await versionIn(pathIn(all, folder)) })));
  }));
  return found.flat();
}

// ---- the programs

/** Whether a path leads to a file. */
function isFileThere(path: string): There {
  const real = resolved(path);
  const there = real.ok ? standing(real.value) : real;
  return there.ok ? there.value?.isFile() === true : "not-known";
}

/** npm keeps what it installs for every project beside a place programs lie in. */
function isNpmPackageThere(name: string): There {
  const found = placesOfPrograms().map((place) => isFileThere(pathIn(folderOf(place), `lib/node_modules/${name}/package.json`)));
  return found.includes(true) || (isProgramThere("npm") && !found.includes("not-known") ? false : "not-known");
}

/** Whether Claude Code knows a server of tools by this name, by the principal's own settings or the project's. Only names are looked at: keys may stand beside them. */
async function isServerThere(name: string, { home, claudeHome, project }: Places): Promise<There> {
  const files = await Promise.all([pathIn(home, ".claude.json"), pathIn(claudeHome, ".claude.json"), pathIn(project, ".mcp.json")].map(objectAt));
  const lists = files.flatMap((file) => [file?.holds ?? null, objectIn(objectIn(file?.holds ?? null, "projects"), project)]).map((one) => objectIn(one, "mcpServers"));
  return lists.some((one) => one !== null && Object.hasOwn(one, name)) || (files.includes(null) ? "not-known" : false);
}

/** The places pnpm keeps its store in where nobody chose another, each with a folder for every form of it. */
const PNPM_STORES = ["Library/pnpm/store", ".local/share/pnpm/store"] as const;
async function isInPnpmStore(name: string, { home }: Places): Promise<There> {
  if (!isProgramThere("pnpm")) return "not-known";
  const forms = await Promise.all(PNPM_STORES.map(async (one) => ({ store: pathIn(home, one), is: await foldersIn(pathIn(home, one)) })));
  const read = await Promise.all(forms.flatMap(({ store, is }) => (is.ok ? is.value : []).map((form) => readBytes(pathIn(store, `${form}/index.db`)))));
  const indexes = read.flatMap((one) => (one.ok && one.value !== null ? [one.value] : []));
  // Every letter a package's name may hold is one byte there. What else the file holds is no text.
  if (indexes.some((bytes) => namesPackage(new TextDecoder("latin1").decode(bytes), name))) return true;
  return indexes.length > 0 && [...forms.map(({ is }) => is), ...read].every(({ ok }) => ok) ? false : "not-known";
}
/** Whether a text names a version of this package, and not of one whose name only ends as this one does. */
function namesPackage(text: string, name: string): boolean {
  for (let at = text.indexOf(`${name}@`); at !== -1; at = text.indexOf(`${name}@`, at + 1)) {
    if (!/[A-Za-z0-9@/_.-]/.test(text[at - 1] ?? "") && /\d/.test(text[at + name.length + 1] ?? "")) return true;
  }
  return false;
}

/** A download of a skill that was cut short leaves its folder without this file. */
const isSkillThere = (name: string, homes: Pick<Homes, "claudeHome">): There => isFileThere(pathIn(skillsFolder(homes), `${name}/SKILL.md`));

const isProgram = (name: (typeof dependencyNames)[number]): name is Program => !isPlugin(name);
async function isThere(name: Program, places: Places): Promise<There> {
  const { source } = DEPENDENCIES[name];
  switch (source.from) {
    case "homebrew": case "uv": return isProgramThere(name);
    case "npm": case "npm-status-line": return isNpmPackageThere(source.name);
    case "npm-server": return isServerThere(name, places);
    case "pnpm-store": return isInPnpmStore(source.name, places);
    case "skill-repository": return isSkillThere(name, places);
  }
}
async function programsOn(places: Places): Promise<Machine["programs"]> {
  const found = new Map(await Promise.all(dependencyNames.filter(isProgram).map(async (name) => [name, await isThere(name, places)] as const)));
  const of = (name: Program): There => found.get(name) ?? "not-known";
  return {
    "git": of("git"), "node": of("node"), "pnpm": of("pnpm"), "gh": of("gh"), "jq": of("jq"), "rg": of("rg"), "uv": of("uv"), "docker": of("docker"), "aws": of("aws"), "perl": of("perl"),
    "@playwright/cli": of("@playwright/cli"), "chrome-devtools": of("chrome-devtools"), "motion": of("motion"), "ccstatusline": of("ccstatusline"), "notebooklm": of("notebooklm"),
    "context7": of("context7"), "@pencil.dev/cli": of("@pencil.dev/cli"), "humanizer": of("humanizer"),
  };
}

// ---- the two text files, the layout of the status line and the topic

/** A text file of the principal's, with what stands in it between two marks. */
export async function fileWithMarks(path: string, marks: Marks): Promise<FileAt> {
  const file = await principalsFile(path);
  return { path, file: file.is === "text" ? { is: "text", text: markedText(file.text, marks), writable: file.writable } : file };
}
/** The text between the marks of a page of the plugin. Empty where that page is not there or has none. */
async function principlesIn({ plugin }: Places): Promise<string> {
  const { file } = await fileWithMarks(pathIn(plugin, "context/working-principles.md"), MARKS.instructions);
  return file.is === "text" && file.text.found === "one" ? file.text.ours : "";
}

/** The program that draws the line writes the version of its own form into the file, and that alone makes no layout another one. */
async function layoutOn(places: Places): Promise<OnDisk["layout"]> {
  const path = pathIn(places.home, ".config/ccstatusline/settings.json");
  const [shipped, there] = await Promise.all([objectAt(shippedLayout(places)), objectAt(path)]);
  if (there !== null && there.text === null) return { path, is: "absent" };
  return { path, is: shipped !== null && there !== null && digestOfLayout(shipped) === digestOfLayout(there) ? "ours" : "other" };
}
const digestOfLayout = ({ holds: { version: _, ...layout } }: ObjectFile): string => digestOfValue(layout);

async function topicOn({ claudeHome }: Places, kept: MachineSettings["notifications"]): Promise<Machine["notifications"]> {
  const topicFile = kept?.topicFile ?? pathIn(claudeHome, "cron.env");
  const topic = await topicAt({ topicFile, topicName: kept?.topicName ?? TOPIC_NAME });
  return { kept, topicFile, topic: topic.ok ? digestOf(topic.value) : null };
}

// ---- the machine

/** What was found on the machine, with what was kept of its notifications. */
export async function machineFound(places: Places, kept: MachineSettings["notifications"]): Promise<Health["machine"]> {
  const settings = await objectAt(settingsFile(places));
  const { shellStart: startFile, instructions: instructionsFile } = changedPlaces(places);
  const [plugins, programs, copies, catalogs, layout, shellStart, instructions, principles, notifications] = await Promise.all([
    listedPlugins(places, settings), programsOn(places), copiesOnDisk(places), objectAt(catalogsFile(places)), layoutOn(places),
    startFile === null ? null : fileWithMarks(startFile, MARKS.shellStart),
    fileWithMarks(instructionsFile, MARKS.instructions), principlesIn(places), topicOn(places, kept),
  ]);
  return {
    plugins, programs, notebookSkill: isSkillThere("notebooklm", places),
    disk: { copies, catalogs: catalogs === null ? null : Object.keys(catalogs.holds), skills: skillsFolder(places), layout },
    settings: settings === null ? null : claudeSettings(settings), shellStart, instructions, principles, notifications,
  };
}

/**
 * The folders bionic 2.x kept its files in that are still there, which are named to the principal and left, and those nobody could look
 * into for one. Those in the project's git folder are looked for where that folder is given.
 */
export async function earlierFolders({ claudeHome, project, temp }: Places, gitFolder: string | null = null): Promise<{ readonly folders: readonly string[]; readonly unread: readonly string[] }> {
  const below = [[claudeHome, EARLIER_PLACES.claudeHome], [project, EARLIER_PLACES.project], ...(temp === null ? [] : [[temp, EARLIER_PLACES.temp] as const]), ...(gitFolder === null ? [] : [[gitFolder, EARLIER_PLACES.gitFolder] as const])] as const;
  const found = await Promise.all(below.flatMap(([folder, names]) => names.map(async (name) => {
    // A name that ends in a slash is a whole folder, and any other one is how the names begin.
    const at = pathIn(folder, name);
    const there = await foldersIn(folderOf(at));
    if (!there.ok) return { folders: [], unread: [folderOf(at)] };
    return { folders: there.value.filter((one) => (name.endsWith("/") ? one === nameIn(at) : one.startsWith(nameIn(at)))).map((one) => pathIn(folderOf(at), one)), unread: [] };
  })));
  return { folders: found.flatMap(({ folders }) => folders), unread: [...new Set(found.flatMap(({ unread }) => unread))] };
}

// ---- the health of the install

/** What the harness said of itself to the core, and what the core answers it. */
export interface Harness {
  readonly version: string | null;
  /** The names of the events the program answers. */
  readonly events: readonly string[];
}
export interface HealthAsked extends Means {
  readonly places: Places;
  readonly harness: Harness;
  readonly kept: MachineSettings["notifications"];
  /** What this session has of the names setup sets for every one. */
  readonly environment: Health["environment"];
}

export async function healthFound({ places, harness, kept, environment, clock, store }: HealthAsked): Promise<Health> {
  const machine = await machineFound(places, kept);
  const bun = checkBun();
  const own = machine.plugins?.find(({ id }) => partsOf(id).plugin === partsOf(BIONIC).plugin);
  const [git, catalog, pages, unlistedEvents, project, monitors, configuration] = await Promise.all([
    ask(COMMANDS.version("/")), catalogOf(places, own?.id ?? BIONIC), pagesOf(places), eventsNotListed(places, harness), memoryOfProject(places), monitorsOf(store),
    configurationOf(checkoutOf(projectHere()).main),
  ]);
  return {
    versions: { bun: bun.ok ? bun.value : bun.error.found, claudeCode: harness.version, git }, machine,
    bionic: { runsFrom: places.plugin, catalog, files: filesOf(places, pages.shipped), unlistedEvents, pages, changedSinceStart: null },
    environment, project, monitors, secondsBetweenPasses: configuration.interval, now: clock.now(), outdated: [],
  };
}

async function catalogOf(homes: Places, id: string): Promise<Catalog> {
  const named = partsOf(id);
  const source = objectIn(objectIn((await objectAt(catalogsFile(homes)))?.holds ?? null, named.catalog), "source");
  if (source === null) return { from: "not-known" };
  if (textIn(source, "source") === "directory") return { from: "folder" };
  const found = await entryInCatalog(homes, named);
  const at = textIn(found?.entry ?? null, "source");
  return { from: "repository", newest: found === null || at === null ? null : await versionIn(pathIn(found.folder, at)) };
}

/** What the plugin cannot start or set up without, beside its pages. */
const NEEDED = [".claude-plugin/plugin.json", "hooks/hooks.json", "ts/main.ts", "context/working-principles.md", "ccstatusline/settings.json"] as const;
type Pages = Health["bionic"]["pages"];
/** The size of the file a path leads to. Null where there is none that can be used. */
function sizeOf(path: string): number | null {
  const real = resolved(path);
  const there = real.ok ? standing(real.value) : real;
  return there.ok && there.value?.isFile() === true ? there.value.size : null;
}
const filesOf = ({ plugin }: Places, shipped: Pages["shipped"]): Health["bionic"]["files"] =>
  [...new Set([...NEEDED, ...Object.keys(shipped ?? {})])].map((path) => ({ path, bytes: sizeOf(pathIn(plugin, path)) }));
/** The list of the pages gives a digest and a path on each line. */
async function pagesOf({ plugin }: Places): Promise<Pages> {
  const list = await principalsFile(pathIn(plugin, "integrity/rendered.sha256"));
  if (list.is !== "text") return { shipped: null, now: {} };
  const shipped = Object.fromEntries(list.text.split("\n").flatMap((line) => {
    const [, digest, path] = /^([0-9a-f]{64}) {2}(.+)$/.exec(line) ?? [];
    return digest === undefined || path === undefined ? [] : [[path, digest]];
  }));
  const now = await Promise.all(Object.keys(shipped).map(async (path) => [path, await readBytes(pathIn(plugin, path))] as const));
  return { shipped, now: Object.fromEntries(now.flatMap(([path, bytes]) => (bytes.ok && bytes.value !== null ? [[path, digestOf(bytes.value)]] : []))) };
}
/** The events the program answers that the plugin's own list does not name. */
async function eventsNotListed({ plugin }: Places, { events }: Harness): Promise<readonly string[]> {
  const list = await objectAt(pathIn(plugin, "hooks/hooks.json"));
  const groups = Object.values(objectIn(list?.holds ?? null, "hooks") ?? {}).flatMap((all) => (isList(all) ? all.filter(isMembers) : []));
  const entries = groups.map((group) => under(group, "hooks")).flatMap((all) => (isList(all) ? all.filter(isMembers) : []));
  const named = new Set(entries.map((entry) => textIn(entry, "tool")));
  return events.filter((name) => !named.has(name));
}

async function memoryOfProject(places: Places): Promise<Health["project"]> {
  const files = await Promise.all(projectSettings(places).map(async (path) => ({ path, file: await objectAt(path) })));
  const settings = files.flatMap(({ path, file }) => (file === null ? [] : [{ path, memoryOff: writtenIn(objectIn(file.holds, "env"), MEMORY_OFF) }]));
  // Claude Code names a project's folder by its path, with a dash for all that is no letter and no digit.
  const folder = pathIn(places.claudeHome, `projects/${known(resolved(places.project)).replace(/[^A-Za-z0-9]/g, "-")}/memory`);
  const notes = known(standing(folder)) === null ? null : filesUnder(folder);
  return { settings: settings.length === files.length ? settings : null, notes: { folder, files: notes === null ? 0 : notes.ok ? notes.value.files : null } };
}

/** The monitor of each session of the project that is open. A pass that was made before the session's last start is of a process that was to end, and says nothing of this one. */
async function monitorsOf(store: Store): Promise<Health["monitors"]> {
  const sessions = await livenessOfSessions(await idsKept(sessionRecord.place, store), store);
  const open = (await Promise.all([...sessions].flatMap(([session, is]) => (is === "alive" ? [lastPassOf(session, store)] : [])))).filter((one) => one !== null);
  const running = await readProcesses(open.flatMap(({ last }) => (last === null ? [] : [last.core.pid])), deadlineIn(SYSTEM_MS));
  return open.map((one) => ({ ...one, core: one.last === null || !running.ok ? "unknown" : isRunning(one.last.core, running.value) ? "alive" : "dead" }));
}
async function lastPassOf(session: SessionId, store: Store): Promise<Omit<Health["monitors"][number], "core"> | null> {
  const [starts, pass] = await Promise.all([recordAt(liveSession, { session }, store, () => {}), valueAt(monitorPass, { session }, store, () => {})]);
  const since = starts.at(-1)?.at;
  return since === undefined ? null : { session, since, last: pass !== null && pass.at >= since ? pass : null };
}
