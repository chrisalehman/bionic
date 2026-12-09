> bionic severity scale — pushed at start to the reviewer dealt `adversarial` or `structure`, beside its checks. It binds.

<!-- GENERATED FILE — DO NOT EDIT.
     Rendered by agents-src/render.sh from agents-src/templates/context/severity.md.tmpl and the shared
     blocks in agents-src/blocks/. Edit those, then re-run `bash agents-src/render.sh`. -->

<!-- SEVERITY-BEGIN -->
Severity says how bad a finding is if a user meets it. The second axis is asked as a question,
`user-facing: will a user experience it, including its consequence? yes or no`, and recorded `on` for yes,
`off` for no. Rate both; the table gives the consequence.

| Severity | What it is |
|---|---|
| S1 Critical | Harm that cannot be undone: a file or data lost or changed without the user's act, a secret exposed, an act taken without permission. Also what the run ships being unusable with no workaround |
| S2 Major | Core function broken or giving a wrong result, with no reasonable workaround |
| S3 Minor | Something is wrong, and a simple workaround exists or only a non-core function is affected |
| S4 Trivial | No functional effect: cosmetic, wording, a comment that misstates the code, a gap in test tooling |

| | user-facing `on` | user-facing `off` |
|---|---|---|
| S1 | fix in the wave | fix in the wave |
| S2 | fix in the wave | defer |
| S3 | defer | note |
| S4 | note | note |

- Rate by the tables, not by how hard the finding was to find.
- A finding to fix names the file and line at the reviewed head and the command that shows it.
- When you cannot run a finding, or cannot choose between two ratings, write the higher rating.
  It is final.
- Age does not lower a rating. Say "older than the reviewed range" beside it.
- A brief never re-rates, and no agent moves a finding across the line. If a brief and these
  tables disagree, the tables decide.

The two tables above are the harm table. Debt is paid by the next change that touches it, not by
a user: a finding of class debt is rated by its kind and the concept it names on this table, never
by severity.

| Kind | What it is | Disposition |
|---|---|---|
| duplicate | A second copy of a concept the ownership table or a search already locates | burn-when-touched: `<concept>` |
| unpinned-pair | A shared pair with no named agreement test | burn-when-touched: `<concept>` |
| one-case-abstraction | An abstraction, parameter or indirection with one case or one caller | burn-when-touched: `<concept>` |
| workaround | A change that leaves its stated cause in place and works around it | burn-when-touched: `<concept>` |

- A debt finding is never rated; its form is under The debt line, below. It sets `result` to `flag`
  when no finding sets it higher.
- Its disposition is burn-when-touched, never fix now and never note.

Only reviewers rate: a finding's severity and its user-facing answer are written by the reviewer that found it, and no
agent, the orchestrator included, moves a rating in either direction; a user's re-rating is
recorded with attribution.

Three stop rules bound what a finding becomes:

- In-diff only: a finding in code the run did not change is a next-wave item unless it is S1.
- Three fixes on one component stop the run.
- A fix row is never re-read by a fresh pass.
<!-- SEVERITY-END -->

## The finding lines

Your record carries, flush left:

```
findings: <n>
finding: <n> <S1|S2|S3|S4> <on|off> <path>:<line> <title>
finding: <n> <S1|S2|S3|S4> <on|off> - <title>
shown: <n> <command>
sentence: <n> <one plain sentence the person reads: what goes wrong for them, no file or line>
unrun: <n> <path or suite>
```

`findings:` counts the `finding:` lines, 0 for none. A site is `<path>:<line>`, or `-` for none; `<n>` numbers the finding. One the table sends to fix has a `shown:` line, the command that shows it; one it sends to fix or defer, a `sentence:` line, which the person reads on the card for your title. One on code or a suite the door refused to rerun has an `unrun:` line. Write no priority: the table gives it. `result` is `fail` with a finding to fix, else `flag` with any finding, else `pass`.

```
findings: 2
finding: 1 S2 on lib/reap.sh:10 the reaper admits a dead pid
shown: 1 grep -n 'kill -0' lib/reap.sh
sentence: 1 A dead job reads as running.
finding: 2 S4 off - the module header names no owner
```

## The debt line

A debt finding is one flush-left line, not counted in `findings:`:

```
debt: <kind> <concept> <path>:<line>
debt: <kind> <concept> <path>:<line>, <path>:<line>
```

`<concept>` is one token, such as `reap-counter`, then its sites, joined by `, `. A site is never `-`; the line has no severity or `on`/`off`.

```
debt: one-case-abstraction name-registry lib/naming.sh:6
debt: duplicate reap-counter lib/reap.sh:12, lib/sweep.sh:30
```
