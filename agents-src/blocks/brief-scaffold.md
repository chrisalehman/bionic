### Scaffold

```
Expected duration: <N> minutes
Expected artifact: <ONE path inside the repo, or a bare file name, e.g. .bionic/docs/record/<wave>/<name>.md>
Progress artifact: <path>  (tasks of 15 min or more)
Cadence: <N> min  (tasks of 15 min or more)
Done marker: <path>  # optional
Subprocess claim: <process pattern>   # a backgrounded monitor, e.g. gh run watch — optional
Files: <every path the task may create or edit>  # a reviewer lists its records here, one per question, its artifact among them; a researcher or test-runner omits it
Questions: <q>[, <q>]  # reviewer roles only
Row: <id>  # the plan task a writing agent runs; the integrate task runs mcp__plugin_bionic_core__release_write-part
Lands-by: mcp__plugin_bionic_core__landing_submit {"task": "<id>"}  # last act; answers QUEUED
Lands-red: <suite> until <ext:slug | approval:name>  # optional
Red-evidence: <path under record/>  # with Lands-red:
Deliverable-waiver: <reason>  # only for a report returned by message
```
