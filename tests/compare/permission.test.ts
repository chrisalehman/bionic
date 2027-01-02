// The answer to a permission request: what the rules say beside what the shell says, on the requests the shell's own tests make and on
// more that are put together here. Each is asked by all four there are: the session that directs the run, one that directs none, an agent
// with a worktree and one without. The two differ in places that are known. None is made to agree: each difference is told by the cause
// that makes it, and how many requests show that cause is counted here, so that one more or one fewer is a failure.
import "../preload.ts";
import { expect, test } from "bun:test";
import type { Requested } from "../../payload/ts/core/calls.ts";
import type { Word } from "../../payload/ts/core/command-words.ts";
import { actionsNamed, actionsOf } from "../../payload/ts/domain/permissions/actions.ts";
import { type Asker, grantOf, type GrantPlaces, requestedFiles } from "../../payload/ts/domain/permissions/grants.ts";
import {
  type Asking, eachFileLiesInTheGrant, noGrantForBionicsOwnFiles, noGrantForPlaceNotFound, noGrantForSharedFolders, noGrantForWhatIsNotKnown, permissionRequestIsAnsweredBy, reservedActionIsNotGranted,
} from "../../payload/ts/domain/permissions/requests.ts";
import { readCommand } from "../../payload/ts/domain/shell-command/command-text.ts";
import { filesTouched } from "../../payload/ts/domain/shell-command/files-touched.ts";
import type { CommandsRun } from "../../payload/ts/domain/shell-command/types.ts";
import { commandsRun } from "../../payload/ts/domain/shell-command/where.ts";
import { fileAt, FINAL_BUILD } from "../../tools/ts/recorded.ts";
import { some } from "../support/seeded.ts";
import { comparison, shellAnswers } from "./tool.ts";

// ---- the places

const [PROJECT, AT_HOME, SCRATCH, FAR] = ["/p", "/h", "/s", "/far"];
const TREE = `${PROJECT}/.worktrees/24-01-T1`;
const RECORD = `${PROJECT}/.bionic/docs/record/wave-01`;
const PLAN = `${PROJECT}/.bionic/docs/plans/wave-01.plan.md`;
const REPORT = `${RECORD}/T1.md`;
const CHECKOUT = `${PROJECT}/.worktrees/24-01`;
const PLACES: GrantPlaces = { scratch: [SCRATCH], record: RECORD, run: [CHECKOUT, TREE, PLAN] };
const ASKERS = { lead: { is: "orchestrator" }, unbound: { is: "session" }, writer: { is: "writing-agent", worktree: TREE }, reader: { is: "read-only-agent", report: REPORT } } as const satisfies Readonly<Record<string, Asker>>;
const CLASSES = ["lead", "unbound", "writer", "reader"] as const;

// ---- the requests

/** What a collected text opens on, where it is a command and no sentence. */
const COMMAND = /^(?:\w+=\S* )*\W*(?:[\w./]*\/)?(?:aws|az|bash|brew|bun|cargo|cat|cd|chmod|chown|cp|curl|docker|echo|env|find|gcloud|gh|git|grep|head|helm|install|jq|kubectl|ln|ls|make|mkdir|mv|node|npm|npx|op|pnpm|printf|psql|python3?|rm|rmdir|rsync|scp|sed|security|sh|ssh|stripe|sudo|tail|tar|tee|terraform|test|touch|tr|unlink|wc|xargs|yarn)\b/;
/** The place a folder of the shell's tests stands for, by the name its variable has there. */
const placeOf = (name: string): string =>
  (/^(?:TREE|T\d+|A\d+\w*T|A2BT4)$/.test(name) ? TREE : /^(?:P|A\d+\w*P)$/.test(name) ? PROJECT : /^REC/.test(name) ? RECORD : /^REPORT/.test(name) ? REPORT : /^(?:S|A6S)$/.test(name) ? SCRATCH : `${FAR}/${name.toLowerCase()}`);
