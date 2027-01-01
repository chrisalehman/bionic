// The files of the system: what may be removed, and which places are protected.
import "./preload.ts";
import { loadSections } from "./load-sections.ts";

await loadSections(import.meta.path);
