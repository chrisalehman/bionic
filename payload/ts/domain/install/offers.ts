// What setup offers on a machine, and why each offer stands as it does: all from what was found there.
import { type Digest, digestOfValue } from "../../core/text/digest.ts";
import type { MachineSettings } from "../../formats/home-store/machine-settings.ts";
import {
  DEPENDENCIES, type DependencyName, dependencyNames, drawsOurStatusLine, type InstalledPlugin, isPlugin, type OnDisk, otherCopies, pluginNamed, pluginsTwice, type Program,
  switchOn, type There, toInstall,
} from "./dependencies.ts";
import { changedFunction, CLAUDE_FUNCTION, clearText, type FileAt, functionState, noText, readOnly } from "./text-files.ts";
import type { ChangedFile, Hindrance, SetupChange, SetupOffer } from "./types.ts";

// ---- Claude Code's own settings

/** What the settings file of Claude's home says of what bionic asks of it. A file that is not there says nothing of any. */
export interface ClaudeSettings {
  /** The names it hands to every session, each with its value. */
  readonly environment: Readonly<Record<string, string>>;
  readonly permissionMode: string | null;
  /** The command that draws the status line. */
  readonly statusLine: string | null;
}

/**
 * What bionic needs every session to start with: the task list a plan's steps are followed in, half an hour for the longest shell
 * command, and the channel an agent reports through. Claude Code's own memory is off, since it brings notes no one has read into every
 * session.
 */
export const ENVIRONMENT = {
  CLAUDE_CODE_ENABLE_TODO_TOOLS: "1",
  BASH_MAX_TIMEOUT_MS: "1800000",
  CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS: "1",
  CLAUDE_CODE_DISABLE_AUTO_MEMORY: "1",
} as const;
/** Claude Code then asks the principal only about what it finds risky, and not about each command. */
const PERMISSION_MODE = "auto";

const setEnvironment = (name: string, to: string | null): SetupChange => ({ changes: "claude-setting", member: ["env", name], to });
const setPermissionMode = (to: string | null): SetupChange => ({ changes: "claude-setting", member: ["permissions", "defaultMode"], to });

/**
 * What is taken out of Claude Code's settings with bionic: its four names, whatever they hold by now, and the permission mode only
 * while it is the one setup offers, since another is the principal's own choice.
 */
export const settingsToTakeOut = ({ environment, permissionMode }: ClaudeSettings): readonly SetupChange[] => [
  ...Object.keys(ENVIRONMENT).filter((name) => (environment[name] ?? "") !== "").map((name) => setEnvironment(name, null)),
  ...(permissionMode === PERMISSION_MODE ? [setPermissionMode(null)] : []),
];

// ---- the notifications

/** The name setup looks for in the file that holds the topic, and what begins each title, until the principal has others. */
export const TOPIC_NAME = "BIONIC_NTFY_TOPIC";
const TITLE_PREFIX = "bionic";

/** What is kept of a topic and the word sent to it. A phone may write the word's first letter large, so letter case and blanks do not count. */
export const digestOfTopicAndWord = (topic: string, word: string): Digest => digestOfValue([topic, word.toLowerCase().replace(/\s/g, "")]);

// ---- the machine

/** What was found on the machine. Nothing here is asked of it again. */
export interface Machine {
  /** As Claude Code lists them. Null where its list could not be read. */
  readonly plugins: readonly InstalledPlugin[] | null;
  readonly programs: Readonly<Record<Program, There>>;
  /** Whether notebooklm's own skill is among the principal's. Its program is of no use to Claude without it. */
  readonly notebookSkill: boolean;
  readonly disk: OnDisk;
  /** Null where the file is there and cannot be read as settings. */
  readonly settings: ClaudeSettings | null;
  /** Null where the principal's shell is none whose start file bionic knows. */
  readonly shellStart: FileAt | null;
  readonly instructions: FileAt;
  /** The working principles as this version ships them, each line whole. */
  readonly principles: string;
  readonly notifications: {
    readonly kept: MachineSettings["notifications"];
    /** The file the topic was looked for in: the one that is kept, or the one setup takes first. */
    readonly topicFile: string;
    /** The digest of the topic it holds, and null where it holds none that can be used. */
    readonly topic: Digest | null;
  };
}

type State = { readonly state: "done" } | { readonly state: "to-do" | "not-known"; readonly changes: readonly SetupChange[] } | { readonly state: "stopped"; readonly by: Hindrance };
const DONE: State = { state: "done" };
const toDo = (...changes: readonly SetupChange[]): State => ({ state: "to-do", changes });
const stopped = (by: Hindrance): State => ({ state: "stopped", by });

