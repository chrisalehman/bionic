// By how much a commit makes the text longer that every session of bionic's is given. Only bionic's own source holds that text, so in any
// other project it does not grow. What a command puts into its commit is not there yet as the command is judged, so what it takes from the
// disk is measured there. Where its words do not say whether a file is taken, the longer of the two counts.
import { isRooted, isWithin, pathIn, unfolded } from "../core/text/paths.ts";
import type { Commit as TypedCommit, Staging } from "../domain/shell-command/types.ts";
import type { FactsOfAStep } from "../domain/steps/conditions.ts";
import { COMMANDS, type GitCommand, type SizedFile } from "../system/git.ts";
import { resolved, standing } from "../system/paths.ts";
import { known } from "./checkout.ts";
import { askOrThrow } from "./git-answers.ts";

/** The text a session or an agent is given, from the top of bionic's source. A `*` stands for a part of one name. */
export const LOADED_TEXT = [
  "skills/canonical-sdlc/SKILL.md", "skills/canonical-sdlc/steps/*.md", "skills/canonical-sdlc/dispatch.md", "skills/canonical-sdlc/operational-rules.md", "agents/*.md", "payload/context/*.md",
] as const;
const IS_LOADED = new RegExp(`^(?:${LOADED_TEXT.map((one) => one.replaceAll(".", "\\.").replaceAll("*", "[^/]*")).join("|")})$`);
/** A folder git names as new holds no file git tracks, and does not say which files it holds. */
const holdsLoaded = (folder: string): boolean => LOADED_TEXT.some((one) => one.startsWith(folder));

const MANIFEST = "payload/.claude-plugin/plugin.json";
const isBionics = (manifest: string): boolean => /"name"\s*:\s*"([^"]*)"/.exec(manifest)?.[1] === "bionic";

/**
 * The growth a commit brings with what its command stages. A merge in the worktree of a task is measured from the commit that is merged
 * in, since what the text grew by there was approved there.
 */
export async function loadedTextGrownBy({ git, stages }: TypedCommit, { ofTask }: { readonly ofTask: boolean }): Promise<FactsOfAStep["grown"]> {
  const folder = git.where.meant;
  const top = folder === null ? null : await said(COMMANDS.top(folder));
  const head = top === null ? null : await said(COMMANDS.commitAt(top, { name: "HEAD" }));
  const manifest = top === null || head === null ? null : await said(COMMANDS.fileAt(top, { commit: head, path: MANIFEST }));
  if (top === null || head === null || manifest === null || !isBionics(manifest.raw)) return NOTHING;

  const merged = ofTask ? await said(COMMANDS.commitAt(top, { name: "MERGE_HEAD" })) : null;
  const before = sizesOf(await answered(COMMANDS.sizesAt(top, { commit: merged ?? head })));
  const index = sizesOf(await answered(COMMANDS.sizesInIndex(top)));
  const unstaged = stages.length === 0 ? [] : (await answered(COMMANDS.status(top))).map(({ path }) => path);
  if (unstaged.some((path) => path.endsWith("/") && holdsLoaded(path))) throw new Error(`no file of a folder of ${top} is committed that holds text every session is given, so its length is not known`);

  const paths = [...new Set([...before.keys(), ...index.keys(), ...unstaged.filter((path) => IS_LOADED.test(path))])].toSorted();
  const sizes = paths.map((path) => ({ path, was: before.get(path) ?? 0, will: sizeThen({ path, top, stages, index }) }));
  const bytes = sizes.reduce((sum, { was, will }) => sum + will - was, 0);
  return bytes <= 0 ? NOTHING : { bytes, files: sizes.filter(({ was, will }) => will > was).map(({ path }) => path) };
}
const NOTHING: FactsOfAStep["grown"] = { bytes: 0, files: [] };

/** Without the answer nobody knows whether the text grows. git refuses where there is no repository, no commit or no such file. */
const said = <Gives>(command: GitCommand<Gives>): Promise<Gives | null> => askOrThrow(command, "how long the text is that every session is given");
async function answered<Gives>(command: GitCommand<Gives>): Promise<Gives> {
  const answer = await said(command);
  if (answer === null) throw new Error("git refused to say how long the text is that every session is given");
  return answer;
}
const sizesOf = (files: readonly SizedFile[]): ReadonlyMap<string, number> => new Map(files.filter(({ path }) => IS_LOADED.test(path)).map(({ path, bytes }) => [path, bytes]));

interface Committed {
  readonly path: string;
  readonly top: string;
  readonly stages: readonly Staging[];
  readonly index: ReadonlyMap<string, number>;
}
/** The size of a file in the commit: that of the index, or of the disk where the command takes it from there. */
function sizeThen({ path, top, stages, index }: Committed): number {
  const [staged, file] = [index.get(path) ?? 0, pathIn(top, path)];
  const takes = stages.map((one) => takenBy(one, { file, top, isTracked: index.has(path) }));
  if (takes.every((one) => one === "no")) return staged;
  const onDisk = known(standing(file))?.size ?? 0;
  return takes.includes("yes") ? onDisk : Math.max(staged, onDisk);
}

interface StagedFile {
  /** Its whole path. */
  readonly file: string;
  readonly top: string;
  readonly isTracked: boolean;
}
/** Whether a file is among what is staged, as far as the words say. */
function takenBy({ where, takes }: Staging, { file, top, isTracked }: StagedFile): "yes" | "no" | "perhaps" {
  const folder = where.meant === null ? null : known(resolved(where.meant));
  if (folder !== null && !isWithin(top, folder)) return "no";
  if (takes === "tracked") return folder === null ? "perhaps" : isTracked ? "yes" : "no";
  const named: string[] = [];
  let [all, trackedAlone, isOver] = [false, false, false];
  for (const word of takes) {
    if (word.is === "unread") return "perhaps";
    const { value } = word;
    if (isOver || !value.startsWith("-")) named.push(value);
    else if (value === "--") isOver = true;
    else if (/^(?:-[Avf]+|--all|--no-ignore-removal|--verbose|--force)$/.test(value)) all ||= /^(?:-[vf]*A|--all|--no-i)/.test(value);
    else if (/^(?:-u|--update)$/.test(value)) trackedAlone = true;
    else return "perhaps";
  }
  if (trackedAlone && !isTracked) return "no";
  if (named.length === 0) return !all && !trackedAlone ? "no" : folder === null ? "perhaps" : "yes";
  const covers = named.map((one) => (/^:|[*?[\\]/.test(one) || (folder === null && !isRooted(one)) ? "perhaps" : isWithin(unfolded(isRooted(one) ? one : `${folder ?? ""}/${one}`), file) ? "yes" : "no"));
  return covers.includes("yes") ? "yes" : covers.includes("perhaps") ? "perhaps" : "no";
}
