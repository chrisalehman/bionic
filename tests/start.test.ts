// The start of the core: on a bare machine, after an update, and where it cannot run.
import "./preload.ts";
import { loadSections } from "./load-sections.ts";

await loadSections(import.meta.path);
