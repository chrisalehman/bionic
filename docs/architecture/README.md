# The architecture of bionic 3.0.0

bionic is a plugin for Claude Code that runs a disciplined software process: plan the work, build it with agents, verify it, review it, and land it. Version 3.0.0 rebuilds bionic from shell scripts into one TypeScript program that Bun runs. It decides what bionic 2.16.0 decides and keeps nothing of that version's form. This page states the shape of the program and the main decisions behind it. It is a summary: the requirements and the design hold the full text, and the last section says where they are kept.

## Words used on this page

| Word | What it is |
|---|---|
| harness | The program an agent runs in. In this release it is Claude Code, by itself or inside T3 Code, which runs Claude Code and adds its own interface. |
| core | bionic's one program: all of its logic, in TypeScript, run by Bun, started by the harness with the session. |
| plugin | What the harness loads: pages, the declaration that starts the core, and the list of events. It holds no logic. |
| tool | One thing Claude calls, by name, with typed arguments. |
| event | A point in a session that the harness reports to the core: before a tool call, after one, when an agent starts, when a turn ends. |
| guardrail | The core's answer to the event before a tool call. |
| principal | The person bionic works for. |
| run | One pass of bionic's process over one plan. |
| orchestrator | The main thread of the one session that a run's record names. It directs the run and starts the other agents. |
| record | An append-only immutable log, one entry to a line. |
| store | What the core keeps on disk: plain files that any program can read. |
| worker | A detached process of the same program, started by the core for a job that must outlast a turn. |
| landing | A task's work joining the run's working branch. |
| sandbox | A restriction that the operating system puts on what a process may write. |

## One core and a thin plugin for each harness

![One core program under a thin plugin for each harness. The plugin for Claude Code holds pages, tools and events. Tools and events are the two connections to the core, which starts two workers and keeps plain files in the store.](diagrams/one-core.svg)

All of bionic's logic is one program, the core, and it is the same for every harness. The harness starts it with the session, and the session's agents call the same process. Bun runs the core from its TypeScript source, so nothing is compiled, built or fetched. Inside the core every tool call and every event takes the same three steps: gather the facts, decide with pure functions, apply the changes. Every rule is one typed value in one of 13 domain modules.

Each harness gets a thin plugin that decides nothing. The plugin for Claude Code holds the pages, which are skills and agent definitions that tell Claude which tool to call; the declaration that starts the core; the list of events, written by a generator from the core's own table; and one small module that starts a turn in an idle session. This release ships that plugin only, for plain Claude Code and for Claude Code inside T3 Code. Plugins for Codex and Antigravity come later, and nothing is built for them yet. Only one part of the core, the adapter, knows Claude Code's names and formats, so a second harness would be a second adapter.

The core is a running process because that is the only way Claude Code offers a plugin's tools. The harness may end that process and start it again at any time, so the core holds nothing between calls that it could not read again from the store. One rule stands over the whole design: a dependency, a kept process, a kind of kept file or a step the principal must take is added only when the design cannot do without it. By that rule there is no database, no package and no build.

## The two connections, and how a tool learns who is calling

