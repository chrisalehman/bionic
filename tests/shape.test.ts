// What must hold of the source as text, whatever it does when it runs.
import "./preload.ts";
import { loadSections } from "./load-sections.ts";

await loadSections(import.meta.path);
