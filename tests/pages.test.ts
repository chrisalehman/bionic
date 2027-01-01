// The pages Claude reads: their names, their calls and what they promise.
import "./preload.ts";
import { loadSections } from "./load-sections.ts";

await loadSections(import.meta.path);
