// The changes of the principal's own files, carried out: Claude Code's settings and its list of plugins, the text between bionic's marks
// in two files, and the layout of the status line. Each file is read again as its change comes, and everything else in it stays.
import { failed, type Result, succeeded } from "../core/result.ts";
import { nameIn } from "../core/text/paths.ts";
import type { Timestamp } from "../core/time.ts";
import { type Marks, withoutOurs, withOurs } from "../domain/install/marked-text.ts";
import { type ChangedPlaces, placeOf } from "../domain/install/shown.ts";
import { clearText } from "../domain/install/text-files.ts";
import type { ChangedFile, SetupChange } from "../domain/install/types.ts";
import { type Members, withMember, withOneMore } from "../formats/others-object.ts";
import { type NewText, principalsFile, putPrincipalsFile } from "../system/claude-home.ts";
import { MARKS } from "../system/earlier-version.ts";
import type { Clock } from "../system/clock.ts";
import { commitInCatalog, fileWithMarks, objectAt, type Places, shippedLayout } from "./machine-found.ts";

/** What of a change is made in a file of the principal's. */
export type FileChange = Extract<SetupChange, { readonly changes: "claude-setting" | "marked-text" | "plugin-list" | "status-line-layout" }>;
export const isFileChange = (change: SetupChange): change is FileChange => !["program", "notifications", "folder-goes"].includes(change.changes);

/** Why a file was left as it is. `answer` is what the system said, and empty text where it said nothing. */
export interface NotChanged {
  readonly path: string;
  readonly why: "not-settings" | "not-clear" | "outside" | "changed" | "unwritten" | "no-layout";
  readonly answer: string;
}
type Text = NewText | { readonly was: null; readonly becomes: null };
type NewTextOf = Result<Text, NotChanged["why"]>;
/** There is nothing to change, be the file there or not. */
const AS_IT_IS: Text = { was: null, becomes: null };

/** Makes each change in its order, and stops at the first that could not be made. What was made before it stands. */
export async function changeFiles(changes: readonly FileChange[], places: Places & ChangedPlaces, clock: Clock): Promise<Result<readonly string[], NotChanged>> {
  const written: string[] = [];
  for (const change of changes) {
    const path = placeOf(change, places);
    const text = await newTextOf(change, path, places, clock.now());
    if (!text.ok) return failed({ path, why: text.error, answer: "" });
    const { was, becomes } = text.value;
    if (becomes !== null && was !== becomes) {
      const put = await putPrincipalsFile(places, path, { was, becomes });
      if (!put.ok) return failed({ path, why: put.error.why, answer: "code" in put.error ? put.error.code : "" });
    }
    if (!written.includes(path)) written.push(path);
  }
  return succeeded(written);
}

async function newTextOf(change: FileChange, path: string, places: Places, now: Timestamp): Promise<NewTextOf> {
  switch (change.changes) {
    case "claude-setting": return inObject(path, (text) => withMember(text, change.member, change.to));
    case "plugin-list": {
      const entry = await listEntry(change, places, now);
      return inObject(path, (text, holds) => listedAgain(text, holds, change.plugin, entry));
    }
    case "marked-text": return betweenMarks(path, MARKS_OF[change.file], change.to);
    case "status-line-layout": {
      const [shipped, there] = [await principalsFile(shippedLayout(places)), await principalsFile(path)];
      if (shipped.is !== "text") return failed("no-layout");
      return there.is === "no-text" ? failed("not-clear") : succeeded({ was: there.is === "text" ? there.text : null, becomes: shipped.text });
    }
  }
}

// ---- a file that holds an object

/** What is changed where no file is there yet. */
const EMPTY = "{}\n";
async function inObject(path: string, change: (text: string, holds: Members) => string | null): Promise<NewTextOf> {
  const file = await objectAt(path);
  const before = file?.text ?? EMPTY;
  const becomes = file === null ? null : change(before, file.holds);
  if (file === null || becomes === null) return failed("not-settings");
  return succeeded(becomes === before ? AS_IT_IS : { was: file.text, becomes });
}

/** The entry Claude Code's own install would write, with the commit the catalog names, where it names one. */
async function listEntry({ plugin, copy }: Extract<FileChange, { readonly changes: "plugin-list" }>, places: Places, now: Timestamp): Promise<Members> {
  const commit = await commitInCatalog(places, plugin);
  return { scope: "user", installPath: copy, version: nameIn(copy), installedAt: now, lastUpdated: now, ...(commit === null ? {} : { gitCommitSha: commit }) };
}
function listedAgain(text: string, holds: Members, plugin: string, entry: Members): string | null {
  const numbered = Object.hasOwn(holds, "version") ? text : withMember(text, ["version"], 2);
  return numbered === null ? null : withOneMore(numbered, ["plugins", plugin], entry);
}

// ---- the text between two marks

const MARKS_OF: Readonly<Record<ChangedFile, Marks>> = { "shell-start": MARKS.shellStart, "instructions": MARKS.instructions };
async function betweenMarks(path: string, marks: Marks, to: string | null): Promise<NewTextOf> {
  const [file, { file: marked }] = [await principalsFile(path), await fileWithMarks(path, marks)];
  const text = clearText(marked);
  if (file.is === "no-text" || text === null) return failed("not-clear");
  const was = file.is === "text" ? file.text : null;
  // No empty line is put above the marks, so one that stands there is the principal's.
  if (to === null) return succeeded(text.found === "one" ? { was, becomes: withoutOurs(text, "theirs") } : AS_IT_IS);
  return succeeded({ was, becomes: withOurs(text, marks, to) });
}
