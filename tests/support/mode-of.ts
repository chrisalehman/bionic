import { lstatSync } from "node:fs";

/** The mode of what stands at a path, as `chmod` takes it. A link's own, and not that of what it points at. */
export const modeOf = (path: string): string => (lstatSync(path).mode & 0o7777).toString(8);
