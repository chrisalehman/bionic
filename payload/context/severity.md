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

The two tables above are the harm table. A duplication is rated S2 on: a second copy of a concept
the ownership table or a search already locates, or a shared pair with no named agreement test. The
next change edits one copy and a user meets the other, so it is fixed before the
release. Every other structure finding, a workaround or a one-case abstraction among them, is rated
on the tables like any finding.

Only reviewers rate: a finding's severity and its user-facing answer are written by the reviewer that found it; no
agent, the orchestrator included, moves either; a user's re-rating is
recorded with attribution.

Three rules bound what a finding becomes:

- In-diff only: a finding in code the run did not change is a next-wave item unless it is S1.
- Who rules on a fix to a finding is settled by the `decision` skill's "Whose call it is".
- A fix row is never re-read by a fresh pass.
<!-- SEVERITY-END -->

## The findings

Number each finding and give it its severity, whether a user meets it, the file and line it stands on (or none), and a title; count them, 0 for none. One the table sends to fix names the command that shows it. One it sends to fix or defer carries one plain sentence the person reads on the card for your title: what goes wrong for them, no file or line. A finding on code or a suite the door refused to rerun is marked `unrun: <n> <path or suite>`, a line `record-check` does not hold. Write no priority: the table gives it. `result` is `fail` with a finding to fix, else `flag` with any finding, else `pass`.