/** Every command the tests of this answer hand to something. */
function collected(): readonly string[] {
  const textOf = ({ read: { text, places }, holds }: Word): string | undefined => {
    let [out, at] = ["", 0];
    for (const held of holds) {
      const from = places.findIndex((place) => place >= held.from);
      const to = places.findLastIndex((place) => place < held.to) + 1;
      const name = /^\$\{?([A-Za-z_]\w*)\}?$/.exec(text.slice(from, to))?.[1];
      if (name === undefined) return undefined;
      out += text.slice(at, from) + placeOf(name);
      at = to;
    }
    return out + text.slice(at);
  };
  return ["permission-answer", "permission-effects", "grant", "lift"].flatMap((name) =>
    commandsRun(readCommand({ raw: fileAt(FINAL_BUILD, `tests/${name}.test.sh`) }), { folder: "/w", variables: {} }).commands.flatMap(({ command }) =>
      [...command.arguments.map(({ word }) => word), ...command.assignments.map(({ value }) => value.word)].flatMap((word) => {
        const text = textOf(word) ?? "";
        // A table of cases has one in each line, before its first column.
        return text.split("\n").map((line) => (line.includes("|") && !line.includes(" | ") ? line.replace(/^Bash\|/, "").replace(/\|.*$/, "") : line)).filter((line) => /\s/.test(line) && line.length <= 600 && COMMAND.test(line));
      })));
}

const AT = [`${TREE}/a`, `${TREE}/a/b`, TREE, "a", "b/c", ".", "../24-01-T2/a", `${CHECKOUT}/a`, `${PROJECT}/.worktrees/24-09-T9/a`, `${PROJECT}/.worktrees`, `${PROJECT}/src/a`, PROJECT, "/", `${PROJECT}/.git/config`, `${PROJECT}/.GIT/a`, RECORD, `${RECORD}/a.md`, REPORT, PLAN, `${PROJECT}/.bionic/docs/record/wave-02/a`, `${PROJECT}/.bionic`, `${SCRATCH}/a`, SCRATCH, `${FAR}/a`, "/dev/null", "/dev/stderr", "/dev/disk0", "~/a", "$X/a", "$X", `${PROJECT}/../q/a`, `${TREE}/`] as const;
const DOES = ["touch @", "rm -f @", "echo a > @", "cat @", "ls -R @", "mkdir -p @", "rmdir @", "cp a @", "cp @ b", "mv @ b", "mv a @", "tee @", "sed -i s/a/b/ @", "ln -s /far @", "cd @ && rm a", "cd @; echo a > b", "echo a 2> @"] as const;
const PLACED = DOES.flatMap((one) => AT.map((at) => one.replace("@", at)));
const OTHERS = [
  // what nobody can say the files of
  "bash x.sh", `bash ${SCRATCH}/x.sh`, "./x.sh", "npm test", "npm install", "make", "python3 a.py", "node a.js", "git add .", "git commit -m a", "git status", "git log", "git diff", "git checkout a", "git push origin a", "git fetch", "bun test", "tar xf a.tar", "curl -o a http://h.invalid", "curl http://h.invalid", "$X a", "rm $X", "eval \"$X\"", "bash -c 'rm a'", "bash -c 'rm /far/a'", "sh -c \"$X\"", "find . -name a", "xargs rm", "sudo rm a", "env A=1 touch b", "PATH=/x ls", "jq . a", "grep -rn a .", "true", ":", "a=b", "export A=b", "sleep 1", "date", "test -f a", "[ -f a ]", "pwd",
  "echo a | tee b", "cat a | sort > b", "(cd /far && rm a)", "if true; then rm a; fi", "for a in b c; do rm $a; done", "while read a; do rm /far/$a; done < b", "f() { rm a; }; f", "rm a; rm /far/b; rm /far/c", "ln -s /far b && rm b/c", "cp -R a b && rm -f b/c", "touch 'a b'", "echo a >> b 2>&1", "echo a >&2",
  // what is the principal's own
  "gh auth token", "gh auth status", "git credential fill", "security find-generic-password -s a", "cat ~/.ssh/id_rsa", "cat /h/.ssh/id_rsa", "cat ~/.aws/credentials", "ls ~/.ssh", "grep -r a ~", "grep -r a /", "find / -name a", "cat .env", "cat a/.env.local", "cat .env.example", "echo a > .env", "cp ~/.netrc a", "cat ~/.config/gh/hosts.yml", "op read a", "printenv", "aws s3 ls", "aws s3 rm s3://a.invalid", "kubectl get pods", "kubectl delete pod a", "terraform plan", "terraform apply", "gcloud compute instances list", "helm upgrade a b", "docker push a", "docker ps", "ssh h ls", "scp a h:b", "rsync a h:b", "rsync a b", "stripe charges create", "stripe products list", "psql -c 'SELECT 1'", "brew install a", "gh pr view 5", "gh pr merge 5", "npm publish", "npm view a", "sudo systemctl restart a", "systemctl status a", "launchctl load a",
] as const;
const MARKS = [" && ", "; ", " | ", "\n", " || "] as const;
const DRAWN = some(48, 200, (pick, below) => Array.from({ length: 2 + below(2) }, (_, at) => `${at === 0 ? "" : pick(MARKS)}${pick([...PLACED, ...OTHERS])}`).join(""));
const COLLECTED = [...new Set(collected())];
const INPUTS: readonly string[] = [...new Set([...COLLECTED, ...PLACED, ...OTHERS, ...DRAWN])];

