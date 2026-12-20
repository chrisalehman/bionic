# transcript-move — a session transcript's failed commands

`failed-bash.jsonl` holds Bash calls and their results as a session transcript
(`<config>/projects/<slug>/<session-id>.jsonl`) carries them, cut to the keys that tell them apart, as
hooks/poker/sitrep.sh `sitrep_failed` reads them. Each pair is a `tool_use` named `Bash` and its `tool_result`
with `is_error: true`, its id `toolu_<kind>` naming the kind of the red table (`SITREP_RED_TABLE`) it is counted
under, one per kind in the table's order, its result text following the CLI's `Exit code N` first line
(CLI 2.1.332). Then `toolu_decoy-passed`, a Bash call that passed, and `toolu_decoy-edit`, a failed Edit, neither a
failed command. The key sets were measured on CLI 2.1.291 transcripts on 2026-10-07; every value is invented.

No program reads the person's typed words from a transcript (tests/one-home.test.sh § NO-READER), so no
fixture here holds a typed prompt.
