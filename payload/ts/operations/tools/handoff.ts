// Writing the page another session goes on from: what the session wrote is taken as items, where the work stands is read, and the page is
// put in the folder of handoffs. Then the run's record is told of the page, so that the run leads to it.
import { consult } from "../../core/consult.ts";
import { failed, type Result, succeeded } from "../../core/result.ts";
import { nameIn, pathIn } from "../../core/text/paths.ts";
import type { Timestamp } from "../../core/time.ts";
import {
  findingNamesItsSource, HANDOFF_HEADINGS, handoffHasAPlaceOfItsOwn, handoffNamesTheRunsStep, itemsOfAHandoff, linesOfASummary, nameOfAHandoff, pageOfAHandoff, type WrittenPart,
} from "../../domain/close-out/handoff.ts";
import type { Step } from "../../domain/plan/types.ts";
import { callHasAnOpenRun, runCanBeRead, runOfACall } from "../../domain/run/rules.ts";
import { notKept } from "../../formats/change.ts";
import { renderedDocument } from "../../formats/documents/rendered-document.ts";
import { write } from "../../formats/format.ts";
import { handoffItems, handoffPage, handoffSummary } from "../../messages/rules/close-out.ts";
import { RULINGS_LISTED, stateOfAHandoff } from "../../messages/tell/handoff.ts";
import { localTime } from "../../system/clock.ts";
import { readEnvironment } from "../../system/environment.ts";
import { makeDocumentFolder, replaceFile, type Unwritten } from "../../system/files.ts";
import { standing } from "../../system/paths.ts";
import { PASS_OVER } from "../../system/store.ts";
import { type Called, did, not, openedIn, type Said, type ToolAnswer } from "../caller.ts";
import { checkoutOf, known, projectOf } from "../checkout.ts";
import { documentsOf } from "../plan-written.ts";
import { addToRun, runNamed, runsOf } from "../runs.ts";
import { sessionOf } from "../sessions.ts";
import { type RunToHand, stateToHand } from "./handoff-state.ts";

const STEP = [handoffNamesTheRunsStep] as const;
const PLACE = [handoffHasAPlaceOfItsOwn] as const;
const OPEN_RUN = [callHasAnOpenRun] as const;
const READ_RUN = [runCanBeRead] as const;

export interface ToHand {
  readonly purpose: string | null;
  readonly sections: readonly WrittenPart[];
}
export async function writeHandoff({ purpose, sections }: ToHand, called: Called): Promise<ToolAnswer> {
  const { clock, store, caller: { session }, call } = called;
  const project = projectOf(readEnvironment());
  if (!project.ok) throw new Error(`the project is not known: ${project.error.name}`);
  const checkout = checkoutOf(project.value);
  const of = await runToHand(called);
  if (!of.ok) return of.error;
  const run = of.value;
  const step = run?.state.closed === null ? run.state.step : null;
  const wrong = consult(STEP, { step, written: sections }, openedIn(STEP, called), "never");
  if (wrong.length > 0) return not(...wrong);

  const at = clock.now();
  const state = await stateToHand({ session, run, checkout, now: at, store });
  const { day } = localTime(at);
  const name = nameOfAHandoff.decide({ day, run: run?.state.run ?? null, purpose: purpose ?? "", branch: state.folder.is === "read" ? state.folder.branch : null });
  const folder = pathIn(documentsOf(checkout), "record/handoffs");
  const path = pathIn(folder, name);
  const taken = consult(PLACE, { path, stands: standsAt(path), isFolderALink: standsAt(folder) === "link" }, openedIn(PLACE, called), "never");
  if (taken.length > 0) return not(...taken);

  const isRuled = run !== null && [...run.state.decisions.values()].some(({ ruled }) => ruled !== null);
  const page = pageOfAHandoff.decide({ from: session, at, run: run?.state.run ?? null, purpose: purpose ?? "", state: stateOfAHandoff(state), written: partsOfThePage(sections, { step, isRuled }) });
  const body = handoffPage(page, { project: nameIn(checkout.main), path, written: written(at) });
  const text = write(renderedDocument, { head: { document: "handoff", run: page.run }, body });
  const fault = await put(text, { folder, path, main: checkout.main });
  if (fault !== null) return not({ message: "handoff-not-written", facts: { page: path, why: fault.code } });

  const says: Said = { message: "handoff-written", facts: { last: body.trimEnd().split("\n").at(-1) ?? path } };
  if (page.run === null) return did(says);
  // The page is there and can be gone on from, so what fails from here on is told and undoes nothing.
  const why = notKept(await addToRun(page.run, session, { kind: "handoff-written", page: path }, called, call));
  return why === null ? did(says) : did(says, { message: "handoff-not-recorded", facts: { page: path, run: page.run, why } });
}
const written = (at: Timestamp): string => { const { weekday, time } = localTime(at); return `${weekday} ${time}`; };

