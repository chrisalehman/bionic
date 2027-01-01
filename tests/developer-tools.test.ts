// The developer's own tools: the release check, the landing and the renderer of the pages.
import "./preload.ts";
import { loadSections } from "./load-sections.ts";

await loadSections(import.meta.path);
