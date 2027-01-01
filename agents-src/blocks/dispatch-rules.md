- **Type your task's test run exactly as `mcp__plugin_bionic_core__task_show` gives it**, whole, in one call in the foreground.
- **A check that expects no match ends with `|| true`**: none found is exit 0.
- **Never end your turn with a command or external run (CI, background task) in flight**:
  watch it in the foreground.
- **A multi-step script goes in a workspace file**, run as `bash <file>`, never inline
  as `bash -c '…'`: the harness refuses some inline scripts.
