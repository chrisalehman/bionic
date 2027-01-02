// The rules on whether an install is in order: of everything the health report looks at, when it says that something is wrong, is
// worth knowing or could not be found out. Each tells of one thing and holds nothing up. The report is a line on each thing looked at.
import type { SaidIn } from "../../core/consult.ts";
import { chooses, tells } from "../../core/rule.ts";
import { secondsOf, type Timestamp } from "../../core/time.ts";
import { BIONIC_VERSION } from "../../core/version.ts";
import type { MonitorOfSession } from "../agents/types.ts";
import { BIONIC, type DependencyName, pluginNamed, toUpgrade } from "./dependencies.ts";
import { type ClaudeSettings, ENVIRONMENT, type Machine, offersOn } from "./offers.ts";
import { clearText, functionState } from "./text-files.ts";
import type { DoctorLine, DoctorReport, Hindrance, NeededVersion, SetupOffer } from "./types.ts";
import { isOlder, isTried, type ListedPlugin, neededVersions, type VersionsSaid } from "./versions.ts";

// ---- what was found

/** Where the catalog stands that bionic is installed from. A folder is its maker's own, and Claude Code runs what stands in it. */
export type Catalog =
  /** `newest` is the version it offers now. Null where that could not be read. */
  | { readonly from: "repository"; readonly newest: string | null }
  | { readonly from: "folder" }
  | { readonly from: "not-known" };

/** The digest of each page, by its path in the plugin. */
type Pages = Readonly<Record<string, string>>;
/** The pages rendered for the plugin: what each was as it was shipped, null where the plugin has no list of that, and what it is now. */
interface ComparedPages {
  readonly shipped: Pages | null;
  readonly now: Pages;
}

/** Claude Code's own memory in the project at hand. */
interface ProjectMemory {
  /** The project's settings files, the one that decides first before the others, with what each holds for the name that switches the memory off. Null where one cannot be read. */
  readonly settings: readonly { readonly path: string; readonly memoryOff: string | null }[] | null;
  /** The folder Claude Code keeps its notes on the project in, and how many files are in it. Null where that cannot be told. */
  readonly notes: { readonly folder: string; readonly files: number | null };
}

/** The monitor of a session that is open. */
interface OpenSessionMonitor extends MonitorOfSession {
  /** Since when the session is known to bionic. */
  readonly since: Timestamp;
}

interface NewerProgram {
  readonly program: DependencyName;
  readonly installed: string;
  readonly newest: string;
}

/** The machine as setup sees it, its plugins with their versions. */
interface MachineWithVersions extends Machine {
  readonly plugins: readonly ListedPlugin[] | null;
}

/** What was found on the machine, in the plugin and in the project. Nothing here is asked again. */
export interface Health {
  readonly versions: VersionsSaid;
  readonly machine: MachineWithVersions;
  readonly bionic: {
    /** The folder this session's core was started from. */
    readonly runsFrom: string;
    readonly catalog: Catalog;
    /** Each file the plugin cannot do without, with its length. Null where it is not there. */
    readonly files: readonly { readonly path: string; readonly bytes: number | null }[];
    /** The events the program answers and the plugin's own list does not name. */
    readonly unlistedEvents: readonly string[];
    readonly pages: ComparedPages;
    /** The files Claude Code reads as a session starts that are not what they were as this one did. Null where that was not kept. */
    readonly changedSinceStart: readonly string[] | null;
  };
  /** What the session's own environment holds. */
  readonly environment: Readonly<Record<string, string>>;
  readonly project: ProjectMemory;
  readonly monitors: readonly OpenSessionMonitor[];
  readonly secondsBetweenPasses: number;
  readonly now: Timestamp;
  /** What each manager of programs that was asked says is out of date. Null where it gave no answer. */
  readonly outdated: readonly { readonly manager: "homebrew" | "npm"; readonly programs: readonly NewerProgram[] | null }[];
}

// ---- the versions

