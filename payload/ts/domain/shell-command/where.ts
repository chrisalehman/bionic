// Where each command of a text runs, and what its variables stand for there. The text is followed along every way the shell may take
// through it, for no program and no change of folder is known to succeed. Nothing is asked of the disk.
import type { Compound } from "../../core/command-words.ts";
import { nameOf } from "./command-text.ts";
import { toldApart } from "./options.ts";
import { FRONTS } from "./programs.ts";
import { filledIn, type Folders, gone, isSame, joined, NEVER, nowhere, setInside, type State, type Variables, valuesOf } from "./state.ts";
import type { Argument, CommandsRun, ParsedCommand, PrefixCommand, RunCommand, ShellCommand, Start, Unread, Where } from "./types.ts";

/** What is known after a command that ended well, and after one that did not. */
interface Ending {
  readonly ok: State;
  readonly bad: State;
}
const either = (state: State): Ending => ({ ok: state, bad: state });

/** Compounds in each other beyond this are not followed: what stands there runs in a folder nobody knows. */
const DEEPEST = 200;
/** A loop is followed until another turn changes nothing. For one that stands in this many others that would take too long. */
const DEEPEST_LOOP = 5;

const MOVES: ReadonlySet<string> = new Set(["cd", "chdir", "pushd", "popd"]);
/** The programs that give the names among their words a value, or take it away. */
const SETS: ReadonlySet<string> = new Set(["read", "mapfile", "readarray", "unset", "declare", "typeset", "local", "export", "readonly", "getopts", "let", "vared"]);
/** The programs that run a text in the shell they stand in. */
const IN_THIS_SHELL: ReadonlySet<string> = new Set(["eval", "source", "."]);
/** With one of these in front a command of the shell's own stays one. */
const STAYS_ITS_OWN: ReadonlySet<string> = new Set(["command", "time"]);
/** The options by which a program in front starts the next one in another folder. */
const ELSEWHERE: ReadonlyMap<string, readonly string[]> = new Map([
  ["env", ["-C", "--chdir"]], ["sudo", ["-D", "--chdir", "-R", "--chroot", "-i", "--login"]], ["doas", ["-D", "-R"]], ["pnpm", ["-C", "--dir"]], ["yarn", ["--cwd"]], ["bun", ["--cwd"]], ["uv", ["--directory"]],
]);
/** With one of these in front a program is given other variables than the shell's. */
const OTHER_VARIABLES: ReadonlySet<string> = new Set(["sudo", "doas", "su"]);

/** What a command does of itself: its name and its words, `builtin` taken off. Empty where only the shell knows the name. */
export function doer({ program, arguments: words }: Pick<ShellCommand, "program" | "arguments">): { readonly name: string; readonly words: readonly Argument[] } {
  const name = nameOf(program ?? undefined);
  const [first, ...others] = words;
  return name === "builtin" && first?.is === "given" ? { name: first.value, words: others } : { name, words };
}
export const prefixName = ({ program }: PrefixCommand): string => nameOf(program);

const isCommand = (one: ShellCommand | Unread): one is ShellCommand => one.is === "command";
/** Every command of a text, and those in its words and in the texts it hands on. */
const everyCommand = ({ commands }: ParsedCommand): readonly ShellCommand[] =>
  commands.filter(isCommand).flatMap((one) => [one, ...one.substituted.flatMap(everyCommand), ...(one.runs === null ? [] : everyCommand(one.runs))]);
/** Every place a text holds that cannot be read. */
const everyUnread = ({ commands }: ParsedCommand): readonly Unread[] =>
  commands.flatMap((one) => (one.is === "unread" ? [one] : [...one.substituted.flatMap(everyUnread), ...(one.runs === null ? [] : everyUnread(one.runs))]));

const isInFunction = (inside: Compound | null): boolean => inside !== null && (inside.kind === "function" || isInFunction(inside.inside));
/** The name a word begins with, as `a=b` does. */
const nameIn = (one: Argument): string | undefined => /^(?:-v)?([A-Za-z_]\w*)/.exec(one.word.read.text)?.[1];
/** The words of a command that say which names it gives a value. */
function namesSet(command: ShellCommand): readonly Argument[] {
  const { name, words } = doer(command);
  if (SETS.has(name)) return words;
  const [first, second] = words;
  if (name === "for" || name === "select") return words.slice(0, 1);
  if (name !== "printf" || first === undefined) return [];
  // A first word that the shell fills in from its beginning may turn out to be the option.
  return first.word.read.text === "-v" ? [second ?? first] : /^-v/.test(first.word.read.text) || first.word.read.places[0] === first.word.holds[0]?.from ? [first] : [];
}
/** Whether a command may give a value to a name that the text does not say. */
export const setsUnknown = (command: ShellCommand): boolean => namesSet(command).some(({ is }) => is === "unread");
/** The names a command gives a value, or takes one from, by what it does and by what stands in its words. */
const setByWords = (command: ShellCommand): readonly (string | undefined)[] => [
  ...namesSet(command).map(nameIn),
  ...[...doer(command).words, ...command.assignments.map(({ value }) => value), ...command.redirections.map(({ target }) => target)].flatMap(({ word }) => setInside(word.holds)),
];
/** Those, and the names it assigns. */
export const setBy = (command: ShellCommand): readonly (string | undefined)[] => [...command.assignments.map(({ name }) => name), ...setByWords(command)];