// ---- the shell's answer

const ASK = `
  HOME=${AT_HOME}
  raw="$(cmd_effects "$1" ${TREE} reads)"
  files="$(grant_resolve_lines "$raw")"
  cat="$(grant_reserved Bash "$1")"
  [ -n "$cat" ] || [ -z "$raw" ] || cat="$(grant_reserved_effects ${AT_HOME} "$raw"$'\\n'"$files")"
  for class in ${CLASSES.join(" ")}; do
    grant_roots "$class" main=${PROJECT} scratch=${SCRATCH} checkout=${CHECKOUT} own=${TREE} tree=${TREE} record=${RECORD} report=${REPORT} plan=${PLAN}
    grant_decide "$class" "$GRANT_WRITE_ROOTS" "$GRANT_DELETE_ROOTS" "$files" "$cat" "$GRANT_MAIN_ROOT"
  done`;
const LOAD = ["loader.sh", "cmd-class.sh", "git-argv.sh", "grant.sh"].map((name) => `payload/scripts/lib/${name}`);

/** The reasons of the shell, by what they say. */
const REASONS: readonly (readonly [says: RegExp, why: string])[] = [
  [/^(\S+) is one of bionic's own state files/, "own"], [/^Could not tell what this command/, "not-known"], [/^Could not resolve (.+) to a real location/, "not-found"], [/^(.+) (?:is the project's main checkout|holds the whole project at)/, "holds-the-project"],
  [/^(.+) is in \S+\/\.git, and/, "git"], [/^(.+) is in \S+, and the project's shared directories/, "shared"], [/^(.+) is a root of the workspace/, "the-folder-itself"], [/^(.+) is in a place .* may add to/, "may-only-add"], [/^(.+) is outside /, "outside"],
];
function shellSays(line: string): string {
  // A path that was not found has a mark of its own before it, and two of a Mac lead to another.
  const [kind = "", first = ""] = line.replace("?\t", "").replace("/private/tmp/", "/tmp/").replace("/dev/fd/2", "/dev/stderr").split("\t");
  if (kind === "allow") return "allow";
  if (kind === "deny-reserved") return `reserved ${first}`;
  const [said, why] = REASONS.map(([says, name]) => [says.exec(first), name] as const).find(([match]) => match !== null) ?? [];
  if (kind !== "deny-fix" || why === undefined) throw new Error(`an answer of the shell nobody knows: ${line}`);
  return said?.[1] === undefined ? why : `${why} ${said[1].replace(/(?<=.)\/$/, "")}`;
}