![A sequence in seven steps. The harness reports the event before a tool call, which says who is calling. The core writes one file named by the call's id. The tool call itself carries only the id, and the tool claims the file once to learn the caller.](diagrams/tool-call.svg)

The plugin and the core are joined in two ways and no third. Claude calls a tool: there are 102, one for each job that is asked of bionic, each with typed arguments, and one table states who may call each. The harness reports an event: the plugin lists 17 kinds. To an event the core refuses, asks the principal, or has no objection. A guardrail is its answer to the event before a tool call, and where a guardrail gets no usable answer the harness blocks the call. Nothing goes through the shell tool: the core has no command line.

A tool call alone carries only its id and nothing that says who sent it. The event before the same call carries that id, the session, and the agent's id and type. So one event stands before every one of bionic's tools. There the core checks who may call, and writes one file named by the call's id into the protected part of the store. The tool claims that file once, in a step only one caller can win, and takes its caller, its session and its run from the file and from nowhere else. A call with no file, a second claim of one id, and a file that holds a refusal are each refused by one named rule that allows no override. The file is also what a core finds when the harness has started it again between the event and the call.

One limit is stated plainly. The entrance by which the harness hands an event to the core is not offered to Claude, but it cannot tell bionic's own event from a hook that a file in the project declares. An agent that writes such a hook can send a false report, and guarding those files is not built in this release.

## Who may do what

![One run with its orchestrator, an agent joined to its entry and an agent bionic cannot identify, beside another session and a note that several runs go on at once. Each is marked with the tools it may call.](diagrams/callers.svg)

A run's record names one session as its orchestrator session: the session where the principal began or resumed the run. The orchestrator is the main thread of that session, and it may call all 102 tools. The record has to name the session, because the main thread of every session has an empty agent id, and a session that an agent starts with one shell command would have one too. The main thread of any other session may call only the 32 tools that only read.

The orchestrator starts agents for a task, a review or research. An agent joined to its entry has what the entry grants: its task and, for a role that writes, a worktree of its own. Any agent may call 43 tools, and 2 more are for the orchestrator or the agent itself. bionic's own agents are started in the background and a foreground start of one is refused, because the harness reports a foreground agent's id only when the agent has ended, which is too late to join it to its entry.

An agent that bionic cannot identify is treated as an agent with no task. It keeps what every agent has: it reads and writes a project's files as any helper agent does, the protected part of the store refuses its writes, and it may call the 43 tools for anyone. It gets nothing that an identity grants: no task, no worktree of its own, and no tool kept for a task's own agent or for the orchestrator. A rule about a role reads the agent's type from the event, so an agent of a read-only role changes no file whether or not it is joined.

Several runs go on at once. Each names its own orchestrator session and has its own working branch, landing queue and folder, and two runs share only admission control, the rules for how much work the machine is given at once. A session is the orchestrator of at most one open run.

## The store

![Two panels. On the left an entry is added at the end of a record, and values are worked out from the entries. On the right two processes claim one name that must not exist yet, and exactly one wins.](diagrams/store.svg)

The store is plain files that any program can read: text, JSON and JSON Lines. It has no lock of bionic's own and no database. Many processes write at once, since calls interleave inside one core, workers write the same run, and sessions share a project. So nothing rests on one writer at a time, and the store is changed in two ways only:

- **Add an entry at the end of a record.** One write adds one entry, and no writer waits for another.
- **Claim a name that must not exist yet.** Of several that try, one wins, and the file holds the winner's whole content. A claimed name is never taken back. Every change that only one may make has this form: the file of a tool call, the use of a one-time permission, the beginning of a run.

Every record is an append-only immutable log: no entry is changed or removed while its run or session is open. That is bionic's own rule, and the operating system does not enforce it. A value that more than one process may change, such as a count or who is admitted, is never stored and rewritten. It is worked out from the entries, and so is the state of a run.

Both ways were measured under 20 processes at once, some killed while writing: every entry arrived whole, and a name had exactly one winner in 200 of 200 rounds. Four things are not yet measured: a full disk or a loss of power, a runtime other than Bun, more than 20 processes, and giving back a slot of admitted work beside the slot of a holder that died. A case this shape cannot keep exact gets a lock of its own, and not a database.

## What bionic starts, and what it never starts

![Two columns. The core starts its own source and git from a closed list with the repository's hooks off, and never a project's command. Claude types the project's tests and checks through the harness's shell tool. Below, the two workers, which no process watches.](diagrams/what-bionic-starts.svg)

bionic starts no code that an agent can write. A process the core starts is a child of the harness and not of the shell tool, so it stands outside any guard the principal has put round the agent's shell. The core therefore starts only its own source, git, gh and a few programs of the system, from a closed list and never as a shell command built from parts. Git runs only commands from a closed list of its own, with the repository's hooks switched off, since a hook is a file an agent can write. A project's hook still runs on every commit an agent makes through the shell tool.

bionic never starts a project's command. A test run and the check before a landing are typed by Claude and run by the harness's own shell tool, in the foreground. The evidence of a test run is the harness's own report of that call: the event before it records the command and the commit, and an event after it confirms a pass or a failure. A run with no such report is no evidence and is done again.

Work that must outlast a turn is done by two workers: the monitor, which looks at the run on a timer, and the merge watcher, which follows each merge into the working branch. Each is a detached process of the same program and runs bionic's own source and git only. No process watches them: every event already passes through the core, which checks that a monitor it expects is alive and starts it again. A worker that runs for hours is not yet shown.

## When the machine is full, when a check is late, and when bionic is broken

![A time line of a heavy command in three cases: it runs as typed at once, it runs as typed after an answer held for part of 20 seconds, or it is refused at 20 seconds. Below, what happens when a check is late and when a file does not load.](diagrams/full-late-broken.svg)

**The machine is full.** A heavy command is one the project marks as costly, such as its tests. The guardrail on a shell command holds its answer until the machine has room, for at most 20 seconds, and the command that runs is always what Claude typed. If there is still no room, the guardrail refuses with one sentence that says so and when to try again. The hold is that short because nothing is shown to Claude or to the principal while an answer is held.

**A check is late.** A guardrail whose check is not finished when its time is up refuses. It never answers no objection late. The cost is stated: on a machine slowed by something else, a harmless call can be refused.

**bionic is broken.** A file of bionic's that does not load leaves a running core that answers every tool call and every event with one refusal that names the file. Only where Bun is absent, or the core's first file itself does not load, is there no core to speak. Then the harness blocks the guarded tools in every session in which the plugin is on, until the principal repairs Bun or switches the plugin off. The end of a turn cannot be blocked this way, so the rules that hold a turn open apply only while the core runs.

## The principal's direction

The principal's direction is an approval, a ruling on a numbered decision, or an instruction given in conversation. It is recorded under the principal's name in two ways only.

**A typed reply is read by the core itself**, before Claude reads the prompt. The typed command that begins or resumes a run is read the same way. The reading is strict:

- It is read only in the run's orchestrator session, and only where a person attends.
- A reply is the whole prompt. A prompt that holds a reply together with any other text is no reply.
- A short reply, such as `yes` or `2`, counts only right after its question, in the session that put it, while exactly one question waits. Otherwise only the long form counts.
- A yes is tied to the bytes that were shown. Where they have changed since, nothing is recorded.

**Everything else goes to the approval prompt.** A prompt that fails the reading goes to Claude, which calls the tool, and the event before that call asks the principal at the harness's permission prompt. The tool runs only on a yes. Every entry under the principal's name is shown again in the status report, with the tool that takes it back.

Two limits are stated. bionic cannot see who typed a line, so a program that can submit text into the orchestrator session can speak as the principal with one exact reply. And one case of the approval prompt is not yet tried, a terminal that a person attends in the harness's auto mode: there the prompt does not count, and the tool refuses and asks for the typed reply.

## Removal, and the limits of a guardrail

**What bionic's own removal can remove.** Taking bionic off a machine is a tool that asks at the approval prompt first. It cannot be handed a path: it removes only inside a closed set of kinds of folder that the core has proved bionic made. It never forces the removal of a worktree, and it removes nothing that an earlier version kept, which it names to the principal instead.

**What a guardrail can read.** A fact that a rule trusts is kept only where a guardrail refuses every write it can read: a write by the harness's file-writing tool, and a shell command whose target can be worked out from its text. A write through a variable, an interpreter or a script that an agent runs is not read.

**What is left for a later release.** The agent that bionic guards runs as the principal's own account. A plain mistake fails, and a first retry fails. A deliberate agent is not stopped, only made to leave a trace, and no page claims more. Stopping it is the work of a boundary of the operating system, a sandbox for the work of agents, which is the first feature after this release. Until then these are not protected places: what the store keeps for the whole machine, the harness's settings files, a project's own pages, and the plugin's installed source, which an agent can edit.

## Where the full text lives

When the release closes, the requirements are archived under [`docs/requirements/`](../requirements/) and the design under [`docs/designs/`](../designs/), and the decisions are written as records under [`docs/adrs/`](../adrs/). Where this page and the design disagree, the design stands. The diagrams are hand-composed SVG files in [`diagrams/`](diagrams/), and each file is its own source.
