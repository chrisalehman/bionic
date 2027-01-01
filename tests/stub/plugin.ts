// What Claude Code reads of a plugin as it loads it: the tool servers it declares and its list of events. Nothing else of the plugin
// is read, and anything in these files that the stub has no rule for ends the test.
import { existsSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { EVENTS, type EventKind, isEventKind } from "./events.ts";
import { isList, isObject, isText, type Members, only, parsed } from "./json.ts";

export interface Server {
  /** As an entry of the list names it. */
  readonly name: string;
  /** What Claude Code puts before the name of a tool of this server. */
  readonly prefix: string;
  /** The program and its arguments, in which a `${NAME}` still stands for a value of the environment. */
  readonly command: string;
  readonly words: readonly string[];
  readonly env: Readonly<Record<string, string>>;
}
export interface Entry {
  readonly event: EventKind;
  readonly matcher: string | null;
  readonly server: string;
  readonly tool: string;
  readonly input: Members;
  readonly seconds: number;
  /** Whether the entry asks that its failure stop what the event reports. */
  readonly closed: boolean;
}
export interface Plugin {
  readonly name: string;
  readonly folder: string;
  readonly servers: readonly Server[];
  /** In the order of the list. */
  readonly entries: readonly Entry[];
}

const damaged = (what: string): Error => new Error(`Claude Code would not load this plugin: ${what}`);
function objectAt(found: unknown, what: string): Members {
  if (!isObject(found)) throw damaged(`${what} is no object`);
  return found;
}
function listAt(found: unknown, what: string): readonly unknown[] {
  if (!isList(found)) throw damaged(`${what} is no list`);
  return found;
}
function textAt(found: unknown, what: string): string {
  if (!isText(found) || found === "") throw damaged(`${what} is no text`);
  return found;
}
const textsAt = (found: unknown, what: string): readonly string[] => listAt(found, what).map((one) => {
  if (!isText(one)) throw damaged(`${what} holds what is no text`);
  return one;
});

const fileAt = (folder: string, path: string): Members => objectAt(parsed(readFileSync(join(folder, path), "utf8")), path);

/** One kind of part: the file at its standard place first, then what the manifest names, each a file of the plugin or the part itself. */
function declared(folder: string, manifest: Members, kind: "hooks" | "mcpServers", standard: string): readonly Members[] {
  const inFile = (path: string): Members => {
    const whole = fileAt(folder, path);
    // A list may also name the modules that run inside Claude Code, which the stub loads none of.
    only(whole, kind === "hooks" ? [kind, "description", "modules"] : [kind], path);
    return objectAt(whole[kind], `${kind} of ${path}`);
  };
  const named = manifest[kind];
  const parts = named === undefined ? [] : isList(named) ? named : [named];
  return [
    ...(existsSync(join(folder, standard)) ? [inFile(standard)] : []),
    ...parts.map((part) => {
      if (!isText(part)) return objectAt(part, `${kind} of the manifest`);
      if (!part.startsWith("./") || part.split("/").includes("..")) throw damaged(`the path ${part} leaves the plugin`);
      return inFile(part);
    }),
  ];
}

function serverOf(plugin: string, key: string, found: unknown): Server {
  const name = `plugin:${plugin}:${key}`;
  const given = objectAt(found, name);
  only(given, ["type", "command", "args", "env", "alwaysLoad"], name);
  if (given["type"] !== undefined && given["type"] !== "stdio") throw new Error(`the stub starts a server as a program, and ${name} is of another kind`);
  const env = Object.entries(objectAt(given["env"] ?? {}, `the environment of ${name}`)).map(([one, value]) => [one, textAt(value, `${one} of ${name}`)] as const);
  return {
    name, prefix: `mcp__${name.replace(/[^\w-]/g, "_")}__`, command: textAt(given["command"], `the command of ${name}`),
    words: textsAt(given["args"] ?? [], `the arguments of ${name}`), env: Object.fromEntries(env),
  };
}

function entryOf(event: EventKind, matcher: string | null, found: unknown): Entry {
  const what = `an entry for ${event}`;
  const given = objectAt(found, what);
  if (given["type"] !== "mcp_tool") throw new Error(`the stub does not model ${what} that is no call of a tool: ${String(given["type"])}`);
  only(given, ["type", "server", "tool", "input", "timeout", "onFailure", "statusMessage"], what);
  const { timeout = EVENTS[event].seconds, onFailure = "continue" } = given;
  if (typeof timeout !== "number" || timeout <= 0) throw damaged(`the time limit of ${what} is no number of seconds`);
  if (onFailure !== "continue" && onFailure !== "block") throw damaged(`onFailure of ${what} is neither "continue" nor "block"`);
  return {
    event, matcher, server: textAt(given["server"], `the server of ${what}`), tool: textAt(given["tool"], `the tool of ${what}`),
    input: objectAt(given["input"] ?? {}, `the input of ${what}`), seconds: timeout, closed: onFailure === "block",
  };
}
const entriesOf = (list: Members): readonly Entry[] => Object.entries(list).flatMap(([event, groups]) => {
  if (!isEventKind(event)) throw new Error(`the stub knows no event of Claude Code's by the name ${event}`);
  return listAt(groups, event).flatMap((one) => {
    const group = objectAt(one, `a group of ${event}`);
    only(group, ["matcher", "hooks"], `a group of ${event}`);
    const { matcher = null } = group;
    if (matcher !== null && !isText(matcher)) throw damaged(`a matcher of ${event} is no text`);
    return listAt(group["hooks"], `the entries of ${event}`).map((entry) => entryOf(event, matcher, entry));
  });
});

export function readPlugin(folder: string): Plugin {
  const manifest = fileAt(folder, ".claude-plugin/plugin.json");
  const name = textAt(manifest["name"], "the plugin's name");
  // Of two servers by one name the later stands.
  const servers = new Map(declared(folder, manifest, "mcpServers", ".mcp.json").flatMap((all) => Object.entries(all)));
  return {
    name, folder, servers: [...servers].map(([key, found]) => serverOf(name, key, found)),
    entries: declared(folder, manifest, "hooks", "hooks/hooks.json").flatMap(entriesOf),
  };
}
