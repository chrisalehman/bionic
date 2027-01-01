// What a command's text says before it runs: its commands, what each is given, and the files they would touch.
import type { Word } from "../../core/command-words.ts";

/** A command as its text was read. */
export interface ParsedCommand {
  readonly commands: readonly ShellCommand[];
  /** The places nothing can be said of. A rule that protects something takes none of them for harmless. */
  readonly unread: readonly Unread[];
}

export interface Unread {
  /** Where it begins and ends in the text. */
  readonly from: number;
  readonly to: number;
  readonly why: "never-closed" | "known-only-when-run" | "not-understood";
}

/** One simple command. */
export interface ShellCommand {
  readonly assignments: readonly Assignment[];
  /** The programs named first that start the next one, in their order. */
  readonly prefixes: readonly PrefixCommand[];
  /** The program that does the work. Null where the command only assigns or redirects. */
  readonly program: Word | null;
  readonly arguments: readonly Word[];
  readonly redirections: readonly Redirection[];
  /** The commands whose output stands in a word of this one. */
  readonly substituted: readonly ParsedCommand[];
  /** What stands between it and the next command, which says whether the next one runs. */
  readonly end: "line" | "and" | "or" | "pipe" | "background";
}

export interface Assignment {
  readonly name: string;
  readonly value: Word;
}

/** A program that starts another in its turn, such as `env`, with its own arguments and without those of the program it starts. */
export interface PrefixCommand {
  readonly program: Word;
  readonly arguments: readonly Word[];
}

export interface Redirection {
  /** The number in front of it. Null where there is none, and the direction says which is meant. */
  readonly descriptor: number | null;
  readonly does: "read" | "write" | "append" | "here-text" | "join-descriptor";
  readonly target: Word;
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
  readonly folder: Word | null;
  /** Null where no command is named, or an alias or a value stands in its place. */
  readonly name: string | null;
  readonly arguments: readonly Word[];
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