// ---- the rules' answer

/** Where a path really lies, in a project without a link: where it says, unless it goes up or nobody knows where it starts. */
const lies = (path: string): string | null => (path.startsWith("/") && !/(?:^|\/)\.\.(?:\/|$)/.test(path) ? path.replace(/(?<=.)\/+$/, "") : null);
const typed = (raw: string): Requested => ({ of: "call", call: { kind: "shell-command", command: { raw }, background: false, timeLimitMs: null } });
const runOf = (raw: string): CommandsRun => commandsRun(readCommand({ raw }), { folder: TREE, variables: { HOME: AT_HOME } });

function answerOf(asker: Asker, request: Requested, command: CommandsRun | null, places: GrantPlaces): string {
  const { accesses, notKnown } = requestedFiles(request, command === null ? null : filesTouched(command));
  const touched = accesses.map((one) => ({ ...one, lies: lies(one.path) }));
  const asking: Asking = { asker, grant: grantOf(asker, places), command, touched, notKnown, home: AT_HOME, project: PROJECT, own: [`${PROJECT}/.bionic/tmp/state`], shared: [`${PROJECT}/.bionic`, `${PROJECT}/.worktrees`] };
  const reserved = reservedActionIsNotGranted.decide(asking);
  if (reserved !== null) return `reserved ${reserved.category}`;
  const own = noGrantForBionicsOwnFiles.decide(asking);
  if (own !== null) return `own ${own.path}`;
  if (noGrantForWhatIsNotKnown.decide(asking) !== null) return "not-known";
  const lost = noGrantForPlaceNotFound.decide(asking);
  if (lost !== null) return `not-found ${lost.path}`;
  const shut = noGrantForSharedFolders.decide(asking) ?? eachFileLiesInTheGrant.decide(asking);
  return shut === null ? "allow" : `${shut.because} ${shut.path}`;
}
function ours(raw: string, places = PLACES): readonly string[] {
  const command = runOf(raw);
  const request = typed(raw);
  return CLASSES.map((name) => answerOf(ASKERS[name], request, command, places));
}

// ---- where the two differ

/** The same answer to all four. */
const ALL = { unknown: /^not-known(?:,not-known){3}$/, own: /^own (\S+)(?:,own \1){3}$/, any: /./ };
/** Each cause: the requests it is in, what the shell and the rules say to them, and on how many of them the answers differ. */
const CAUSES: readonly { readonly why: string; readonly of: RegExp; readonly shell: RegExp; readonly rules: RegExp; readonly on: number }[] = [
  { why: "after a folder that may not be there what follows is in one of two, and the grant has to cover both", of: /\bcd [^;|\n]+;/, shell: ALL.unknown, rules: ALL.any, on: 45 },
  { why: "the value the text gives a variable is known", of: /\bTR=\S+;/, shell: ALL.unknown, rules: ALL.any, on: 1 },
  { why: "what runs beside a pipe may lay a link, and then nobody knows where another path leads", of: /\|/, shell: /^(?:allow|not-found)/, rules: ALL.unknown, on: 2 },
  { why: "what is known of a pipe is told beside what is not", of: /\|/, shell: ALL.unknown, rules: ALL.own, on: 2 },
];

