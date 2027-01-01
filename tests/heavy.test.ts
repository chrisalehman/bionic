// Heavy commands: held until there is room, counted while they run, and read for evidence.
import "./preload.ts";
import { loadSections } from "./load-sections.ts";

await loadSections(import.meta.path);