/**
 * The run of the session that writes, and null where it has none to hand on: it directs none, or the one it had was given up. A run that
 * cannot be read is no missing one, and a page that says so would send the next session away from it.
 */
async function runToHand(called: Called): Promise<Result<RunToHand | null, ToolAnswer>> {
  const { caller: { session, run: own }, store } = called;
  const last = own ?? (await sessionOf(session, store)).plan?.run ?? null;
  if (own === null) {
    const { runs } = await runsOf(store);
    const of = runOfACall.decide({ by: "session", session, last, runs });
    if (of.found === "several") return failed(not(...consult(OPEN_RUN, { of, runs }, openedIn(OPEN_RUN, called), "never")));
  }
  const found = last === null ? { is: "none" } as const : await runNamed(last, store);
  if (found.is === "none") return succeeded(null);
  const unread = found.is === "not-read" ? found.reading : found.run.closed === null && found.plan === null ? { run: found.run.run, record: "read", plan: "absent" } as const : null;
  if (unread !== null) return failed(not(...consult(READ_RUN, unread, openedIn(READ_RUN, called), "never")));
  if (found.is !== "read" || found.run.orchestrator !== session || found.run.closed?.how === "abandoned") return succeeded(null);
  return succeeded({ state: found.run, plan: found.plan });
}

/** What the session wrote, heading by heading, as it is to stand on the page. */
function partsOfThePage(sections: readonly WrittenPart[], { step, isRuled }: { readonly step: Step | null; readonly isRuled: boolean }): readonly WrittenPart[] {
  return HANDOFF_HEADINGS.flatMap((heading): readonly WrittenPart[] => {
    const items = sections.filter((one) => one.heading === heading).flatMap((one) => itemsOfAHandoff.decide(one));
    if (heading === "summary") return [{ heading, text: handoffSummary(linesOfASummary.decide(items), step) }];
    const own = items.length === 0 ? [] : [{ heading, text: handoffItems(heading, items.map((item) => ({ item, isSourced: findingNamesItsSource.decide(item) }))) }];
    return heading === "decisions" && isRuled ? [...own, { heading, text: RULINGS_LISTED }] : own;
  });
}

// ---- its place

function standsAt(path: string): Parameters<typeof handoffHasAPlaceOfItsOwn.decide>[0]["stands"] {
  const there = known(standing(path));
  return there === null ? "nothing" : there.isSymbolicLink() ? "link" : there.isDirectory() ? "folder" : "file";
}
/** A page says what a person is at and is for the one who goes on with it, so git never takes one up, whatever the project keeps of its documents. */
async function put(text: string, { folder, path, main }: { readonly folder: string; readonly path: string; readonly main: string }): Promise<Unwritten | null> {
  const made = await makeDocumentFolder(folder, main);
  if (!made.ok) return made.error;
  const ignore = pathIn(folder, ".gitignore");
  const ignored = standsAt(ignore) === "nothing" ? await replaceFile(ignore, PASS_OVER) : null;
  if (ignored?.ok === false) return ignored.error;
  const page = await replaceFile(path, text);
  return page.ok ? null : page.error;
}
