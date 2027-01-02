// The guardrail on a shell command beside the released shell's, each asked whole: what is let through, what is asked about, and which rules
// refuse, in which order. Where the two differ is known. None is made to agree: each difference is told by the cause that makes it, and how
// many commands show that cause is counted here, so that one more or one fewer is a failure.
import "../preload.ts";
import { expect, test } from "bun:test";
import { compared, type Compared, type Typed } from "./shell-command.ts";

const MAIN = [
  // what only reads, and what writes in the project
  "ls -la", "cat .bionic/config.yaml", "echo one > a.txt", "git status", "git log -1 && git diff", "sed -i s/a/b/ a.txt", "rmdir build", "mkdir -p a && cd a && touch b",
  // the folder that holds the run's state, and the memory of Claude Code
  "echo x > @C/projects/-work/memory/a.md", "cat @C/projects/-work/memory/a.md", "rm @C/projects/-work/memory/a.md", "cp a @C/projects/-work/memory/", "rmdir .git", "mv .git @O/a", "cat .git/HEAD",
  // what the principal is asked about
  "git push origin trunk", "gh pr merge 5 --merge --match-head-commit 1234567890abcdef1234567890abcdef12345678", "gh pr create --fill", "npm publish", "gh release create v1", "git push origin v1", "echo x >> .bionic/config.yaml", "rmdir .bionic", "$RUN gh pr merge 7", "bash -c 'gh pr merge 5 --match-head-commit 1234567890abcdef1234567890abcdef12345678'",
  "python3 -W error -Imtwine upload d", "pipx run twine==6.0.1 upload d", "uvx twine==6 upload d", "npx -c 'npm publish'", "twine --config-file x check d", "cat .bionic/$f",
  // a push
  "git push", "git push origin work", "git push origin work:main", "git push --force origin work", "git push origin +work", "git push origin $B", "git -C .worktrees/w1 push origin wt/w1", "git -C @O push", "git -C gone push origin work", "git --git-dir=@O/.git push origin work", "git --git-dir=.git push origin work", "git push --force origin main",
  // a database
  "psql -c 'SELECT 1'", "psql -c 'DROP TABLE ducks'", "sqlite3 a 'DELETE FROM ducks'", "echo 'DROP TABLE ducks' > a.sql",
  // a commit
  "git commit -m x", "git add -A && git commit -m x", "git commit -am 'DROP TABLE ducks'", "git -C .worktrees/w1 commit -m x", "cd .worktrees/w1 && git commit -m x", "git -C @O commit -m x", "cd @O && git commit -m x", "cd \"$D\" && git commit -m x", "git --git-dir=@O/.git commit -m x", "GIT_DIR=@O/.git git commit -m x", "git commit -m x && git -C @O commit -m x", "git merge other", "git commit --amend --no-edit", "git commit -m 'git push origin main'",
  // what is heavy
  "npm test", "npm test &", "tests/run.sh", "tests/run.sh --only a.test.sh", "bash tests/a.test.sh", "npm run build", "npm install", "git clone https://host.invalid/a a", "npx playwright test", "tsc --noEmit",
  // the stash
  "git stash list", "git stash",
  // of several
  "psql -c 'DROP TABLE ducks'; git push --force origin main", "git push origin trunk; psql -c 'DROP TABLE ducks'", "git push origin work && git push origin trunk", "git commit -m x && git push origin work", "echo x > @C/projects/-work/memory/a.md; git push --force origin work",
] as const;
const UNLIMITED = ["ls", "npm test", "npm run build", "npm install", "bash tests/a.test.sh", "tests/run.sh --only a.test.sh", "npx playwright test", "tsc --noEmit", "git commit -m x; npm test", "nohup npm run build &"] as const;
const WRITER = [
  "ls", "echo x > .worktrees/w1/a", "git -C .worktrees/w1 commit -m x", "cd .worktrees/w1 && git add a.ts && git commit -m x", "git commit -m x", "git -C @O commit -m x", "git push origin wt/w1", "git -C .worktrees/w1 push origin wt/w1", "git push origin trunk", "gh pr merge 5 --match-head-commit 1234567890abcdef1234567890abcdef12345678", "gh pr create --fill",
  "git stash list", "git -C .worktrees/w1 stash", "git update-ref -d refs/stash", "git reflog", "git reflog expire --all",
  "npm test", "npm test &", "nohup npm test", "tests/run.sh", "tests/run.sh --only a.test.sh", "tests/run.sh --list", "bash tests/a.test.sh", "cd .worktrees/w1 && bash tests/a.test.sh", "npm run build", "npm run build &", "npm install", "git clone https://host.invalid/a a", "tests/run.sh --only a.test.sh &", "bash tests/*.test.sh", "bash /elsewhere/a.test.sh", "cd @O && tests/run.sh", "cd @O && tests/run.sh --only a.test.sh",
  "echo x > @C/projects/-work/memory/a.md", "psql -c 'DROP TABLE ducks'", "echo x >> .bionic/config.yaml", "git stash; npm test &", "git push --force origin work; git stash",
] as const;
const READER = ["ls", "git commit -m x", "git -C .worktrees/w1 commit -m x", "git -C @O commit -m x", "git merge other", "git stash list", "npm test", "bash tests/a.test.sh", "git commit -m x; git stash"] as const;
const INPUTS: readonly Typed[] = [
  ...MAIN.map((command) => ({ command })), ...UNLIMITED.map((command) => ({ command, unlimited: true }) as const), ...WRITER.map((command) => ({ command, by: "writer" }) as const), ...READER.map((command) => ({ command, by: "reader" }) as const),
];