/** What holds for the whole of a text, since it may take effect anywhere in it. */
interface Everywhere {
  /** A function may be called at any place, and there it does what stands in it. */
  readonly moves: boolean;
  readonly sets: boolean;
  /** A relative `cd` looks in other folders first. */
  readonly looksElsewhere: boolean;
}
function everywhere(text: ParsedCommand): Everywhere {
  const all = everyCommand(text);
  const called = all.filter(({ inside }) => isInFunction(inside));
  return {
    moves: called.some((one) => MOVES.has(doer(one).name) || IN_THIS_SHELL.has(doer(one).name)),
    // What parts words stands in `IFS`, and `declare -n` makes one name stand for another.
    sets: called.length > 0 || all.some((one) => setBy(one).includes("IFS") || (/^(?:declare|typeset|local)$/.test(doer(one).name) && doer(one).words.some(({ word }) => /^-[A-Za-z]*n/.test(word.read.text)))),
    looksElsewhere: all.some((one) => setBy(one).includes("CDPATH")),
  };
}

/** What stands side by side in a text: a command, or a compound with all that stands in it. */
type Item = { readonly is: "one"; readonly command: ShellCommand } | { readonly is: "compound"; readonly compound: Compound; readonly commands: ShellCommand[] };
function itemsIn(commands: readonly ShellCommand[], level: Compound | null): readonly Item[] {
  const items: Item[] = [];
  for (const command of commands) {
    let within = command.inside;
    while (within !== level && within !== null && within.inside !== level) within = within.inside;
    const last = items.at(-1);
    if (within === level || within === null) items.push({ is: "one", command });
    else if (last?.is === "compound" && last.compound === within) last.commands.push(command);
    else items.push({ is: "compound", compound: within, commands: [command] });
  }
  return items;
}
const endOf = (item: Item): Compound["end"] => (item.is === "one" ? item.command.end : item.compound.end);

const placeOf = ({ folders, meant }: State): Where => ({ folders: folders?.length === 0 ? null : folders, meant: meant?.length === 1 ? (meant[0] ?? null) : null });
const less = (variables: Variables, names: readonly (string | undefined)[]): Variables => (names.length === 0 ? variables : new Map([...variables].filter(([name]) => !names.includes(name))));

