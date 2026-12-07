---
governing-skill: agent-skills:documentation-and-adrs
sdlc-step: 7
epic: epic-23-bionic-tech-debt
wave: wave-57-own-rules-flat-cost
intent: build
rigor: double
scale: wave
canonical_sdlc_version: 15
surface_type: cli-plugin
language: bash
has_ui: false
multi_agent: true
deploy_target: n/a
cleanup_on_finish: true
use_worktree: false
walk: required
design-interview: true
model_plan: orchestrator=claude-fable-5-2; implementor=sonnet-high; senior-implementor=opus-high; researcher=opus-high; test-runner=haiku-high; auditor=opus-high; critic=opus-high
status: Proposed (Step 7, 2026-12-05)
created: 2026-12-05
---
# ADR-108 — A test has one declared identity

## Status

**Proposed** (Step 7, 2026-12-05). Written at Step 7 of wave 57 from the person's rulings D29 ("I don't want to change history as that's too much work") and D30 ("D30: 1", build the identity design in this wave), on a design the person agreed in discussion; no spec decision names it, because the leak was found after the plan's approval. Checked against `6b1cf255`, the head where the last build row landed and the one whole run passed; no fix row after it, to `938cf650`, the head after the last fix row landed, changes what it decides. Reviewed whole at `6b1cf255` (`critic-adversarial.md`, `critic-structure.md`, both flag) and in piece over `6b1cf255..22d96132` (`critic-adversarial-r2.md`, `critic-structure-r2.md`, both flag); the reviews of the range after `22d96132` are listed in the 2.7.0 entry's reviews section. It amends no record. It changes only this repository's tests and checks: nothing under `payload/` or `hooks/` changed, so the shipped tool behaves as before. The commit rule was first put in the release check and then moved to the end of each suite, on the orchestrator's ruling, which the person agreed to; the one hard gate is the pull-request check, and it has four limits stated under Consequences.

## Context

Test fixtures gave each throwaway repository an author by `git -C "$VAR" config user.name …`. Git reads `-C ""` as the current directory, and in a linked worktree a config write lands in the common `.git/config` every worktree shares. On 2026-12-04 a writer ran a fragment cut from a suite, the fragment left out the prelude that makes the fixture, its path was empty, and a name a test invented, "Dana Fixture", was written into this repository's shared config. Every later commit took it: nine commits of this wave, among them the judge's commit (ADR-104), and before that 1,028 commits now on main from November, which carry the same name with a reserved address.

The person's words on it: "The *only* author when I'm working is me." An earlier row of this wave (T61) made each write refuse an empty path. That kept the mechanism and guarded it: 59 writes across 22 files, each still able to write a name into a config, and two sites the lint still named unguarded.

## Decision

An identity has exactly two legitimate sources, and each has one home. A real commit's author comes from the contributor's own machine. A throwaway test repository's author comes from the test harness. Repositories and test bodies get no say in either.

1. **One synthetic identity, declared once.** `tests/lib/identity.sh` declares the name `bionic-test` and the address `test@bionic.invalid`, whose domain is reserved and can never be real. It exports them as git's author and committer variables, and as `user.name` and `user.email` in git's environment scope, since the hooks read `git config user.name`. No config file receives it. Every suite gets it through `tests/lib/assert.sh`, which sources the home.
2. **No test writes an identity.** Every config write of `user.name` or `user.email` and every `-c user.*=` in the tests goes. The invented names go with them. A case that asserts on an author reads the declared one. The three cases whose subject is an identity in a config keep their write through `${VAR:?}`, marked `# fails-when:`.
3. **The lint refuses the shape.** The `IDENTITY` rule in `tests/lib/lint.sh` refuses, in a test file, a config write, a `-c user.*=` and a literal assignment of git's identity variables unless the line is marked, and a second spelling of the declared name or address in any file. It reads both values from the one home.
4. **A suite's end checks its own checkout.** At load the harness reads the checkout's local `user.*` and `HEAD`; at the suite's end it reads them again. A changed config identity, or a new commit by the test identity or a reserved address, makes the suite red with a line naming it. A HEAD moved by a real person's commits is no failure.
5. **The release check refuses a config identity.** Its twelfth check refuses when the project's own git config holds `user.name` or `user.email`, the same in a fixture and in the real project.
6. **The pull request is the one hard gate.** `.github/workflows/identity.yml` runs `identity_refused` from the home over the commits the request adds and fails on the test identity or a reserved address. It has no skip.

## Consequences

- **Built as decided** (T72). About fifty test files lost their identity writes, and the sum of test text fell by 621 characters. Two suites that each set the same git environment for their fixtures now call one function in the home, `git_reads_no_machine`; no other suite does yet. The workflow's step was run by hand: an ordinary range passes, and a range with planted and reserved-address commits fails naming each. It cannot run here.
- **The commit rule moved to the source.** It was first ruled into the release check, where every fixture range is the harness's own commits, so it had to be skipped whenever the check ran under the test identity. A gate must not ask whether it is being tested. The release check keeps only the config rule, and the commit rule runs at each suite's end, where the commits it judges are the suite's own.
- **History stays** (D29). The nine commits of this wave keep the invented author name with the person's real address, and neither the suite-end check nor the pull-request check refuses them, since the name is on no list and the address is real. That is what lets this wave's pull request pass with history kept. The name is ended by removing its cause, not by a list; a one-line refusal of it can be added once the nine are behind the base, and is the person's to ask for. The 1,028 on main are behind every range.
- **Limit: the pull-request check runs the request's own copy.** A request that edits `tests/lib/identity.sh` or the workflow is judged by its own edit. Review of those two paths is the cover; a code-owners line for them is the person's to add.
- **Limit: a suite that dies before its end is not checked.** A test commit it leaked into its checkout is caught only at the pull request.
- **Limit: the check must be made a required one at the host by the person.** Until then a failing check does not stop a merge.
- **Limit: nine older commits pass both checks,** as stated under History stays.
- The harness turning the machine's git config off for every suite, as eleven suites do for themselves, is a candidate for a later wave.

## Alternatives rejected

- **Guard each write** (T61). It keeps a write at every site, each able to land a name in the real config when a path is wrong.
- **Rewrite the nine commits.** It changes every later hash on the branch, the judge's commit the person approved and every landing the run's log names among them, and forces the whole run and both reviews again. The person ruled against it (D29).
- **The commit rule in the release check, skipped under the test identity.** A gate that asks whether it is being tested.
- **A second identity for fixtures.** Two homes for one fact.
- **The rule in the shipped tool.** A contributor may rightly keep a per-repository identity in a project of their own.