test("a request to run a command is answered as the shell answers it, but for the causes that are known", async () => {
  const shell = await shellAnswers({
    commit: FINAL_BUILD, parts: 4, load: LOAD, ask: ASK, inputs: INPUTS, given: (raw) => ({ args: [raw] }),
    read: ({ out }) => out.split("\n").filter((line) => line !== "").map(shellSays),
  });
  expect(COLLECTED.length).toBeGreaterThan(100);
  expect(shell.every(({ value }) => value.length === CLASSES.length)).toBe(true);
  const counted = new Map(CAUSES.map(({ why }) => [why, 0]));
  const unexplained = (mine: (input: string) => readonly string[]): readonly string[] => shell.flatMap(({ input, value }) => {
    const own = mine(input);
    if (String(value) === String(own)) return [];
    const cause = CAUSES.find(({ of, shell: says, rules }) => of.test(input) && says.test(String(value)) && rules.test(String(own)));
    if (cause === undefined) return [`${JSON.stringify(input)}\n    shell: ${value.join(" | ")}\n    rules: ${own.join(" | ")}`];
    counted.set(cause.why, (counted.get(cause.why) ?? 0) + 1);
    return [];
  });
  expect(unexplained(ours).join("\n")).toBe("");
  expect(Object.fromEntries(counted)).toEqual(Object.fromEntries(CAUSES.map(({ why, on }) => [why, on])));
  // A grant that leaves the plan out is told of.
  expect(unexplained((raw) => ours(raw, { ...PLACES, run: [CHECKOUT, TREE] })).length).toBeGreaterThan(0);
}, 360_000);

// ---- who answers

/** A request as Claude Code makes it, in a session that is active and directs no run. What is left out is as it is at most times. */
interface Request {
  readonly tool: string;
  readonly given: Readonly<Record<string, string>>;
  readonly mode?: string;
  readonly isActive?: boolean;
  readonly isOff?: boolean;
  /** What is written is another text than the file holds. */
  readonly changes?: boolean;
}
const HERE = "@here@";
const command = (text: string, more: Partial<Request> = {}): Request => ({ tool: "Bash", given: { command: text }, ...more });
const REQUESTS: readonly Request[] = [
  ...["bypassPermissions", "auto", "default", "acceptEdits", "plan", "dontAsk"].flatMap((mode) => [command("ls", { mode }), command("rm a", { mode }), command("gh pr merge 5", { mode })]),
  command("ls", { isActive: false }), command("rm a", { isActive: false }), command("ls", { isOff: true }), command("rm a", { isOff: true }),
  { tool: "AskUserQuestion", given: {} }, { tool: "ExitPlanMode", given: {} },
  ...["git push origin feature", "git push origin main", "git tag v1", "npm publish", "gh issue list", "gh auth token", "echo a > .bionic/config.yaml", "cat .bionic/config.yaml", 'bash -c "$X"', "$X push", `echo a > ${HERE}/scratch/a`, `rm ${HERE}/scratch/a`, `rmdir ${HERE}/scratch`, "cat ~/.ssh/id_rsa", "npm test", "true", ""].map((text) => command(text)),
  command(`echo ${"a".repeat(70_000)}`), command(Array.from({ length: 201 }, (_, at) => `touch ${HERE}/scratch/${at}`).join("\n")), command(Array.from({ length: 199 }, (_, at) => `touch ${HERE}/scratch/${at}`).join("\n")),
  ...["Write", "Edit"].flatMap((tool) => [`${HERE}/scratch/a`, `${HERE}/src/a`, `${HERE}/.bionic/config.yaml`, `${HERE}/.git/config`, `${HERE}/scratch/.env`, ""].map((path) => ({ tool, given: { file_path: path, content: "", old_string: "a", new_string: "b" } }))),
  ...[`${HERE}/src/a`, `${HERE}/.ssh/a`, ""].map((path) => ({ tool: "Read", given: { file_path: path } })),
  { tool: "Write", given: { file_path: `${HERE}/.bionic/config.yaml`, content: "screen-commands: deploy.sh | public | Put it live?\n" }, changes: true },
  { tool: "NotebookEdit", given: { notebook_path: `${HERE}/scratch/a.ipynb` } }, { tool: "WebFetch", given: { url: "https://h.invalid" } },
];
const ASK_HOOK = `
  request="\${1//${HERE}/$PWD}"
  answer="$(CLAUDE_PROJECT_DIR="$PWD" CLAUDE_CODE_SESSION_ID=5e551011-2222-3333-4444-555555555555 bash "$SHELL_TREE/hooks/permission-answer.sh" <<< "$request" 2>/dev/null)"
  [ -z "$answer" ] || jq -r .hookSpecificOutput.decision.behavior <<< "$answer"`;