/** Each cause: the commands it is in, the parts of the two answers it may change, and on how many commands it does. */
const CAUSES: readonly { readonly why: string; readonly of: RegExp; readonly changes: readonly string[]; readonly on: number }[] = [
  { why: "a push from a folder that is not there is refused, as git would refuse it, and nobody is asked", of: /^git -C gone push/, changes: ["asks", "push-runs-on-its-own-branch"], on: 1 },
  { why: "a push in a repository that an option names is asked about, since which branches that one has is not looked up", of: /^git --git-dir=\.git push/, changes: ["asks"], on: 1 },
  { why: "of a push that is forced, and to a protected branch, both are told", of: /push --force origin main/, changes: ["no-forced-push"], on: 2 },
  { why: "a test run in the background is refused on the main thread as well, for it is evidence of nothing", of: /^npm test &/, changes: ["heavy-command-runs-in-the-foreground"], on: 1 },
  { why: "the folder that git is told to go to is read, so a commit in another repository is none of this project's", of: /^git -C @O commit/, changes: ["no-commit-by-read-only-agent"], on: 1 },
  { why: "a registry's program is not found behind a package runner that is given its version, or behind some of the runner's own words", of: /^(?:python3 -W error -Imtwine|pipx run twine==|uvx twine==|npx -c )/, changes: ["asks"], on: 4 },
  { why: "a pattern that only test files match is not read as test files", of: /^bash tests\/\*/, changes: ["test-file-runs-through-the-runner"], on: 1 },
  { why: "a project's whole run is not seen where its runner takes no single file", of: /^cd @O && tests\/run/, changes: ["no-full-test-run-by-an-agent"], on: 2 },
  { why: "a file of bionic's folder whose name is not read may be the configuration, though the command only reads it", of: /^cat \.bionic\/\$f/, changes: ["command-is-read-whole-to-be-asked"], on: 1 },
  { why: "the value of an option of twine that is not known is read as its subcommand", of: /^twine --config-file/, changes: ["asks"], on: 1 },
  { why: "a test file outside the project is sent to the project's runner", of: /^bash \/elsewhere\//, changes: ["test-file-runs-through-the-runner"], on: 1 },
];
const without = (answer: string, names: readonly string[]): string => answer.split(", ").filter((one) => one !== "none" && !names.includes(one)).join(", ");
const shown = ({ typed: { by, unlimited, command }, shell, own }: Compared): string => `${by ?? "main"}${unlimited === true ? " (no limit)" : ""}: ${command}\n    shell: ${shell}\n    own:   ${own}`;

test("the two guardrails answer alike, but for the causes that are known", async () => {
  const all = await compared(INPUTS, 4);
  expect(all.length).toBe(INPUTS.length);
  expect(new Set(all.map(({ shell }) => shell)).size).toBeGreaterThan(12);
  const counted = new Map(CAUSES.map(({ why }) => [why, 0]));
  const unexplained = all.filter(({ shell, own }) => shell !== own).flatMap((one) => {
    const causes = CAUSES.filter(({ of }) => of.test(one.typed.command));
    const names = causes.flatMap(({ changes }) => changes);
    for (const { why } of causes) counted.set(why, (counted.get(why) ?? 0) + 1);
    return without(one.shell, names) === without(one.own, names) ? [] : [shown(one)];
  });
  expect(unexplained.join("\n")).toBe("");
  expect(Object.fromEntries(counted)).toEqual(Object.fromEntries(CAUSES.map(({ why, on }) => [why, on])));
}, 360_000);
