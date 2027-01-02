// Where a plan and the documents beside it stand in a project.
import { pathIn } from "../core/text/paths.ts";
import type { Checkout } from "./checkout.ts";

/** The folder of a project's documents. */
export const documentsOf = ({ main }: Pick<Checkout, "main">): string => pathIn(main, ".bionic/docs");
/** The folders of the documents a run is made of, each in the folder of the documents. */
export const RUN_FOLDERS: readonly string[] = ["specs/", "plans/", "adrs/", "incidents/"];
/** Where a path in a document's head leads: into the folder of documents by the name of one of its folders, the record's among them, and otherwise into the project. */
export const pointedFrom = (pointer: string, project: Pick<Checkout, "main">): string =>
  pathIn([...RUN_FOLDERS, "record/"].some((one) => pointer.startsWith(one)) ? documentsOf(project) : project.main, pointer);
