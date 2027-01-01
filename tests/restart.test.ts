// The core ended and started again at any moment, and what is due after it.
import "./preload.ts";
import { loadSections } from "./load-sections.ts";

await loadSections(import.meta.path);