export const programIsNewEnough = tells({
  name: "program-is-new-enough",
  decides: "Bun, Claude Code and git are each of the version bionic needs or a later one. Claude Code's is the one its first message said.",
  appliesTo: "tool",
  decide: ({ program, needed, found, enough }: NeededVersion): { readonly program: NeededVersion["program"]; readonly found: string; readonly needed: string } | null =>
    enough === false && found !== null ? { program, found, needed } : null,
});

const pluginIsOfATriedVersion = tells({
  name: "plugin-is-of-a-tried-version",
  decides: "A plugin whose pages bionic's own pages name is of a version bionic was tried with, for another may have renamed what they name.",
  appliesTo: "tool",
  decide: ({ id, version }: Pick<ListedPlugin, "id" | "version">): { readonly id: string; readonly found: string; readonly from: string; readonly before: string } | null => {
    const held = isTried({ id, version });
    return held?.is === false && version !== null ? { id, found: version, ...held.tried } : null;
  },
});

// ---- bionic's own copy

const bionicIn = (plugins: readonly ListedPlugin[]): ListedPlugin | undefined => pluginNamed("bionic", plugins);

const bionicIsOnThePluginList = tells({
  name: "bionic-is-on-the-plugin-list",
  decides: "bionic stands on Claude Code's list of plugins and is switched on there: a session that starts without it has none of its rules.",
  appliesTo: "tool",
  decide: ({ plugins }: { readonly plugins: readonly ListedPlugin[] | null }): { readonly bionic: string; readonly is: "absent" | "switched-off" } | null => {
    if (plugins === null) return null;
    const listed = bionicIn(plugins);
    return listed === undefined ? { bionic: BIONIC, is: "absent" } : listed.enabled ? null : { bionic: listed.id, is: "switched-off" };
  },
});

const bionicIsUpToDate = tells({
  name: "bionic-is-up-to-date",
  decides: "The bionic that is installed is the one its catalog offers. A catalog that is a folder is run as it stands, so there is nothing to fetch.",
  appliesTo: "tool",
  decide: ({ version, catalog }: { readonly version: string | null; readonly catalog: Catalog }): { readonly installed: string; readonly offered: string; readonly is: "older" | "later" } | null => {
    if (version === null || catalog.from !== "repository" || catalog.newest === null) return null;
    const is = isOlder(version, catalog.newest) === true ? "older" : isOlder(catalog.newest, version) === true ? "later" : null;
    return is === null ? null : { installed: version, offered: catalog.newest, is };
  },
});

const sessionRunsTheInstalledCopy = tells({
  name: "session-runs-the-installed-copy",
  decides: "This session runs the copy of bionic that Claude Code's list names: after an update, or where it was started on a folder by name, it runs another.",
  appliesTo: "tool",
  decide: ({ runsFrom, folder, catalog }: { readonly runsFrom: string; readonly folder: string | null; readonly catalog: Catalog }): { readonly runs: string; readonly from: string; readonly installed: string } | null =>
    // For a catalog that is a folder the list names a copy that Claude Code does not run.
    catalog.from === "folder" || folder === null || folder === runsFrom ? null : { runs: BIONIC_VERSION, from: runsFrom, installed: folder },
});

export const sessionHasThePluginAsItIs = tells({
  name: "session-has-the-plugin-as-it-is",
  decides: "What Claude Code read of the plugin as the session started is what stands there now: it reads none of it again.",
  appliesTo: "tool",
  decide: ({ changedSinceStart }: Pick<Health["bionic"], "changedSinceStart">): { readonly files: readonly string[] } | null =>
    changedSinceStart === null || changedSinceStart.length === 0 ? null : { files: changedSinceStart },
});

const pluginIsWhole = tells({
  name: "plugin-is-whole",
  decides: "Each file the plugin cannot do without is there and holds something.",
  appliesTo: "tool",
  decide: ({ files, catalog: { from } }: Pick<Health["bionic"], "files" | "catalog">): { readonly files: readonly string[]; readonly from: Catalog["from"] } | null => {
    const missing = files.filter(({ bytes }) => bytes === null || bytes === 0).map(({ path }) => path);
    return missing.length === 0 ? null : { files: missing, from };
  },
});

