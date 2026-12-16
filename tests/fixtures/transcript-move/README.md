# transcript-move — the entry shapes the one reader, `payload/scripts/lib/said.sh`, reads (wave-28 T42; REQ-8 AC-8.9, D34)

One file per kind of entry a session transcript (`<config>/projects/<slug>/<session-id>.jsonl`)
carries, cut to the keys that tell the kinds apart. The key sets were measured on CLI 2.1.291
transcripts on 2026-10-07; every value — ids, paths, names and every word of text — is invented.
`tests/session-poker.test.sh` §MOVE assembles a transcript from these files; `tests/sitrep.test.sh` §RED-KINDS reads
`failed-bash.jsonl`, whose result text follows the CLI's `Exit code N` first line (CLI 2.1.332).

| file | kind | what marks it |
|---|---|---|
| `frame.jsonl` | a typed prompt with other words, and the orchestrator's reply | the base of every assembled transcript |
| `typed.jsonl` | a prompt the user typed | `type: user`, top-level `origin.kind: human` |
| `queued.jsonl` | a prompt the user typed while a turn ran | `type: attachment`, `attachment.type: queued_command`, `attachment.origin.kind: human` |
| `tool-result.jsonl` | a tool's result | `type: user`, `content` an array of `tool_result`, no `origin` |
| `teammate.jsonl` | a teammate's message | `type: user`, text `Another Claude session sent a message:` + `<teammate-message …>`, no `origin` |
| `enqueued.jsonl` | a prompt typed while a turn ran, before its delivery | `type: queue-operation`, `operation: enqueue`, the words in `content`; the delivery is `queued.jsonl`'s shape, stamped with the time typed (key set measured on CLI 2.1.347) |
| `peer.jsonl` | another session's message | `type: user`, `origin.kind: peer`, `isMeta: true` |
| `peer-queued.jsonl` | another session's message, delivered mid-turn | `queued_command` with `attachment.origin.kind: peer` |
| `hook-context.jsonl` | a hook's added context | `hook_additional_context` attachment; `isMeta` stop feedback and system reminder; `stop_hook_summary` |
| `orchestrator.jsonl` | the orchestrator's own text | `type: assistant` |
| `put.jsonl` | the orchestrator's own Bash call that puts a decision, the mark a short reply is read after | `type: assistant`, a `tool_use` block named `Bash` whose `input.command` holds `decisions put D0 `; the suites substitute the decision's id for `D0` |
| `compact.jsonl` | a compaction summary | `isCompactSummary: true`, no `origin` |
| `pasted.jsonl` | a typed prompt whose words are pasted | `origin.kind: human`, the words inside `<pasted_content id="…">` … `</pasted_content id="…">` (the CLI's close carries the id) |
| `slash-args.jsonl` | a slash command typed WITH arguments | `type: user`, `origin.kind: human`, `turnOrigin: human`; the content is the CLI's wrapper `<command-message>…</command-message><command-name>…</command-name><command-args>…</command-args>`, which counts as typed |
| `slash-bare.jsonl` | a slash command typed WITHOUT arguments | `type: user`, no `origin`, empty `<command-args>`; refused, as a prompt with no origin is |
| `sdk.jsonl` | a prompt a program sent (print mode, the SDK) | `type: user`, `promptSource: sdk`, `turnOrigin: sdk`, `entrypoint: sdk-cli`, no `origin`; refused, as a prompt with no origin is |
| `sidechain.jsonl` | a dispatched agent's prompt | `isSidechain: true`, no `origin` |
| `failed-bash.jsonl` | Bash calls and their results, as `said_failed` reads them | each pair a `tool_use` named `Bash` and its `tool_result` with `is_error: true`, its id `toolu_<kind>` naming the kind of the red table (hooks/poker/sitrep.sh `SITREP_RED_TABLE`) it is counted under, one per kind in the table's order; then `toolu_decoy-passed`, a Bash call that passed, and `toolu_decoy-edit`, a failed Edit, neither a failed command |

Put line (added at T35): the shape of a live put read from this project's own transcript (CLI 2.1.291): an
`assistant` entry, `isSidechain: false`, one `tool_use` content block with `name: Bash` and `input` holding
`command` and `description`; the key set is cut as the others are, and every value is invented. It is no
decoy and carries none of the decoy words.

Every decoy carries the words `typed.jsonl` carries (`defer the flag wording until the next
wave, it can wait`), single-spaced, so a reader that counted it would find them.

Slash commands (corrected at wave-28 T66): with arguments the entry carries `origin.kind: human` and the
CLI's wrapper text counts as typed, tags included; without arguments it carries no `origin` and is
not a typed prompt. `slash-bare.jsonl` holds the decoy words in `<command-message>` so a reader that
counted an entry with no origin would find them.

Pasted block (replaced at wave-28 T74): the CLI writes `<pasted_content id="<uuid>">`, a line break, the pasted
text, a line break, and `</pasted_content id="<uuid>">` with the SAME id on the close. `pasted.jsonl` carries
that shape: typed words, the block, typed words after it. Provenance: the 70 typed prompts of this project's
own transcripts that hold a pasted block (CLI 2.1.288 to 2.1.291; every one closes with the id, none with a
bare `</pasted_content>`), their key set, tag forms and line breaks read for shape only; the file's
`version` is 2.1.291 and every value and word is invented. The first fixture of this kind (T42) invented a bare
close, and so no row could catch a cut that matched only that.
