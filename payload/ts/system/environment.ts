// The one file that reads the environment, and only the names of one closed list. What it gives is a value with a type for each
// thing the program needs, and never the environment itself. No name of it sets the clock, a deadline or a place of the store.
// A session's id is not on the list: the environment of a continued session names another session than its events do.
import { isAbsolute, join } from "node:path";
import { failed, type Result, succeeded } from "../core/result.ts";

/** Handed to every program that is started. */
const SHARED = ["HOME", "PATH", "TMPDIR", "LANG", "LC_ALL"] as const;
/** What each program is handed beside them. A token and the agent's socket go to the one child they are for, and into no value. */
const HANDED = {
  git: ["SSH_AUTH_SOCK"], gh: ["GH_TOKEN", "GITHUB_TOKEN"], system: [],
  // What the program that asks a model finds its account by, and its way out of this machine. Whoever signs in by another name gets no answer.
  model: [
    "CLAUDE_CONFIG_DIR", "USER", "ANTHROPIC_API_KEY", "ANTHROPIC_AUTH_TOKEN", "ANTHROPIC_BASE_URL", "CLAUDE_CODE_OAUTH_TOKEN",
    "HTTPS_PROXY", "HTTP_PROXY", "NO_PROXY", "NODE_EXTRA_CA_CERTS",
  ],
} as const;

/** What setup has Claude Code hand to every session, so that the health report can say whether this one has it. */
const SET_FOR_SESSIONS = ["CLAUDE_CODE_ENABLE_TODO_TOOLS", "BASH_MAX_TIMEOUT_MS", "CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS", "CLAUDE_CODE_DISABLE_AUTO_MEMORY"] as const;

/** The closed list. */
export type EnvironmentName =
  | (typeof SHARED)[number]
  | (typeof HANDED)[keyof typeof HANDED][number]
  | "CLAUDE_PROJECT_DIR" | "CLAUDE_PLUGIN_ROOT"
  | (typeof SET_FOR_SESSIONS)[number]
  | "SHELL" | "CLAUDE_CODE_ENTRYPOINT" | "CLAUDE_CODE_SESSION_ATTENDED" | "CLAUDE_PID";

type Source = Readonly<Record<string, string | undefined>>;

export interface NoFolder {
  readonly name: EnvironmentName;
  readonly why: "absent" | "not-a-whole-path";
}
/** A folder's whole path. That a folder stands there is not asked. */
export type Folder = Result<string, NoFolder>;

export interface Environment {
  readonly home: Folder;
  /** Claude Code's own folder: the one rule for every file of it. */
  readonly claudeHome: Folder;
  readonly project: Folder;
  readonly plugin: Folder;
  readonly temp: Folder;
  /** How Claude Code says its process was started, and whether a person attends it, each as it was written. */
  readonly startedAs: string | null;
  readonly attended: string | null;
  /**
   * Whether Claude Code was started from a shell of another session. Claude Code hands its own process id to what its shell starts and
   * sets none for its own servers, so a server that has one got it from a session further up. Whose id it is, is not read.
   */
  readonly isInsideAnother: boolean;
  /** The longest time limit the harness gives a shell call, in milliseconds. */
  readonly longestShellCall: number | null;
  /** The shell the principal's terminal starts, by its path. */
  readonly shell: string | null;
  /** Of the names setup has set for every session those this one holds, each as it was written. */
  readonly setForSessions: Readonly<Record<string, string>>;
}

export function readEnvironment(source: Source = process.env): Environment {
  const home = folder(source, "HOME");
  const inHome = home.ok ? succeeded(join(home.value, ".claude")) : home;
  return {
    home,
    claudeHome: held(source, "CLAUDE_CONFIG_DIR") === null ? inHome : folder(source, "CLAUDE_CONFIG_DIR"),
    project: folder(source, "CLAUDE_PROJECT_DIR"),
    plugin: folder(source, "CLAUDE_PLUGIN_ROOT"),
    temp: held(source, "TMPDIR") === null ? succeeded("/tmp") : folder(source, "TMPDIR"),
    startedAs: held(source, "CLAUDE_CODE_ENTRYPOINT"),
    attended: held(source, "CLAUDE_CODE_SESSION_ATTENDED"),
    isInsideAnother: held(source, "CLAUDE_PID") !== null,
    longestShellCall: milliseconds(held(source, "BASH_MAX_TIMEOUT_MS")),
    shell: held(source, "SHELL"),
    setForSessions: heldOf(source, SET_FOR_SESSIONS),
  };
}

/**
 * The environment a program is started with: git, gh, the one that asks a model, or one of the system's own. It may hold a token, so it is made for that one
 * start and kept nowhere.
 */
export function childEnvironment(program: keyof typeof HANDED, source: Source = process.env): Readonly<Record<string, string>> {
  return heldOf(source, [...SHARED, ...HANDED[program]]);
}

/** Those of these names that hold something, each with what it holds. */
const heldOf = (source: Source, names: readonly EnvironmentName[]): Readonly<Record<string, string>> =>
  Object.fromEntries(names.flatMap((name) => {
    const value = held(source, name);
    return value === null ? [] : [[name, value]];
  }));

/** A name that holds nothing is as one that is absent. */
function held(source: Source, name: EnvironmentName): string | null {
  const value = source[name];
  return value === undefined || value === "" ? null : value;
}

function folder(source: Source, name: EnvironmentName): Folder {
  const value = held(source, name);
  if (value === null) return failed({ name, why: "absent" });
  return isAbsolute(value) ? succeeded(value) : failed({ name, why: "not-a-whole-path" });
}

/** A limit of no time is none. */
function milliseconds(value: string | null): number | null {
  const whole = value !== null && /^[0-9]+$/.test(value) ? Number(value) : 0;
  return whole > 0 && Number.isSafeInteger(whole) ? whole : null;
}
