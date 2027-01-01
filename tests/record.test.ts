// The recorder of the shell's answers, tools/record: that one command makes the recordings of the named commit, and that two makings
// are the same but for the listed fields. Two old test files stand for all of them: log.test.sh, whose calls hold no field of the list,
// and doctor.test.sh, whose do.
import "./preload.ts";
import { loadSections } from "./load-sections.ts";

await loadSections(import.meta.path);
