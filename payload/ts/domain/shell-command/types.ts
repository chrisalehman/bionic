// What a command's text says before it runs: its commands, what each is given, and the files they would touch.
import type { Compound, End, Place, Word } from "../../core/command-words.ts";

/** A command as its text was read. */
export interface ParsedCommand {
  /**
   * In their order in the text. What cannot be read stands among them as a value of its own, so nobody can ask what the commands do
   * and pass over it. A rule that protects something takes none of it for harmless.
   */
  readonly commands: readonly (ShellCommand | Unread)[];
  /** What stands after a `#`. The shell runs none of it. */
  readonly comments: readonly Place[];
}

/** A place nothing can be said of. Each place is one of the whole text, however deep it stands. */
export interface Unread extends Place {
  readonly is: "unread";
  readonly why: "never-closed" | "known-only-when-run" | "not-understood";
}

/** A word a command is given: what it is, or that only the shell knows it, which fills in a part of it as it runs. */
export type Argument = GivenWord | UnreadWord;
export interface GivenWord extends Place {
  readonly is: "given";
  /** As the command is given it, with no quotes. */
  readonly value: string;
  readonly word: Word;
}
export interface UnreadWord extends Unread {
  /** What of it is known: where each part stands that the shell fills in, and with what. */
  readonly word: Word;
}

/** One simple command. The first line of a loop or a `case` is one too, whose program is `for`, `select` or `case`. */
export interface ShellCommand extends Place {
  readonly is: "command";
  readonly assignments: readonly Assignment[];
  /** The programs named first that start the next one, in their order. */
  readonly prefixes: readonly PrefixCommand[];
  /** The program that does the work. Null where the command only assigns or redirects. */
  readonly program: Argument | null;
  readonly arguments: readonly Argument[];
  readonly redirections: readonly Redirection[];
  /** The commands whose output stands in a word of this one, or in what it reads. */
  readonly substituted: readonly ParsedCommand[];
  /**
   * The commands it starts itself: what a shell, `eval` or `ssh` is handed as text, and what `find` runs. Null where there are none, or they
   * are the lines of a file, whose name then stands among the words.
   */
  readonly runs: ParsedCommand | null;
  /** A `!` turns its exit code round. */
  readonly negated: boolean;
  /** What stands between it and the next command, which says whether the next one runs. */
  readonly end: End;
  /** The innermost group, loop, branch or function it stands in. Null where it stands in none. */
  readonly inside: Compound | null;
}

export interface Assignment {
  readonly name: string;
  readonly value: Argument;
}

/** A program that starts another in its turn, such as `env`, with its own arguments and without those of the program it starts. */
export interface PrefixCommand {
  readonly program: GivenWord;
  readonly arguments: readonly Argument[];
}

export interface Redirection {
  /** The number in front of it. Null where there is none, and the direction says which is meant. */
  readonly descriptor: number | null;
  readonly does: "read" | "write" | "append" | "here-text" | "join-descriptor";
  /** A file, a descriptor, or the text itself. */
  readonly target: Argument;
}

/** What a command would do to one path. */
export interface FileAccess {
  readonly access: "write" | "delete" | "read";
  /** Absolute, and as it was named: where a link leads is not in a command's text. */
  readonly path: string;
  /** It reaches everything under the path. */
  readonly whole: boolean;
}

/** Every path a command would touch, and the places of it whose path is known only when it runs. */
export interface FilesTouched {
  readonly accesses: readonly FileAccess[];
  readonly unread: readonly Unread[];
}

/** A command of git's, apart from the options that stand in front of it. */
export interface GitCommand {
  /** The folder git is told to work in. Null is the folder the command runs in. */
  readonly folder: Argument | null;
  /** Null where no command is named, or an alias or a value stands in its place. */
  readonly name: string | null;
  readonly arguments: readonly Argument[];
}

/** What a push would do at the other end. */
export interface Push {
  /** Null where git's configuration names it. */
  readonly remote: string | null;
  /** Empty where git's configuration says what is pushed. */
  readonly references: readonly PushedReference[];
}

export interface PushedReference {
  readonly kind: "branch" | "tag" | "every-branch" | "every-tag";
  /** As the other end names it. Null where the kind names them all. */
  readonly name: string | null;
  readonly does: "add" | "rewrite" | "delete";
}
