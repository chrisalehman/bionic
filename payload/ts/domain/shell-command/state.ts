// What is known at one place of a command's text: the folders the shell may stand in, and what its variables hold. Where two ways
// come together, what is known is what holds on both.
import type { Held, Word } from "../../core/command-words.ts";
import type { Argument, ShellCommand } from "./types.ts";

/** Null where the text does not say. None where no way leads there. */
export type Folders = readonly string[] | null;
/** Each name with every text it may hold. A name that is not here may hold anything. */
export type Variables = ReadonlyMap<string, readonly string[]>;

export interface State {
  /** Every folder the shell may stand in. */
  readonly folders: Folders;
  /** Those it stands in where each change of folder does what it says. */
  readonly meant: Folders;
  readonly variables: Variables;
}

/** Beyond this many folders or values nothing is said. */
const MOST = 64;

/** The state of a place no way leads to. */
export const NEVER: State = { folders: [], meant: [], variables: new Map() };
export const nowhere = (state: State): State => ({ ...state, folders: null, meant: null });

const together = <T>(one: readonly T[] | null, other: readonly T[] | null): readonly T[] | null => {
  if (one === null || other === null) return null;
  const all = [...new Set([...one, ...other])];
  return all.length > MOST ? null : all;
};
/** What is known where several ways come together. */
export function joined(...states: readonly State[]): State {
  const reached = states.filter(({ folders }) => folders?.length !== 0);
  const [first = NEVER, ...others] = reached;
  return others.reduce((one, other) => ({
    folders: together(one.folders, other.folders),
    meant: together(one.meant, other.meant),
    variables: new Map([...one.variables].flatMap(([name, values]) => {
      const all = together(values, other.variables.get(name) ?? null);
      return all === null ? [] : [[name, all] as const];
    })),
  }), first);
}

const sameTexts = (one: readonly string[] | null, other: readonly string[] | null): boolean => one === other || (one !== null && other !== null && one.length === other.length && one.every((text) => other.includes(text)));
export const isSame = (one: State, other: State): boolean =>
  sameTexts(one.folders, other.folders) && sameTexts(one.meant, other.meant) && one.variables.size === other.variables.size
  && [...one.variables].every(([name, values]) => sameTexts(values, other.variables.get(name) ?? null));

// ---- folders

const isRooted = (path: string): boolean => path.startsWith("/");
const goesUp = (path: string): boolean => path.split("/").includes("..");
/** A path in a folder, without the parts that say nothing. Its `..` stays: it leads back by where a link leads, and that is not in the text. */
const pathIn = (folder: string, path: string): string => `/${(isRooted(path) ? path : `${folder}/${path}`).split("/").filter((part) => part !== "" && part !== ".").join("/")}`;
/** A rooted path with each `..` taken with the part before it, as a shell keeps its folder. */
function folded(path: string): string {
  const parts: string[] = [];
  for (const part of path.split("/")) {
    if (part === "..") parts.pop();
    else if (part !== "") parts.push(part);
  }
  return `/${parts.join("/")}`;
}

/** Every path a name may stand for, from each of these folders. Null where that is not known. */
export const pathsOf = (folders: Folders, named: string): Folders => (isRooted(named) ? [pathIn("/", named)] : folders?.map((folder) => pathIn(folder, named)) ?? null);

/** Where a change to a folder leads. */
export function gone(state: State, to: string): Pick<State, "folders" | "meant"> {
  const from = (folders: Folders): Folders => (isRooted(to) && folders?.length !== 0 ? ["/"] : folders);
  const [folders, meant] = [from(state.folders), from(state.meant)];
  return {
    // A shell goes up by the name of its folder, or where that fails by the folder itself. After two such ways it may be in any of four.
    folders: folders === null || (goesUp(to) && folders.some(goesUp)) ? null : together(folders.flatMap((folder) => [pathIn(folder, to), folded(pathIn(folder, to))]), []),
    meant: meant?.map((folder) => folded(pathIn(folder, to))) ?? null,
  };
}

// ---- variables

const NAMED = /^\$(?:([A-Za-z_]\w*)|\{([A-Za-z_]\w*)\})$/;
/** What the shell takes as it stands, in quotes or not: it is not parted into words, and is no pattern. */
const ONE_WORD = /^[^\s*?[\]{}~\\]+$/;

