// The programs that start another one, and those that run commands they are handed as text: the one table of them.
import type { Options } from "./options.ts";

/**
 * How a program that is named in front of another is read, up to that other. An option of no list may take the word after it, so
 * what is started is then in doubt.
 */
export interface Front extends Options {
  /** One of these has to come before the program it starts. */
  readonly verbs?: string;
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
  ["xargs", { takes: "-I -n -L -P -s -E -a -d -J -R -S --replace --max-args --max-procs --max-lines --max-chars --arg-file --delimiter --process-slot-var", alone: "-0 -i -e -l -o -p -r -t -x --null --eof --exit --interactive --no-run-if-empty --open-tty --show-limits --verbose" }],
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
  ["python", { takes: "-W -X", alone: "-b -B -d -E -i -I -O -OO -P -q -s -S -u -v -x", verbs: "-m" }],
  ["ruby", { takes: "-I -r -C -E", alone: "-W -d -v -w", verbs: "-S" }],
  ["pipx", { takes: "--python --spec --pip-args --index-url -i", alone: "--no-cache --pypackages --quiet --verbose -q -v", verbs: "run" }],
  ["uvx", { takes: "--from -w --with -p --python --with-editable --with-requirements --env-file --index --default-index -i --index-url -c", alone: "--isolated --no-cache --offline --quiet --verbose -n -q -v" }],
  ["npx", { takes: "-p --package -w --workspace", alone: "-y -q --yes --no --no-install --quiet" }],
  ["pnpx", { takes: "-p --package", alone: "-s --silent" }],
  ["bunx", { takes: "-p --package", alone: "--bun --no-install --silent --verbose" }],
  ["npm", { takes: "-p --package -w --workspace --prefix", alone: "-s -y --silent --yes --no", verbs: "exec x dlx" }],
  ["pnpm", { takes: "--package -C --dir -F --filter --reporter", alone: "-r -s -w --recursive --silent --workspace-root", verbs: "exec dlx" }],
  ["yarn bun", { takes: "-p --package --cwd", alone: "-q -s --bun --quiet --silent --verbose", verbs: "x exec dlx" }],
  ["bundle", { takes: "", alone: "--keep-file-descriptors", verbs: "exec" }],
  ["uv", { takes: "--with -w -p --python --project --directory --extra --group --env-file", alone: "--all-extras --all-groups --frozen --isolated --locked --no-cache --no-dev --no-sync --offline --quiet --verbose -n -q -v", verbs: "run" }],
] satisfies [string, Front][]).flatMap(([names, front]) => names.split(" ").map((name) => [name, front])));

export const SHELLS: ReadonlySet<string> = new Set(["sh", "bash", "zsh", "dash", "ksh", "ash", "mksh", "fish", "csh", "tcsh"]);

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
