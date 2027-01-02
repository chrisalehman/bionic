// A document of a run that outlives it: a copy of it in the project's own folder of documents, which git tracks.
import { chooses, refuses } from "../../core/rule.ts";
import { nameIn } from "../../core/text/paths.ts";
import { PLAN_ENDING } from "../plan/documents.ts";
import { isEpics } from "./archive.ts";

/** Each kind's folder. */
const FOLDERS = { adr: "adrs", design: "designs", requirement: "requirements" } as const;
export type LastingKind = keyof typeof FOLDERS;
interface LastingDocument {
  readonly as: LastingKind;
  /** In the folder of the run's documents, or its whole path where it lies elsewhere. It is where the file lies, so no link is in it and it does not go up. */
  readonly path: string;
  /** The folder the project keeps its lasting documents in, by its configuration. */
  readonly project: string;
}

const isDecision = (name: string): boolean => /^adr-.*\.md$/.test(name);
const isRequirement = (name: string): boolean => name.endsWith(".requirements.md");
const IS_NAMED: { readonly [Kind in LastingKind]: (name: string) => boolean } = {
  adr: isDecision, requirement: isRequirement, design: (name) => !name.startsWith("adr-") && !isRequirement(name),
};
type NotLasting = "no-file" | "plan" | "not-markdown" | "of-a-run" | "other-name" | "own-folder";
function whyNot({ as, path, project, isThere }: LastingDocument & { readonly isThere: boolean }): NotLasting | null {
  const name = nameIn(path);
  if (!isThere) return "no-file";
  if (name.endsWith(PLAN_ENDING)) return "plan";
  if (!name.endsWith(".md")) return "not-markdown";
  if (/^(?:plans|record)\//.test(path)) return "of-a-run";
  if (!IS_NAMED[as](name)) return "other-name";
  return project.split("/").includes(".bionic") ? "own-folder" : null;
}
export const documentIsALastingOne = refuses({
  name: "document-is-a-lasting-one",
  decides: "A record of a decision, a design and requirements outlive their run, each under the name of its kind. A plan, a log and a page of a run's record do not, and nothing is kept in bionic's own folder, which git does not track.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: (document: LastingDocument & { readonly isThere: boolean }): { readonly path: string; readonly as: string; readonly why: NotLasting; readonly into: string } | null => {
    const why = whyNot(document);
    return why === null ? null : { path: document.path, as: document.as, why, into: document.project };
  },
});
export const placeOfALastingDocument = chooses({
  name: "place-of-a-lasting-document",
  decides: "A lasting document lies in the folder of its kind under a name without the wave or the epic it was made in. One that is an epic's own is named for the epic's folder.",
  appliesTo: "tool",
  decide: ({ as, path, project }: LastingDocument): string => {
    const [name, folder = ""] = [nameIn(path), path.split("/").at(-2)];
    const whole = isEpics(name) ? `${folder}${name.slice("epic".length)}` : name;
    return `${project}/${FOLDERS[as]}/${whole.replace(/^(?:wave|epic)-[0-9]+-(?=.)/, "")}`;
  },
});

export const lastingDocumentRules = [documentIsALastingOne, placeOfALastingDocument] as const;
