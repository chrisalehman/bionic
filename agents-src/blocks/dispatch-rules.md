- **Where `tests/run.sh` takes `--only`, use the door, all suites in one call**: `tests/run.sh --only a.test.sh b.test.sh`.
- **A check that expects no match ends with `|| true`**: none found is exit 0.
- **Never end your turn with a command or external run (CI, background task) in flight**:
  watch it in the foreground.
- **A multi-step script goes in a workspace file**, run as `bash <file>`, never inline
  as `bash -c '…'`: the platform refuses some inline scripts.
