// What the principal is shown of a document before they are asked about it, in the document's own words. It is read from the text their yes
// is bound to, so what they saw and what they approve are one.
import { sectionTitled, entriesUnder, bulletsUnder, partsNamed, requirementsIn } from "../domain/plan/documents.ts";
import { criteriaOf, criteriaRows } from "../domain/plan/criteria.ts";
import { readPlan, soundOf } from "../domain/plan/reader.ts";
import { tasksTable } from "../domain/plan/tasks.ts";
import { growthOf, MEASURED } from "../domain/plan/sizes.ts";
import { type GivenOpinionOnAText, standingOpinion } from "../domain/steps/opinions.ts";
import { opinionsOn } from "../domain/steps/recorded-decisions.ts";
import { sum } from "../core/numbers.ts";
import { type WrittenDocument } from "../formats/documents/written-document.ts";
import type { DeclaredMessage } from "../messages/message.ts";
import { type DocumentToPut, readWithADesign } from "./approved-documents.ts";

const goalOf = (document: WrittenDocument): readonly string[] => { const goal = sectionTitled(document, "Goal"); return goal === null ? [] : entriesUnder(document, goal); };
/** The bullets of the parts of a page with this name. */
const pointsOf = (document: WrittenDocument, name: RegExp): readonly string[] => partsNamed(document, name).flatMap((part) => bulletsUnder(document, part));

/** `given` is the second opinion that was had just now, where the run was read before it. */
export async function factsOf(doc: DocumentToPut, given: GivenOpinionOnAText | null = null): Promise<DeclaredMessage> {
  const { of, document, design, files: [file = ""], under: { run } } = doc;
  const goal = goalOf(document);
  switch (of) {
    case "step0": {
      const { stated } = document.head;
      return { message: "facts-of-configuration", facts: { files: doc.files, goal, settings: stated.map(({ key }) => key), values: stated.map(({ words }) => words), chosen: run.settings.map(({ setting }) => setting), as: run.settings.map(({ value }) => value) } };
    }
    case "step1": {
      const requirements = requirementsIn(document);
      const out = sectionTitled(document, "Not Doing", "Not doing");
      return {
        message: "facts-of-requirements",
        facts: {
          file, goal, requirements: requirements.map(({ id }) => titleOf(document, id)), from: requirements.map(({ provenance }) => provenance ?? ""), notDoing: out === null ? [] : entriesUnder(document, out),
        },
      };
    }
    case "step2": {
      const rows = criteriaRows(document);
      const opinion = given ?? standingOpinion(opinionsOn("design", run), (await readWithADesign(doc)).map(({ digest }) => digest));
      return {
        message: "facts-of-design",
        facts: {
          file, goal, decisions: pointsOf(document, /Component boundaries/), records: pointsOf(document, /ADR pointers/), criteria: rows.map(({ cell }) => cell("criterion")), types: rows.map(({ cell }) => cell("test-type")), tests: rows.map(({ cell }) => cell("test")),
          opinion: opinion === null ? "none" : opinion.keptBecause === null ? opinion.result : "kept-over", reason: opinion?.reason ?? "", kept: opinion?.keptBecause ?? "",
        },
      };
    }
    case "plan": {
      const { tasks, header } = soundOf(readPlan(document));
      const unread = (tasksTable(document)?.rows ?? []).filter(({ cell }) => ![...tasks.keys()].some((id) => id === cell("id"))).map(({ cell }) => `${cell("id")}: ${cell("task")}`);
      const all = [...tasks.values()];
      const words = all.map(({ does }) => does);
      const values = document.head.values;
      return {
        message: "facts-of-plan",
        facts: {
          file, goal, tasks: all.map(({ id }) => id), does: words, kinds: all.map(({ kind }) => kind), steps: all.map(({ step }) => String(step)), minutes: all.map(({ minutes }) => (minutes === null ? "" : String(minutes))), serves: all.map(({ serves }) => serves.join(", ")),
          unread, inAll: sum(all.map(({ minutes }) => minutes ?? 0)), grows: [...MEASURED], by: MEASURED.map((measured) => String(growthOf(measured, words).net)), criteria: criteriaOf({ plan: document, design }).length,
          walk: header.walk ?? "", rigor: header.rigor ?? "", regression: document.head.stated.find(({ key }) => key === "regression")?.words ?? "", fixes: values["fix-forecast"] ?? "",
        },
      };
    }
  }
}
const titleOf = (document: WrittenDocument, id: string): string => document.sections.find(({ title }) => title === id || title.startsWith(`${id} `))?.title ?? id;
