// Whole runs, driven from configuration through the stub of Claude Code alone.
import "./preload.ts";
import { loadSections } from "./load-sections.ts";

await loadSections(import.meta.path);