/** All a text runs, each command with where it runs. */
export function commandsRun(text: ParsedCommand, { folder, variables }: Start): CommandsRun {
  const found: RunCommand[] = [];
  const known: Variables = new Map(Object.entries(variables).map(([name, value]) => [name, [value]]));

  /** Follows one text from its beginning to its end. */
  function follow(whole: ParsedCommand, begins: State, here: boolean, rules: Everywhere, deep: number): Ending {
    const bind = (state: State, name: string, values: readonly string[] | null): State =>
      ({ ...state, variables: new Map([...less(state.variables, [name]), ...(values === null || rules.sets ? [] : [[name, values] as const])]) });

    /** Where a change of folder leads, where it does what it says. */
    function moved(name: string, words: readonly Argument[], state: State): State {
      const from = { ...state, variables: less(state.variables, ["PWD", "OLDPWD"]) };
      const first = words.findIndex((one) => !(one.is === "given" && /^-[LPeq@]+$/.test(one.value)));
      const rest = first === -1 ? [] : words.slice(first);
      const [to, ...others] = rest[0]?.is === "given" && rest[0].value === "--" ? rest.slice(1) : rest;
      const home = state.variables.get("HOME");
      if (rules.moves || name === "popd" || others.length > 0) return nowhere(from);
      if (to === undefined) return name === "pushd" || home?.length !== 1 ? nowhere(from) : { ...from, ...gone(state, home[0] ?? "") };
      if (to.is === "unread" || to.value === "" || /^[-+]/.test(to.value) || (rules.looksElsewhere && !/^\.{0,2}\//.test(to.value))) return nowhere(from);
      return { ...from, ...gone(state, to.value) };
    }

    /** The state a program in front starts the next one in, where it is started in this one itself. */
    function startedIn(at: State, prefix: PrefixCommand): State {
      const name = prefixName(prefix);
      const front = FRONTS.get(name);
      const told = front === undefined ? [] : toldApart(prefix.arguments, front).options.filter((option) => ELSEWHERE.get(name)?.includes(option.name));
      const [first] = told;
      if (first === undefined) return at;
      return name === "env" && told.length === 1 && first.value?.is === "given" ? { ...at, ...gone(at, first.value.value) } : nowhere(at);
    }
    /** The state a program runs the text in that one of its options hands it. What stands behind that option is a part of the text. */
    function runIn({ program, arguments: words }: ShellCommand, at: State): State {
      const form = program?.is === "given" ? FRONTS.get(nameOf(program))?.text : undefined;
      const text = form === undefined ? -1 : words.findIndex((one) => one.is === "given" && form.test(one.value));
      return program?.is === "given" && text !== -1 ? startedIn(at, { program, arguments: words.slice(0, text) }) : at;
    }

    /** The variables another shell starts with: of those this one started with, the ones nobody changed. */
    const handedOn = (command: ShellCommand, state: State): Variables =>
      command.prefixes.some((prefix) => OTHER_VARIABLES.has(prefixName(prefix)) || (prefixName(prefix) === "env" && prefix.arguments.some((one) => one.is === "unread" || /^-/.test(one.value)))) || OTHER_VARIABLES.has(doer(command).name)
        ? new Map()
        : less(new Map([...known].filter(([name, values]) => state.variables.get(name)?.join("\n") === values.join("\n"))), setBy(command));

    /** One command with its words filled in, and what it leaves behind. */
    function did(command: ShellCommand, state: State): Ending {
      const { ok, bad } = alone(command, state);
      // Behind `command` one shell runs its own commands, and another looks for a program of that name, which moves nobody.
      return command.prefixes.some((prefix) => prefixName(prefix) === "command") ? { ok: joined(ok, state), bad: joined(bad, state) } : { ok, bad };
    }
    function alone(command: ShellCommand, state: State): Ending {
      const fronts: State[] = [];
      let at = state;
      for (const prefix of command.prefixes) {
        fronts.push(at);
        at = startedIn(at, prefix);
      }
      found.push({ command, where: placeOf(at), fronts: fronts.map(placeOf), here });
      const { name, words } = doer(command);
      const own = command.prefixes.every((prefix) => STAYS_ITS_OWN.has(prefixName(prefix)));
      if (command.runs !== null && !(own && IN_THIS_SHELL.has(name))) {
        const away = name === "ssh";
        const apart = away || name === "su" || (name === "find" && words.some((one) => one.is === "given" && /^-(?:exec|ok)dir$/.test(one.value)));
        follow(command.runs, { ...(apart ? nowhere(at) : runIn(command, at)), variables: away ? new Map() : handedOn(command, state) }, here && !away, everywhere(command.runs), deep + 1);
      }
      if (!own) return either(state);
      if (IN_THIS_SHELL.has(name)) {
        const after = command.runs === null ? either(state) : follow(command.runs, state, here, rules, deep + 1);
        // What was not read may have given any name a value.
        return command.runs === null || everyUnread(command.runs).length > 0 ? either({ ...joined(after.ok, after.bad), variables: new Map() }) : after;
      }
      if (MOVES.has(name)) return { ok: moved(name, words, state), bad: { ...state, meant: [] } };
      if (name === "exit" && command.redirections.length === 0 && words.length < 2 && words.every(({ is }) => is === "given")) return either(NEVER);
      return either(state);
    }

    /** What a command of a text leaves behind, in the shell it stands in. */
    function one(command: ShellCommand, state: State): Ending {
      // What stands in its words runs first, each in a shell of its own.
      for (const inner of command.substituted) follow(inner, state, here, rules, deep + 1);
      const ways = filledIn(command, state.variables).map((filled) => did(filled, state));
      const ending = { ok: joined(...ways.map(({ ok }) => ok)), bad: joined(...ways.map(({ bad }) => bad)) };
      const { name, words } = doer(command);
      const sets = setByWords(command);
      const left = (after: State): State => {
        let next: State = { ...after, variables: setsUnknown(command) ? new Map() : less(after.variables, sets) };
        // Before a program an assignment is only that program's.
        if (command.program === null) for (const { name: set, value, whole: all } of command.assignments) next = bind(next, set, all ? valuesOf(value, next.variables) : null);
        if (name === "for" || name === "select") {
          const [variable, , ...listed] = words;
          const values = listed.map((each) => filledIn({ ...command, program: null, arguments: [each] }, state.variables).map((way) => way.arguments[0]));
          const texts = values.flat().flatMap((each) => (each?.is === "given" ? [each.value] : []));
          if (variable?.is === "given") next = bind(next, variable.value, texts.length > 0 && texts.length === values.flat().length ? [...new Set(texts)] : null);
        }
        return next;
      };
      const [ok, bad] = [left(ending.ok), left(ending.bad)];
      return command.negated ? { ok: bad, bad: ok } : { ok, bad };
    }

    /** A compound, and what it leaves behind. */
    function compound({ compound: { kind }, compound: level, commands }: Extract<Item, { is: "compound" }>, state: State, loops: number, depth: number): Ending {
      if (depth > DEEPEST) {
        for (const command of commands) one(command, { ...nowhere(state), variables: new Map() });
        return either({ ...nowhere(state), variables: new Map() });
      }
      const inside = (from: State, loosely: boolean): { readonly ending: Ending; readonly seen: State } => list(itemsIn(commands, level), from, loosely, loops + (kind === "loop" ? 1 : 0), depth + 1);
      if (kind === "subshell") {
        inside(state, false);
        return either(state);
      }
      if (kind === "group") {
        const { ending } = inside(state, false);
        // The `!` before a group stands at its first command.
        return commands[0]?.negated === true ? either(joined(ending.ok, ending.bad)) : ending;
      }
      if (kind === "function") {
        inside({ ...nowhere(state), variables: new Map() }, false);
        return either(state);
      }
      const before = found.length;
      let from = state;
      for (let turn = 0; ; turn++) {
        found.length = before;
        const after = joined(from, inside(from, kind !== "loop").seen);
        if (kind !== "loop" || isSame(after, from)) return either(after);
        from = turn > 0 || loops >= DEEPEST_LOOP ? { ...nowhere(from), variables: new Map() } : after;
      }
    }

    const item = (each: Item, state: State, loops: number, depth: number): Ending => (each.is === "one" ? one(each.command, state) : compound(each, state, loops, depth));

    /**
     * Commands side by side. Loosely, as in the arms of a branch, one may be left out or come first, so each begins from all that was
     * seen before it.
     */
    function list(items: readonly Item[], begins: State, loosely: boolean, loops: number, depth: number): { readonly ending: Ending; readonly seen: State } {
      let [state, seen, ending]: [State, State, Ending] = [begins, begins, either(begins)];
      for (let at = 0; at < items.length; ) {
        let chain: Ending | undefined;
        let how: Compound["end"] = "line";
        let parts = 0;
        do {
          parts += 1;
          const from = chain === undefined ? state : how === "and" ? chain.ok : chain.bad;
          let stages = 1;
          while (at + stages < items.length && items.slice(at + stages - 1, at + stages).every((each) => endOf(each) === "pipe")) stages += 1;
          const ends = items.slice(at, at + stages).map((each) => item(each, from, loops, depth));
          const last = ends.at(-1) ?? either(from);
          // Of a pipe one shell runs the last command itself, and another runs each in a shell of its own.
          const own = stages === 1 ? last : either(joined(from, last.ok, last.bad));
          chain = chain === undefined ? own : how === "and" ? { ok: own.ok, bad: joined(chain.bad, own.bad) } : { ok: joined(chain.ok, own.ok), bad: own.bad };
          seen = joined(seen, own.ok, own.bad);
          at += stages;
          const ended = items[at - 1];
          how = ended === undefined ? "line" : endOf(ended);
        } while (at < items.length && (how === "and" || how === "or"));
        // Of a list in the background one shell runs all but the last part itself, and another runs the whole in a shell of its own.
        ending = how !== "background" ? chain : either(parts === 1 ? state : joined(state, chain.ok, chain.bad));
        state = loosely ? seen : joined(ending.ok, ending.bad);
      }
      return { ending, seen };
    }

    const commands = whole.commands.filter(isCommand);
    if (deep > DEEPEST) return either(nowhere(begins));
    return list(itemsIn(commands, null), rules.moves ? nowhere(begins) : begins, false, 0, 0).ending;
  }

  const begins: Folders = [folder];
  follow(text, { folders: begins, meant: begins, variables: known }, true, everywhere(text), 0);
  return { commands: found, unread: everyUnread(text) };
}
