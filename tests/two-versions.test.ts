// This version beside what a 2.x version left in a project and on a machine.
import "./preload.ts";
import { loadSections } from "./load-sections.ts";

await loadSections(import.meta.path);