const everyEventIsListed = tells({
  name: "every-event-is-listed",
  decides: "The plugin's list of events names each one the program answers: about one that is missing Claude Code asks nobody, and its guardrail is not there.",
  appliesTo: "tool",
  decide: ({ unlistedEvents, catalog: { from } }: Pick<Health["bionic"], "unlistedEvents" | "catalog">): { readonly events: readonly string[]; readonly from: Catalog["from"] } | null =>
    unlistedEvents.length === 0 ? null : { events: unlistedEvents, from },
});

const pagesAreAsShipped = tells({
  name: "pages-are-as-shipped",
  decides: "The rendered pages are what they were as the plugin was shipped. A person may change one, so a changed page is named and is no fault.",
  appliesTo: "tool",
  decide: ({ shipped, now }: ComparedPages): { readonly pages: readonly string[] } | null => {
    const pages = Object.entries(shipped ?? {}).filter(([path, digest]) => now[path] !== digest).map(([path]) => path);
    return pages.length === 0 ? null : { pages };
  },
});

// ---- what setup does

interface OfferOnMachine {
  readonly offer: SetupOffer;
  readonly machine: Machine;
}
/** The items a person may well do without. One they took once and that no longer does its work is no choice of theirs. */
function isChoice({ offer: { item }, machine: { shellStart, notifications: { kept, topic } } }: OfferOnMachine): boolean {
  switch (item) {
    case "working-principles": return true;
    // Without their topic, notifications that were set up go to nobody.
    case "notify": return kept === null || topic !== null;
    case "claude-proxy": {
      const text = shellStart === null ? null : clearText(shellStart.file);
      return text === null || functionState(text) !== "earlier";
    }
    default: return false;
  }
}

const setupItemIsDone = tells({
  name: "setup-item-is-done",
  decides: "Each item of setup that bionic counts on is done on this machine, by what setup itself goes by.",
  appliesTo: "tool",
  decide: (one: OfferOnMachine): { readonly item: string } | null => (one.offer.state === "to-do" && !isChoice(one) ? { item: one.offer.item } : null),
});

const choiceIsOffered = tells({
  name: "choice-is-offered",
  decides: "An item of setup that is the principal's choice and not taken is named, and is no fault.",
  appliesTo: "tool",
  decide: (one: OfferOnMachine): { readonly item: string } | null => (one.offer.state === "to-do" && isChoice(one) ? { item: one.offer.item } : null),
});

const itemWaitsForThePrincipal = tells({
  name: "item-waits-for-the-principal",
  decides: "An item that setup cannot do until the principal has settled something is named with what that is.",
  appliesTo: "tool",
  decide: (offer: SetupOffer): { readonly item: string; readonly by: Hindrance } | null => (offer.state === "stopped" ? { item: offer.item, by: offer.by } : null),
});
/** What the principal may have wanted so. With any other of them, something does not work. */
const MAY_BE_WANTED: ReadonlySet<Hindrance> = new Set(["read-only-file-stays", "changed-function-stays", "shell-start-file-is-known", "notifications-have-a-topic"]);

const settingsHoldInTheSession = tells({
  name: "settings-hold-in-the-session",
  decides: "What bionic had written for every session is so in this one: a session takes the names it has as it starts.",
  appliesTo: "tool",
  decide: ({ settings, environment }: { readonly settings: ClaudeSettings | null; readonly environment: Health["environment"] }): { readonly names: readonly string[] } | null => {
    const names = Object.entries(ENVIRONMENT).filter(([name, value]) => settings?.environment[name] === value && environment[name] !== value).map(([name]) => name);
    return names.length === 0 ? null : { names };
  },
});

// ---- the project

