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
  /**
   * The program itself, read as one that stands first, where it starts no program by name and is handed a text instead, as `env -S` is.
   * Its words up to the text are here, and what it starts is in `runs`.
   */
  readonly handsOn: PrefixCommand | null;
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
  /** False where it adds to what stands there, or fills one place of an array. */
  readonly whole: boolean;
}

/** A program that starts another in its turn, such as `env`, with its own arguments and without those of the program it starts. */
export interface PrefixCommand {
  readonly program: GivenWord;
  /** The name it is known by: `python` for `python3`, `pnpm` for `pnpm@9`. */
  readonly name: string;
  readonly arguments: readonly Argument[];
  readonly options: readonly ToldOption[];
  /** One of its options is none that is known here. */
  readonly hasUnknown: boolean;
}

/** One option a program is told. */
export interface ToldOption {
  readonly name: string;
  /** Its value, which may stand in the option's own word. Null where it has none. */
  readonly value: Argument | null;
}

export interface Redirection {
  /** The number in front of it. Null where there is none, and the direction says which is meant. */
  readonly descriptor: number | null;
  readonly does: "read" | "write" | "append" | "here-text" | "join-descriptor";
  /** A file, a descriptor, or the text itself. */
  readonly target: Argument;
}

/** Where a command stands as it runs, as far as the text says. Each folder is absolute. */
export interface Where {
  /** The one folder it runs in where every change of folder before it does what it says. Null where the text names no one folder. */
  readonly meant: string | null;
  /**
   * Every folder it may run in, for a change of folder may fail, and where it goes up through a link the shell may take it in two
   * ways. Null where the text does not say.
   */
  readonly folders: readonly string[] | null;
}

/** What is known before the text is read: where the shell stands, and the values of the variables it starts with. */
export interface Start {
  readonly folder: string;
  readonly variables: Readonly<Record<string, string>>;
}

/** One command as it runs. Its words have the values the text gives their variables, so a command of a loop stands here once for each. */
export interface RunCommand {
  readonly command: ShellCommand;
  readonly where: Where;
  /** Where each program in front of it is started, in their order. The shell itself stands where the first one is. */
  readonly fronts: readonly Where[];
  /** False for one that is handed to another machine. */
  readonly here: boolean;
}

/** All a text runs: what a shell is handed in it and what stands in its words too, whatever has to hold for it to run. */
export interface CommandsRun {
  /** What stands in a command's words before the command, and what it starts itself after it. */
  readonly commands: readonly RunCommand[];
  readonly unread: readonly Unread[];
}

/** What a command would do to one path. */
export interface FileAccess {
  readonly access: "write" | "delete" | "read";
  /** Absolute, and as it was named, with its `..`: where a link leads is not in a command's text. */
  readonly path: string;
  /** It reaches what is under the path too. */
  readonly whole: boolean;
}

/**
 * Every path a command would touch, and why it may touch more than these. Where nothing is in doubt these are all, but for the folders
 * `mkdir -p` makes on its way to a path that is named, what git keeps in its own folder, the `nohup.out` that `nohup` writes where it
 * would show its output to a person, and a file that is gone when the command ends.
 */
export interface FilesTouched {
  readonly accesses: readonly FileAccess[];
  readonly doubts: readonly FileDoubt[];
}

export interface FileDoubt extends Place {
  /** What would be done to the path in doubt: one that is only read changes nothing, whichever it is. Null where the doubt is about no path. */
  readonly access: FileAccess["access"] | null;
  readonly why:
    | Unread["why"]
    /** What the program does to files is not known here. */
    | "program-not-known"
    /** Its commands are the lines of a file. */
    | "runs-a-file"
    /** An option or a script of a known program, with which it may write a file or run a program. */
    | "does-more"
    /** A variable is set that says which programs run, or where. */
    | "changes-what-runs"
    /** A relative path, where the text does not say which folder it is in. */
    | "folder-not-known"
    /** A link is made, or something was copied or moved before that may hold one, so a path may lead elsewhere than it does now. */
    | "link-may-stand-there";
}

/** What a command does, where that is more than to read and write. */
export type CommandKind =
  | "test-run"
  /** A shell is given a script whose name only the shell knows, and it may be one of the project's tests. */
  | "perhaps-test-run"
  | "install" | "build" | "browser" | "compile" | "check";

/** One of git's commands, apart from the options that stand in front of it. */
export interface GitCommand extends Place {
  /** Where git works: the folder the command runs in, and from there the one git is told to go to. */
  readonly where: Where;
  /** The text names a repository, by an option or a variable, so that the folder may not say which it is. */
  readonly repositoryNamed: boolean;
  /** Each setting of git's that the command gives it. One can name a program that git then runs. */
  readonly settings: readonly Argument[];
  /** Null where no command is named, or where only the shell knows it. An alias is a name like any other. */
  readonly name: string | null;
  readonly arguments: readonly Argument[];
  /** `xargs` gives it words that are not in the text. */
  readonly givenMore: boolean;
}

/** What a push would do at the other end. */
export interface Push {
  /** Null where git's settings name it, or where only the shell knows it. */
  readonly remote: string | null;
  readonly references: readonly PushedReference[];
  /** It may send more than is named here: a word is known only as it runs, an option is not known, or nested repositories are pushed too. */
  readonly more: boolean;
  /** It only shows what it would do. */
  readonly dryRun: boolean;
}

export interface PushedReference {
  /** `named`: whether it is a branch or a tag is not in the words. `configured`: git's settings say which are pushed. */
  readonly kind: "named" | "branch" | "tag" | "every-branch" | "every-tag" | "configured";
  /** What is sent. Null where nothing is, or where the kind says it all. */
  readonly from: string | null;
  /** As the other end names it. Null where the kind says it all. */
  readonly name: string | null;
  readonly does: "add" | "rewrite" | "delete";
}

/** One commit, and what was put into it in the same text before. */
export interface Commit {
  readonly git: GitCommand;
  readonly stages: readonly Staging[];
}

/** One thing that puts changes into the next commit: `git add`, or what a commit takes in by itself. */
export interface Staging {
  /** Where git works. */
  readonly where: Where;
  /** Every tracked file that was changed, or what these words of `git add` name. */
  readonly takes: "tracked" | readonly Argument[];
}
