// The programs that start another one, and those that run commands they are handed as text: the one table of them.
import type { Options } from "./options.ts";

/**
 * How a program that is named in front of another is read, up to that other. An option of no list may take the word after it, so
 * what is started is then in doubt.
 */
export interface Front extends Options {
  /** One of these has to come before the program it starts. Where that is an option that takes a value, its value is the program. */
  readonly subcommands?: string;
  /**
   * It starts a program of a package by its name. A version may stand behind that, so a `name==6` is no assignment, and a word with a
   * blank in it is no name: that is a text the program itself is handed.
   */
  readonly ofPackages?: true;
  /** Its option that hands it a text in the program's place. What stands of the text in the option's own word comes after this. */
  readonly text?: RegExp;
  /** That text is one word. Else the words behind it are added to it. */
  readonly oneText?: true;
  /** What else stands before the program: how long it may run, the file of a lock, or the one that is written with all that is shown. */
  readonly first?: "duration" | "lock" | "record";
  /** One kind of it takes an option for its own wherever that stands. */
  readonly anyOrder?: true;
}

const LOCKS = { first: "lock" } as const;
const PACKAGES = { ofPackages: true } as const;
/** What such a runner takes behind the name of a program: the version that is asked for. */
export const VERSION = /(?<=.)(?:(?:==|[<>~![])[^]*|@[^@]*)$/;

/** With these npm is handed a text. Behind one that has none in its own word the text stands in the program's place. */
const CALL = { attached: "-c --call" } as const;
const YARN = { takes: "-p --package --cwd", alone: "-q -s --bun --quiet --silent --verbose" } as const;

/** By name; names side by side are read alike. A runner of packages is one too: what it starts is the program that does the work. */
export const FRONTS: ReadonlyMap<string, Front> = new Map<string, Front>(([
  ["command", { takes: "", alone: "-p -v -V" }],
  ["exec", { takes: "-a", alone: "-c -l" }],
  ["nohup", { takes: "", alone: "" }],
  ["setsid", { takes: "", alone: "-c -f -w --ctty --fork --wait" }],
  ["time", { takes: "-f -o --format --output", alone: "-p -l -a -h -v --append --portability --verbose" }],
  ["nice", { takes: "-n --adjustment", alone: "" }],
  ["sudo", { takes: "-u -g -p -U -C -r -t -h -D -R -T --user --group --prompt --other-user --close-from --role --type --host --chdir --chroot --command-timeout", alone: "-A -b -B -E -e -H -i -K -k -l -n -N -P -S -s -V -v --askpass --background --bell --preserve-env --edit --set-home --login --remove-timestamp --reset-timestamp --list --non-interactive --no-update --preserve-groups --stdin --shell --validate" }],
  ["doas", { takes: "-u -g -p -U -C -r -t -h -D -R", alone: "-L -n -s" }],
  ["xargs", { takes: "-I -n -L -P -s -E -a -d -J -R -S --max-args --max-procs --max-chars --arg-file --delimiter --process-slot-var", alone: "-0 -o -p -r -t -x --null --exit --interactive --no-run-if-empty --open-tty --show-limits --verbose", attached: "-e -i -l --eof --max-lines --replace" }],
  ["timeout gtimeout", { takes: "-s -k --signal --kill-after", alone: "-f -p -v --foreground --preserve-status --verbose", first: "duration" }],
  ["env", { takes: "-u -P -C -L -U -a --chdir --unset --argv0", alone: "-i -0 -v - --ignore-environment --null --debug --block-signal --default-signal --ignore-signal --list-signal-handling", text: /^(?:-[iv0]*S|--split-string=?)/ }],
  ["lockf", { takes: "-t", alone: "-k -n -s -w -p", ...LOCKS }],
  ["flock", { takes: "-w -E --wait --timeout --conflict-exit-code", alone: "-e -F -n -o -s -u -v -x --close --exclusive --nb --no-fork --nonblock --shared --unlock --verbose", text: /^(?:-c|--command)$/, oneText: true, ...LOCKS }],
  // How often it writes stands in a word behind `-t` in one kind of it, and in another a file's name may stand in the word of `-t` itself.
  ["script", {
    takes: "-B -E -I -m -o -O -T --echo --log-in --log-io --log-out --log-timing --logging-format --output-limit",
    alone: "-a -d -e -f -F -k -p -q -r --append --flush --force --quiet --return",
    text: /^(?:-[adefFkpqr]*c|--command(?:=|$))/, oneText: true, first: "record", anyOrder: true,
  }],
  ["busybox", { takes: "", alone: "" }],
  ["python", { ...PACKAGES, takes: "-m -W -X", alone: "-b -B -d -E -i -I -O -OO -P -q -s -S -u -v -x", subcommands: "-m" }],
  ["ruby", { ...PACKAGES, takes: "-I -r -C -E", alone: "-S -W -d -v -w", subcommands: "-S" }],
  ["pipx", { ...PACKAGES, takes: "--python --spec --pip-args --index-url -i", alone: "--no-cache --pypackages --quiet --verbose -q -v", subcommands: "run" }],
  ["uvx", { ...PACKAGES, takes: "--from -w --with -p --python --with-editable --with-requirements --env-file --index --default-index -i --index-url -c", alone: "--isolated --no-cache --offline --quiet --verbose -n -q -v" }],
  ["npx", { ...PACKAGES, ...CALL, takes: "-p --package -w --workspace", alone: "-y -q --yes --no --no-install --quiet" }],
  ["pnpx", { ...PACKAGES, takes: "-p --package", alone: "-c -s --shell-mode --silent" }],
  ["bunx", { ...PACKAGES, takes: "-p --package", alone: "--bun --no-install --silent --verbose" }],
  ["npm", { ...PACKAGES, ...CALL, takes: "-p --package -w --workspace --prefix", alone: "-s -y --silent --yes --no", subcommands: "exec x dlx" }],
  ["pnpm", { ...PACKAGES, takes: "--package -C --dir -F --filter --reporter", alone: "-c -r -s -w --recursive --shell-mode --silent --workspace-root", subcommands: "exec dlx" }],
  ["yarn", { ...PACKAGES, ...YARN, subcommands: "exec dlx" }],
  ["bun", { ...PACKAGES, ...YARN, subcommands: "x exec dlx" }],
  ["bundle", { ...PACKAGES, takes: "", alone: "--keep-file-descriptors", subcommands: "exec" }],
  ["uv", { ...PACKAGES, takes: "--with -w -p --python --project --directory --extra --group --env-file", alone: "--all-extras --all-groups --frozen --isolated --locked --no-cache --no-dev --no-sync --offline --quiet --verbose -n -q -v", subcommands: "run" }],
] satisfies [string, Front][]).flatMap(([names, front]) => names.split(" ").map((name) => [name, front])));

/** How a shell reads its own words. A letter behind a `+` is another option than the same one behind a `-`. */
export interface ShellOptions extends Options {
  /** Those with which it runs a text: the option's own value where it takes one, else the first word behind them all. */
  readonly text: string;
  /** Those with which it runs a text of theirs first, and then what it would run without them. */
  readonly before?: string;
  /** Those with which it reads its input, whatever stands behind them. */
  readonly input: string;
  /** Those that only make it tell of itself. */
  readonly asks: string;
  /** Behind one of these no option is read, as behind a `--`. */
  readonly ends?: string;
  /** Each of its settings is an option by its whole name too, as in `--no-rcs`. */
  readonly byName?: true;
  /** Where it finds no script of the name it is given, it runs that name as a text. */
  readonly orText?: true;
}

const BASH_NAMES = "--debug --debugger --dump-po-strings --dump-strings --login --noediting --noprofile --norc --posix --pretty-print --protected --restricted --verbose --wordexp";

/** The shells by name, those side by side read alike. An option of no list is one the shell refuses, or one that nobody here knows. */
export const SHELL_OPTIONS: ReadonlyMap<string, ShellOptions> = new Map<string, ShellOptions>(([
  // This one takes its long options behind one `-` too. A `sh` is this one or the next, which refuses what it does not know.
  ["bash sh", {
    takes: "--rcfile --init-file -rcfile -init-file", next: "-o -O",
    alone: `-a -b -c -e -f -h -i -k -l -m -n -p -r -s -t -u -v -x -B -C -D -E -H -I -P -T ${BASH_NAMES} ${BASH_NAMES.replaceAll("--", "-")}`,
    text: "-c +c", input: "-s +s", asks: "--version --help -version -help",
  }],
  ["dash ash", { takes: "", next: "-o", alone: "-a -b -c -e -f -h -i -l -m -n -p -s -u -v -x -C -E -I -V", text: "-c +c", input: "-s", asks: "--version --help" }],
  ["zsh", {
    takes: "-o --emulate",
    alone: "-a -b -c -d -e -f -g -h -i -k -l -m -n -p -r -s -t -u -v -w -x -y -B -C -D -E -F -G -H -I -J -K -L -M -N -O -P -Q -R -S -T -U -V -W -X -Y -Z -0 -1 -2 -3 -4 -5 -6 -7 -8 -9",
    text: "-c +c", input: "-s", asks: "--version --help", ends: "-b", byName: true,
  }],
  ["ksh mksh", { takes: "-o -R -T", alone: "-a -b -c -e -f -h -i -k -l -m -n -p -r -s -t -u -v -x -B -C -D -E -G -H -U -X", text: "-c", input: "-s", asks: "--version --help", byName: true, orText: true }],
  ["fish", {
    takes: "-c -C -d -D -f -o -p --command --init-command --debug --debug-stack-frames --features --debug-output --profile --profile-startup",
    alone: "-i -l -n -N -P --interactive --login --no-execute --no-config --private --print-debug-categories --print-rusage-self",
    text: "-c --command", before: "-C --init-command", input: "", asks: "-v -h --version --help",
  }],
  // With `-i` and `-t` these two read no script either.
  ["csh tcsh", { takes: "", alone: "-b -c -d -e -f -i -l -m -n -q -s -t -v -x -F -V -X", text: "-c", input: "-i -s -t", asks: "--version --help", ends: "-b" }],
] satisfies [string, ShellOptions][]).flatMap(([names, shell]) => names.split(" ").map((name) => [name, shell])));

export const SHELLS: ReadonlySet<string> = new Set(SHELL_OPTIONS.keys());

/** The programs that run a text, or the lines of a file, in the shell they stand in. */
export const IN_THIS_SHELL: ReadonlySet<string> = new Set(["eval", "source", "."]);

/** The options of `ssh` that take a value: the first word after them all is the machine. */
export const SSH_TAKES = "-o -p -i -l -F -L -R -D -b -c -e -m -O -Q -S -W -w -J -E -B -I";

/** The programs that run the lines they are given to read, each where its words, with a blank before each, are of this form. */
export const FEEDS: ReadonlyMap<string, RegExp> = new Map([
  ["at", /^( [^ -][^ ]*| -[^ cdflr]*)*$/],
  ["batch", /^( [^ -][^ ]*| -[^ cdflr]*)*$/],
  ["su", /^( -[flm]*)*( [^ -][^ ]*)?$/],
  // With a program to start these two are no programs of their own.
  ["sudo", /^/],
  ["script", /^/],
  ["crontab", /^( -)?$/],
  ["make", / (-f ?|--file[= ]|--makefile[= ])(-|\/dev\/stdin)( |$)/],
]);

/** The shell's own words, which a file system that does not tell capitals apart never finds. */
export const AS_TYPED: ReadonlySet<string> = new Set([
  "cd", "pushd", "popd", "wait", "exit", "return", "exec", "eval", "source", "if", "then", "else", "elif", "fi", "case", "esac", "for", "select", "while", "until", "do", "done", "in", "function",
]);