export const MEMORY_OFF = "CLAUDE_CODE_DISABLE_AUTO_MEMORY" satisfies keyof typeof ENVIRONMENT;
/** The values Claude Code takes for a yes. With any other the memory stays on. */
const YES = /^\s*(?:1|true|yes|on)\s*$/i;
const memoryStaysOffInTheProject = tells({
  name: "memory-stays-off-in-the-project",
  decides: "No settings of the project switch Claude Code's own memory on again, and it has kept no notes there from before: they would come into every session unread.",
  appliesTo: "tool",
  decide: ({ settings, notes: { folder, files } }: ProjectMemory): { readonly name: string; readonly settings: string; readonly folder: string; readonly notes: number } | null => {
    const first = settings?.find(({ memoryOff }) => memoryOff !== null);
    const on = first === undefined || YES.test(first.memoryOff ?? "") ? "" : first.path;
    return on === "" && (files ?? 0) === 0 ? null : { name: MEMORY_OFF, settings: on, folder, notes: files ?? 0 };
  },
});

// ---- the monitor

/** So many passes in a row that did not come are no delay. */
const PASSES_MISSED = 3;
interface Watched extends Pick<Health, "secondsBetweenPasses" | "now"> {
  readonly monitor: OpenSessionMonitor;
}
const monitorMakesItsPasses = tells({
  name: "monitor-makes-its-passes",
  decides: "The monitor of each open session has made one of the last three passes it should have made. A pass that took longer than the time between two is waited for as long as it took.",
  appliesTo: "tool",
  decide: ({ monitor: { session, since, last, core }, secondsBetweenPasses, now }: Watched): { readonly session: string; readonly seconds: number; readonly ended: boolean } | null => {
    const seconds = secondsOf(now) - secondsOf(last?.at ?? since);
    return seconds > PASSES_MISSED * Math.max((last?.tookMs ?? 0) / 1000, secondsBetweenPasses) ? { session, seconds, ended: core === "dead" } : null;
  },
});

// ---- newer programs

const newerProgramIsOut = tells({
  name: "newer-program-is-out",
  decides: "A program bionic is used with and of which its manager has a later version is named with the command that fetches it. Nothing is fetched.",
  appliesTo: "tool",
  decide: ({ program, installed, newest }: NewerProgram): { readonly program: string; readonly installed: string; readonly newest: string; readonly command: readonly string[] } | null => {
    const command = toUpgrade(program);
    return command === null ? null : { program, installed, newest, command };
  },
});

// ---- what could not be found out

type Looked = "plugin-list" | "version" | "newest-version" | "changes" | "pages" | "item" | "project-settings" | "project-notes" | "newer-programs";
export const factIsKnown = tells({
  name: "fact-is-known",
  decides: "What could not be found out is named as that, and is called neither good nor broken.",
  appliesTo: "tool",
  decide: ({ about, what, known }: { readonly about: string; readonly what: Looked; readonly known: boolean }): { readonly about: string; readonly what: Looked } | null => (known ? null : { about, what }),
});

// ---- the report

const telling = [
  programIsNewEnough, pluginIsOfATriedVersion, bionicIsOnThePluginList, bionicIsUpToDate, sessionRunsTheInstalledCopy, sessionHasThePluginAsItIs,
  pluginIsWhole, everyEventIsListed, pagesAreAsShipped,
  setupItemIsDone, choiceIsOffered, itemWaitsForThePrincipal, settingsHoldInTheSession, memoryStaysOffInTheProject,
  monitorMakesItsPasses, newerProgramIsOut, factIsKnown,
] as const;
type Told = SaidIn<typeof telling>;
type Line = DoctorLine<Told>;
/** What a rule said, with what it makes of the line. */
type Found = readonly [Exclude<Line["state"], "good">, Told | null];

/** One line: the first thing that was said of it, and good where nothing was. */
function line(about: string, ...found: readonly Found[]): Line {
  for (const [state, said] of found) if (said !== null) return { about, state, said };
  return { about, state: "good" };
}
const unless = (known: boolean, about: string, what: Looked): Found => ["not-known", factIsKnown.consult({ about, what, known })];