/** Every item of setup on this machine, in the order they are offered in. */
export function offersOn(machine: Machine): readonly SetupOffer[] {
  const { plugins, settings, shellStart, instructions, principles, notifications } = machine;
  const each = (one: SetupOffer["class"], kind: string, state: (name: DependencyName) => State): readonly SetupOffer[] =>
    dependencyNames.filter((name) => DEPENDENCIES[name].class === one).map((name) => ({ item: `${kind}:${name}`, class: one, ...state(name) }));
  const tool = (name: DependencyName): State => toolState(name, machine);
  const inSettings = (state: (settings: ClaudeSettings) => State): State => (settings === null ? stopped("claude-settings-can-be-read") : state(settings));
  return [
    ...pluginsTwice(plugins ?? []).map(({ plugin, ids }): SetupOffer => {
      const changes = otherCopies(ids);
      return { item: `duplicate:${plugin}`, class: "extra", ...(changes === null ? stopped("copies-of-others-are-not-chosen-between") : toDo(...changes)) };
    }),
    ...each("core", "dependency", (name) => neededPlugin(name, plugins)),
    ...each("basic", "tool", tool),
    ...each("extra", "tool", tool),
    { item: "environment", class: "basic", ...inSettings(environmentState) },
    { item: "claude-proxy", class: "extra", ...(shellStart === null ? stopped("shell-start-file-is-known") : functionOffer(shellStart)) },
    { item: "permission-mode", class: "extra", ...inSettings(({ permissionMode }) => (permissionMode === PERMISSION_MODE ? DONE : toDo(setPermissionMode(PERMISSION_MODE)))) },
    { item: "working-principles", class: "extra", ...principlesOffer(instructions, principles) },
    { item: "notify", class: "extra", ...notificationsState(notifications) },
  ];
}

function toolState(name: DependencyName, { plugins, programs, notebookSkill, settings, disk }: Machine): State {
  const there = isPlugin(name) ? (plugins === null ? "not-known" : pluginNamed(name, plugins) !== undefined) : programThere(name);
  return there === true ? DONE : { state: there === false ? "to-do" : "not-known", changes: toInstall(name, plugins, disk, isPlugin(name) ? there : programs[name]) };

  function programThere(program: Program): There {
    const found = programs[program];
    // The command and the layout show that the status line works also where npm could not be asked for its program.
    if (program === "ccstatusline") return found !== false && statusLineIsOurs(settings?.statusLine ?? null, disk.layout.is);
    return program === "notebooklm" && found === true ? notebookSkill : found;
  }
}

/** A command that goes through `npx` looks the package up each time the line is drawn. */
const statusLineIsOurs = (command: string | null, layout: OnDisk["layout"]["is"]): boolean => drawsOurStatusLine(command) && command?.startsWith("npx ") === false && layout === "ours";

function neededPlugin(name: string, plugins: readonly InstalledPlugin[] | null): State {
  if (plugins === null) return stopped("plugin-list-can-be-read");
  const found = pluginNamed(name, plugins);
  if (found === undefined) return stopped("missing-plugin-comes-back-with-bionic");
  return found.enabled ? DONE : toDo(switchOn(found));
}

function environmentState({ environment }: ClaudeSettings): State {
  const missing = Object.entries(ENVIRONMENT).filter(([name, value]) => environment[name] !== value);
  return missing.length === 0 ? DONE : toDo(...missing.map(([name, value]) => setEnvironment(name, value)));
}

function functionOffer(at: FileAt): State {
  const text = clearText(at.file);
  if (text === null) return notClear(at);
  if (functionState(text) === "current") return DONE;
  return changedFunction({ ...at, to: "write" }) === null ? written("shell-start", CLAUDE_FUNCTION, at) : stopped("changed-function-stays");
}
/** What stands between the marks of this file is bionic's alone, as the text itself says, so a changed one is put right. */
function principlesOffer(at: FileAt, principles: string): State {
  const text = clearText(at.file);
  if (text === null) return notClear(at);
  return text.found === "one" && text.ours === principles ? DONE : written("instructions", principles, at);
}
const notClear = (at: FileAt): State => stopped(noText(at) === null ? "marks-pair-up" : "changed-file-is-text");
const written = (file: ChangedFile, to: string, at: FileAt): State => (readOnly(at) === null ? toDo({ changes: "marked-text", file, to }) : stopped("read-only-file-stays"));

/** That a message went out does not show that the principal reads the topic: only the word it carried, typed back, does. */
export const isReadByThePrincipal = (kept: MachineSettings["notifications"], topic: Digest): boolean => kept?.reader.is === "confirmed" && kept.reader.topic === topic;

function notificationsState({ kept, topicFile, topic }: Machine["notifications"]): State {
  if (topic === null) return stopped("notifications-have-a-topic");
  if (isReadByThePrincipal(kept, topic)) return DONE;
  return toDo({ changes: "notifications", topicFile, topicName: kept?.topicName ?? TOPIC_NAME, titlePrefix: kept?.titlePrefix ?? TITLE_PREFIX });
}
