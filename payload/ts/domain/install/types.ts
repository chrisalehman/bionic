// What the machine has and what bionic needs of it. It is decided with no run open.

/**
 * The places between two marks in the two text files of the principal's that setup changes: the one their shell reads as it starts, and
 * the `CLAUDE.md` of Claude's home. The shell's file may hold the export of an earlier version too, between marks of its own.
 */
export type ChangedFile = "shell-start" | "instructions" | "earlier-export";

/** The kinds of folder bionic made that go with it, each by its owner's name. */
export type OwnFolder = "protected-store" | "state-folder" | "home-store" | "worktrees" | "agent-scratch";

/** One change of the machine, whole: it is shown to the principal before they say yes, and carried out as it was shown. */
export type SetupChange =
  /** A program that is to be started, by its words. bionic starts none of these: it gives the command, which is judged as it is typed. */
  | { readonly changes: "program"; readonly words: readonly string[] }
  /** One member of Claude Code's own settings, by its path. Null takes it out. */
  | { readonly changes: "claude-setting"; readonly member: readonly string[]; readonly to: string | boolean | null }
  /** The lines between the marks. Null takes them out, and the marks with them. `takes` is what goes then, where it is not as bionic writes it. */
  | { readonly changes: "marked-text"; readonly file: ChangedFile; readonly to: string | null; readonly takes?: string }
  /** Puts a plugin back on Claude Code's list of those installed, from a copy that is on the disk. */
  | { readonly changes: "plugin-list"; readonly plugin: string; readonly copy: string }
  /** Puts bionic's layout of the status line in its place, over one that is there. */
  | { readonly changes: "status-line-layout"; readonly path: string; readonly over: boolean }
  /** Says where the topic of the notifications is read, and sends one test notification. */
  | { readonly changes: "notifications"; readonly topicFile: string; readonly topicName: string; readonly titlePrefix: string }
  | { readonly changes: "folder-goes"; readonly path: string }
  /** A folder bionic made. `runs` are those whose records go with it and that are open, or that nobody could read. */
  | { readonly changes: "own-folder-goes"; readonly folder: OwnFolder; readonly path: string; readonly runs: readonly string[] };

/** What keeps setup from doing a thing, each by the name of the rule that refuses it and gives the particulars. */
export type Hindrance =
  | "changed-file-is-text"
  | "marks-pair-up"
  | "read-only-file-stays"
  | "changed-function-stays"
  | "shell-start-file-is-known"
  | "claude-settings-can-be-read"
  | "plugin-list-can-be-read"
  | "missing-plugin-comes-back-with-bionic"
  | "copies-of-others-are-not-chosen-between"
  | "notifications-have-a-topic";

/** One thing setup can do on this machine. */
export type SetupOffer = {
  readonly item: string;
  /** Bionic does not work without a core one, and a basic one is set up unless it is refused. The others are asked for. */
  readonly class: "core" | "basic" | "when-needed" | "extra";
} & (
  | { readonly state: "done" }
  /** What it would change, for the principal to read before they say yes. Where it is not known whether the thing is there already, it is offered too. */
  | { readonly state: "to-do" | "not-known"; readonly changes: readonly SetupChange[] }
  /** It is not offered: what stands in its way is the principal's to settle first. */
  | { readonly state: "stopped"; readonly by: Hindrance }
);

/** What keeps the removal from taking a thing off, each by the name of the rule that refuses it. */
export type RemovalHindrance =
  | Extract<Hindrance, "changed-file-is-text" | "marks-pair-up" | "read-only-file-stays" | "changed-function-stays" | "shell-start-file-is-known" | "claude-settings-can-be-read">
  | "earlier-export-goes-alone" | "only-own-folders-go";

/** One thing that could be taken off this machine with bionic. */
export type RemovalOffer = { readonly item: string } & (
  | { readonly state: "not-there" | "not-known" }
  | { readonly state: "to-do"; readonly changes: readonly SetupChange[] }
  /** What stands in its way is the principal's to settle first. */
  | { readonly state: "stopped"; readonly by: RemovalHindrance }
  | { readonly state: "stays"; readonly because: "shared-with-other-programs" | "goes-with-bionic" | "of-another-catalog" | "holds-something" }
  /** The principal takes it off themselves, if they want to. */
  | { readonly state: "by-hand"; readonly because: "not-known-to-be-ours" | "in-a-shared-store"; readonly with: readonly SetupChange[] }
);

/** A file in which the marks stand, in its parts. */
export interface TextWithOurs {
  readonly found: "one";
  readonly before: string;
  readonly ours: string;
  readonly after: string;
}
/** A text file of the principal's in which the lines between two marks are bionic's. Everything else in it is theirs and stays as it is. */
export type MarkedText =
  | { readonly found: "none"; readonly text: string }
  | TextWithOurs
  /** A mark with no other, or more than one pair: what is bionic's cannot be told, so nothing is changed. */
  | { readonly found: "not-clear"; readonly line: number };

/** A program bionic cannot do without, and the version that is there. */
export interface NeededVersion {
  readonly program: "Bun" | "Claude Code" | "git";
  readonly needed: string;
  /** Null where it is not known. */
  readonly found: string | null;
  readonly enough: boolean | "not-known";
}

/** One line of the health report. What a rule said of it is a parameter, so that the line holds no words of its own. */
export type DoctorLine<Says> = {
  /** An item of setup, a program, a plugin by its id, or a part of bionic's own. */
  readonly about: string;
} & (
  | { readonly state: "good" }
  /** Only a broken one asks for something to be done. What is noted is as the principal may want it. */
  | { readonly state: "noted" | "not-known" | "broken"; readonly said: Says }
);
export type DoctorReport<Says> = readonly DoctorLine<Says>[];