function healthReport({ versions, machine, bionic, environment, project, monitors, secondsBetweenPasses, now, outdated }: Health): DoctorReport<Told> {
  const { plugins, settings } = machine;
  const { catalog, pages } = bionic;
  const listed = bionicIn(plugins ?? []);
  const outOfDate = bionicIsUpToDate.consult({ version: listed?.version ?? null, catalog });
  return [
    // That git is not there at all is an item of setup.
    ...neededVersions(versions).filter(({ program }) => program !== "git" || machine.programs.git !== false)
      .map((one) => line(one.program, ["broken", programIsNewEnough.consult(one)], unless(one.enough !== "not-known", one.program, "version"))),

    // A person who switched it off meant to.
    line("bionic:listed", [listed === undefined ? "broken" : "noted", bionicIsOnThePluginList.consult({ plugins })], unless(plugins !== null, "bionic", "plugin-list")),
    ...(listed === undefined ? [] : [
      // One later than the catalog's is what its maker has, or a catalog that took a version back: an update would fetch nothing.
      line("bionic:version", [outOfDate?.facts.is === "later" ? "noted" : "broken", outOfDate],
        unless(catalog.from === "folder" || (catalog.from === "repository" && isOlder(listed.version, catalog.newest) !== "not-known"), "bionic", "newest-version")),
      line("bionic:copy", ["noted", sessionRunsTheInstalledCopy.consult({ runsFrom: bionic.runsFrom, folder: listed.folder, catalog })]),
    ]),
    line("bionic:session", ["broken", sessionHasThePluginAsItIs.consult(bionic)], unless(bionic.changedSinceStart !== null, "bionic", "changes")),
    line("bionic:files", ["broken", pluginIsWhole.consult(bionic)]),
    line("bionic:events", ["broken", everyEventIsListed.consult(bionic)]),
    line("bionic:pages", ["noted", pagesAreAsShipped.consult(pages)], unless(pages.shipped !== null && Object.keys(pages.shipped).length > 0, "bionic", "pages")),

    ...(plugins ?? []).flatMap((one) => {
      const held = isTried(one);
      return held === null ? [] : [line(one.id, ["broken", pluginIsOfATriedVersion.consult(one)], unless(held.is !== "not-known", one.id, "version"))];
    }),

    ...offersOn(machine).map((offer) => {
      const one = { offer, machine };
      const wanted = offer.state === "stopped" && MAY_BE_WANTED.has(offer.by) && isChoice(one);
      return line(offer.item, ["broken", setupItemIsDone.consult(one)], ["noted", choiceIsOffered.consult(one)], [wanted ? "noted" : "broken", itemWaitsForThePrincipal.consult(offer)], unless(offer.state !== "not-known", offer.item, "item"));
    }),
    line("session-settings", ["noted", settingsHoldInTheSession.consult({ settings, environment })]),

    line("project-memory", ["broken", memoryStaysOffInTheProject.consult(project)], unless(project.settings !== null, "project-memory", "project-settings")),
    ...(project.notes.files === null ? [line("project-notes", unless(false, project.notes.folder, "project-notes"))] : []),
    ...monitors.map((monitor) => line(`monitor:${monitor.session}`, ["broken", monitorMakesItsPasses.consult({ monitor, secondsBetweenPasses, now })])),

    ...outdated.flatMap(({ manager, programs }) =>
      programs?.map((one) => line(`newer:${one.program}`, ["noted", newerProgramIsOut.consult(one)])) ?? [line(`newer:${manager}`, unless(false, manager, "newer-programs"))]),
  ];
}

export const doctorReport = chooses({
  name: "doctor-report",
  decides: "What the health report has a line on, and whether each is good, worth knowing, not known or broken. Only a broken one asks for something to be done.",
  appliesTo: "tool",
  decide: healthReport,
});

export const healthRules = [...telling, doctorReport] as const;