/** The parts of a word that the shell fills in by a variable, as they were typed, each with the name. Undefined where it fills in anything else. */
function namesIn({ read: { text, places }, holds }: Word): readonly { readonly name: string; readonly from: number; readonly to: number; readonly home: boolean }[] | undefined {
  const names = [];
  for (const held of holds) {
    const from = places.findIndex((place) => place >= held.from);
    const last = places.findLastIndex((place) => place < held.to);
    const typed = from === -1 ? "" : text.slice(from, last + 1);
    const [, bare, braced] = NAMED.exec(typed) ?? [];
    const name = typed === "~" ? "HOME" : bare ?? braced;
    if (name === undefined) return undefined;
    names.push({ name, from, to: last + 1, home: typed === "~" });
  }
  return names;
}

/** A word as it is given where its variables hold these texts, each name one. The word itself where that is not known. */
function filled(one: Argument, values: ReadonlyMap<string, string>, parts: boolean): Argument {
  if (one.is === "given" || one.why !== "known-only-when-run" || one.word.holds.length === 0) return one;
  const names = namesIn(one.word);
  if (names === undefined) return one;
  const quoted = !parts || /^"[^"]*"$/.test(one.word.text);
  let [value, at] = ["", 0];
  for (const { name, from, to, home } of names) {
    const own = values.get(name);
    if (own === undefined || !(quoted || home || own === "" || ONE_WORD.test(own))) return one;
    value += one.word.read.text.slice(at, from) + own;
    at = to;
  }
  value += one.word.read.text.slice(at);
  // Without quotes a word that comes to nothing is no word.
  return value === "" && !quoted ? one : { is: "given", from: one.from, to: one.to, value, word: one.word };
}

/** The texts a name is given. Null where they are not known. */
export function valuesOf(one: Argument, variables: Variables): readonly string[] | null {
  const given = choices([one], variables).map((values) => filled(one, values, false));
  const texts = given.flatMap((word) => (word.is === "given" ? [word.value] : []));
  return texts.length === given.length ? texts : null;
}

/** Each way the names of some words may hold one text of theirs, all words alike. */
function choices(words: readonly Argument[], variables: Variables): readonly ReadonlyMap<string, string>[] {
  const names = new Set(words.flatMap((one) => {
    const own = one.is === "unread" ? (namesIn(one.word) ?? []).map(({ name }) => name) : [];
    return own.every((name) => variables.has(name)) ? own : [];
  }));
  let ways: readonly ReadonlyMap<string, string>[] = [new Map()];
  for (const name of names) {
    const values = variables.get(name) ?? [];
    if (ways.length * values.length > MOST) return [new Map()];
    ways = ways.flatMap((way) => values.map((value) => new Map([...way, [name, value]])));
  }
  return ways;
}

/** The command with its variables filled in, once for each way they may stand. */
export function filledIn(command: ShellCommand, variables: Variables): readonly ShellCommand[] {
  const { program, prefixes, arguments: given, redirections } = command;
  const words = [...(program === null ? [] : [program]), ...given, ...prefixes.flatMap((prefix) => prefix.arguments), ...redirections.map(({ target }) => target)];
  if (words.every(({ is }) => is === "given")) return [command];
  return choices(words, variables).map((values) => {
    const fill = (one: Argument): Argument => filled(one, values, true);
    return {
      ...command,
      program: program === null ? null : fill(program),
      arguments: given.map(fill),
      prefixes: prefixes.map((prefix) => ({ ...prefix, arguments: prefix.arguments.map(fill) })),
      redirections: redirections.map((one) => (one.does === "here-text" ? one : { ...one, target: fill(one.target) })),
    };
  });
}

/** The names that what stands in a word gives a value, as `${a:=b}` and a sum do. */
export const setInside = (holds: readonly Held[]): readonly string[] => holds.flatMap((held) => {
  const { text } = held.read;
  const inner = setInside(held.holds);
  if (held.by === "${") return [...inner, ...(/^(?:\$\{)?(?:\([^)]*\))?[\^=~]*([A-Za-z_]\w*)(?:\[[^\]]*\])?:{0,2}=/.exec(text)?.slice(1) ?? [])];
  return held.by === "$((" && /=|\+\+|--/.test(text) ? [...inner, ...(text.match(/[A-Za-z_]\w*/g) ?? [])] : inner;
});