const TOOLS: Readonly<Record<string, "shell-command" | "file-write" | "file-read" | "question">> = { Bash: "shell-command", Write: "file-write", Edit: "file-write", NotebookEdit: "file-write", Read: "file-read", AskUserQuestion: "question", ExitPlanMode: "question" };
function answerTo({ tool, given, mode = "bypassPermissions", isActive = true, isOff = false, changes = false }: Request): string {
  const root = "/here";
  const of = TOOLS[tool] ?? "other";
  const text = (Object.values(given)[0] ?? "").replaceAll(HERE, root);
  const run = of === "shell-command" ? commandsRun(readCommand({ raw: text }), { folder: root, variables: { HOME: AT_HOME } }) : null;
  const files = run === null ? null : filesTouched(run);
  const request: Requested = of === "shell-command" ? typed(text) : of === "file-write" ? { of: "call", call: { kind: of, path: text, change: { how: "notebook-cell" } } } : of === "file-read" ? { of, path: text } : of === "question" ? { of } : { of, tool };
  const { accesses, notKnown } = requestedFiles(request, files);
  const changesSettings = (run !== null || changes) && accesses.some(({ access, path }) => access !== "read" && path === `${root}/.bionic/config.yaml`);
  const named = run === null ? null : actionsNamed({ text: { raw: text }, run, files: filesTouched(run) }, []);
  const place = { branch: "feature", branches: new Set(["feature", "main"]), tags: new Set<string>(), settings: [] };
  const answers = permissionRequestIsAnsweredBy.decide({
    isActive, isOn: !isOff, permission: mode === "bypassPermissions" ? "never-asked" : mode === "auto" ? "judged" : "asked", requested: request.of,
    actions: named === null ? [] : actionsOf(named, { places: named.pushes.map(() => place), integrationBranch: null, changesSettings }), unread: named?.unread ?? null, changesSettings, standing: null, isAgent: false,
  });
  if (answers !== "the-grant") return "";
  const asker: Asker = { is: "session" };
  const asking: Asking = { asker, grant: grantOf(asker, { scratch: [`${root}/scratch`], record: null, run: [] }), command: run, touched: accesses.map((one) => ({ ...one, lies: lies(one.path) })), notKnown, home: AT_HOME, project: root, own: [], shared: [`${root}/.bionic`, `${root}/.worktrees`] };
  const denied = [reservedActionIsNotGranted.decide(asking), noGrantForWhatIsNotKnown.decide(asking), noGrantForPlaceNotFound.decide(asking), noGrantForSharedFolders.decide(asking), eachFileLiesInTheGrant.decide(asking)];
  return denied.every((one) => one === null) ? "allow" : "deny";
}

comparison({
  commit: FINAL_BUILD, parts: 4, load: [], ask: ASK_HOOK, inputs: REQUESTS,
  given: ({ tool, given, mode = "bypassPermissions", isActive = true, isOff = false }) => ({
    args: [JSON.stringify({ session_id: "5e551011-2222-3333-4444-555555555555", cwd: HERE, scratchpad_dir: `${HERE}/scratch`, permission_mode: mode, hook_event_name: "PermissionRequest", tool_name: tool, tool_input: given })],
    files: {
      "scratch/a": "", "src/a": "", ".git/HEAD": "ref: refs/heads/feature\n", ".git/config": "", ".bionic/config.yaml": isOff ? "permission-answers: false\n" : "",
      ...(isActive ? { ".bionic/tmp/engaged-5e551011-2222-3333-4444-555555555555.state": "plan=none\n" } : {}),
    },
  }),
  read: ({ out }) => out.trim(),
  ours: answerTo,
  fault: (request) => answerTo({ ...request, mode: "auto" }),
});
