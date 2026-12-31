// What a running script holds, and the eight ways a shell function answers. A function's declaration says which way is
// its own, so every caller reads the answer the way the shell did.

/** A name of the environment a locale is read from. */
export type LocaleName = "LC_ALL" | "LC_COLLATE" | "LC_CTYPE" | "LC_TIME" | "LANG";

/** The options whose value a function can feel. Each door sets the ones its script sets. */
export interface Options {
  /** `set -o pipefail`: the status of a pipe is the last part's that failed. */
  readonly pipefail: boolean;
  /** `set -u`: an unset name ends the script. */
  readonly nounset: boolean;
  /** `set -f`: an unquoted value is split, and no file names are put in its place. */
  readonly noglob: boolean;
  /** `shopt -s nocasematch`: `case` and `[[ ]]` ignore case. */
  readonly nocasematch: boolean;
}

/** The signals a script traps, and `EXIT`, the end of the script. */
export type TrapName = "EXIT" | "HUP" | "INT" | "QUIT" | "TERM" | "USR1" | "ALRM";
/** The work of a trap, handed `$?`: for `EXIT`, the status the script is ending with. */
export type TrapWork = (rc: number) => void | Promise<void>;

/** `${BASH_VERSINFO[0]}` and `${BASH_VERSINFO[1]}`. */
export interface BashVersion {
  readonly major: number;
  readonly minor: number;
}

/**
 * The functions now standing in the place of others, by name, each of the type of the one it stands for. The generated
 * state names every function that some script replaces. The replaced one looks here first, so the stand-in is met at any
 * depth, and one set in a subshell is lost at its end.
 */
export type StandIns<Replaced extends object = object> = Readonly<Partial<Replaced>>;

/**
 * What the shell itself holds, before any variable of a script. Everything but the functions is plain data, so a copy
 * is one level deep and the whole can be handed to another process as text. A collection is replaced, never changed in
 * place: a subshell's copy shares it.
 */
export interface Shell {
  /** The exported variables, handed to every program started. */
  env: Readonly<Record<string, string>>;
  /** Locale names the script set for itself and did not export: bash obeys them, the programs it starts do not. */
  ownLocale: Readonly<Partial<Record<LocaleName, string>>>;
  /** The options `set` and `shopt` turned on. They hold for every function called while they are on. */
  options: Readonly<Options>;
  /** The bash that runs this script today: its launcher says which. The answers of 3.2 and of later ones differ in places. */
  bash: BashVersion;
  /** `$IFS`, which an unquoted value is split by. */
  IFS: string;
  /** `$PWD`: the logical folder. The process's own folder is never changed. */
  PWD: string;
  /** `$$`: the main shell's id, the same in a subshell. */
  readonly pid: number;
  /** `$PPID`: the process that started the script. Its launcher says which, since the launcher is this program's own parent. */
  ppid: number;
  /** Whether this is the copy a subshell works in, made inside this process: `exec` and `exit` end that alone. */
  readonly subshell: boolean;
  /** The libraries this script loaded: `declare -F` and `type -t` ask this, since the program holds every one. */
  loaded: ReadonlySet<string>;
  /** The traps now set. A subshell starts with none, as in bash. */
  traps: Readonly<Partial<Record<TrapName, TrapWork>>>;
  /** `f() { …; }` over a function that is there. A state names in its own type those it may hold. */
  standIns: StandIns;
  /** Writes to standard error, at once. */
  err: (text: string) => void;
}

/**
 * Standard output. Only a function that writes as it goes takes a state with a voice. One that returns its text, or
 * prints nothing, takes the state without it, so the compiler refuses a stray write and a call of one that writes.
 */
export interface Voice {
  out: (text: string) => void;
}

/** A status. Its values are written out, `Status<0 | 1 | 75>`; `number` where it is an outside program's own. */
export type Status<Rc extends number = 0 | 1> = Rc;

/** What was printed, every byte of it, the last newline included, and the status beside it. */
export interface Answer<Rc extends number = number> {
  readonly out: string;
  readonly rc: Rc;
}

// The eight shapes. The first argument of 4, 5 and 6 names the shared variables that are the answer, as `Sets<"OBS_ROW" | "OBS_OK">`: the
// caller reads them from the state it passed.

/** 1. Prints, and nothing reads a status. */
export type Prints = string;
/** 2. Prints, and a caller reads the status. */
export type PrintsStatus<Rc extends number = 0 | 1> = Answer<Rc>;
/** 3. Answers by its status alone. */
export type StatusOnly<Rc extends number = 0 | 1> = Status<Rc>;
/** 4. Answers by setting shared variables. */
export type Sets<_Fields extends string> = void;
/** 5. Sets shared variables and gives a status. */
export type SetsStatus<_Fields extends string, Rc extends number = 0 | 1> = Status<Rc>;
/** 6. Prints and sets shared variables; the status is 0 where the shell gave none. */
export type PrintsSets<_Fields extends string, Rc extends number = 0> = Answer<Rc>;
/** 7. Always ends the program: it writes through the voice it is given, then calls `exit`. */
export type Ends = never;
/** 8. Acts, and nothing reads an answer. */
export type Acts = void;

/** Any shape whose function waits where a trap may run. The caller awaits it, and so is one itself. */
export type Later<Shape> = Promise<Shape>;

/** What a function run by the kit may hand back: the kit reads any of the eight shapes. */
export type Said = string | number | Answer | void;

/** One script's own lines. `self` is `$0`. A door that returns nothing ends with 0. */
export type Door<S extends Shell> = (st: S & Voice, self: string, args: readonly string[]) => Said | Promise<Said>;
