// The one list of the domain's modules. It imports nothing, so that a test that needs the order loads no recording of the shell with it.

/** The modules of the domain that hold rules, in the order they are built. */
export const MODULES = ["shell-command", "plan", "run", "agents", "evidence", "admission", "steps", "landing", "permissions", "install", "report", "monitor", "close-out"] as const;
