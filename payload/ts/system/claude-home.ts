// The principal's own files in their home and in Claude Code's folder, which are no folder of bionic's and hold what others wrote. So one
// is written only where it lies in a home that was handed in, wherever its links lead, and only over the very text that was read of it.
import { constants } from "node:fs";
import { access, lstat, readdir } from "node:fs/promises";
import { dirname, isAbsolute, join } from "node:path";
import { failed, type Result, succeeded } from "../core/result.ts";
import { makeFoldersAbove, readText, replaceFile } from "./files.ts";
import { holds, resolved, standing, type Unread, whereThere } from "./paths.ts";

/** The two folders a file of the principal's may be written in. Claude Code's own may lie outside the home. */
export interface Homes {
  readonly home: string;
  readonly claudeHome: string;
}

// ---- reading

/** What stands at the path of a file of the principal's. One is no text where it holds a NUL, or bytes that are no UTF-8. */
export type PrincipalsFile =
  | { readonly is: "absent" }
  | { readonly is: "text"; readonly text: string; readonly writable: boolean }
  | { readonly is: "no-text"; readonly why: "link-to-nothing" | "link-to-a-folder" | "folder" | "no-regular-file" | "no-permission" | "not-text" };

type NoText = Extract<PrincipalsFile, { readonly is: "no-text" }>;
const noText = (why: NoText["why"]): NoText => ({ is: "no-text", why });
const LOCKED = new Set(["EACCES", "EPERM"]);
const ofCode = (code: string): NoText => noText(LOCKED.has(code) ? "no-permission" : "no-regular-file");

/** What stands there, by where its links lead. What is no regular file is not opened, since a pipe would be waited for. */
export async function principalsFile(path: string): Promise<PrincipalsFile> {
  const named = standing(path);
  if (!named.ok) return ofCode(named.error.code);
  if (named.value === null) return { is: "absent" };
  const isLink = named.value.isSymbolicLink();
  const real = resolved(path);
  if (!real.ok) return LOCKED.has(real.error.code) ? noText("no-permission") : noText("link-to-nothing");
  const there = standing(real.value);
  if (!there.ok) return ofCode(there.error.code);
  if (there.value === null) return noText("link-to-nothing");
  if (there.value.isDirectory()) return noText(isLink ? "link-to-a-folder" : "folder");
  if (!there.value.isFile()) return noText("no-regular-file");
  const text = await readText(real.value);
  if (!text.ok) return text.error.code === "not-text" ? noText("not-text") : ofCode(text.error.code);
  if (text.value === null) return { is: "absent" };
  return text.value.includes("\0") ? noText("not-text") : { is: "text", text: text.value, writable: await isWritable(real.value) };
}
const isWritable = (path: string): Promise<boolean> => access(path, constants.W_OK).then(() => true, () => false);

/** The names of the folders in a folder, the one that was changed last first. None where it is not there. */
export async function foldersIn(folder: string): Promise<Result<readonly string[], Unread>> {
  const names = await whereThere(folder, (at) => readdir(at));
  if (!names.ok) return names;
  const found = await Promise.all((names.value ?? []).map(async (name) => ({ name, there: await whereThere(join(folder, name), (at) => lstat(at)) })));
  const unread = found.map(({ there }) => there).find((there) => !there.ok);
  if (unread?.ok === false) return unread;
  return succeeded(found.flatMap(({ name, there }) => (there.ok && there.value?.isDirectory() === true ? [{ name, changed: there.value.mtimeMs }] : []))
    .toSorted((a, b) => b.changed - a.changed).map(({ name }) => name));
}

// ---- writing

/** The text that was read of a file, null where none was there, and the one that takes its place. */
export interface NewText {
  readonly was: string | null;
  readonly becomes: string;
}
export type NotPut =
  /** It lies, or its links lead, outside both homes. */
  | { readonly path: string; readonly why: "outside" }
  /** What stands there is no longer what was read. */
  | { readonly path: string; readonly why: "changed" }
  | { readonly path: string; readonly why: "unwritten"; readonly code: string };

/** Puts a text in the place of the one that was read, with the folders above it where they are not there. */
export async function putPrincipalsFile(homes: Homes, path: string, { was, becomes }: NewText): Promise<Result<"written", NotPut>> {
  const home = homeOf(homes, path);
  if (home === null) return failed({ path, why: "outside" });
  const now = await principalsFile(path);
  if (now.is === "no-text" || (now.is === "text" ? now.text : null) !== was) return failed({ path, why: "changed" });
  const made = await makeFoldersAbove(path, home);
  const put = made.ok ? await replaceFile(path, becomes) : made;
  return put.ok ? put : failed({ path, why: "unwritten", code: put.error.code });
}

/** The home a path leads into, or null. A home that is no whole path, or is the top of the disk, would hold everything and so holds nothing. */
function homeOf({ home, claudeHome }: Homes, path: string): string | null {
  const real = isAbsolute(path) ? resolved(path) : null;
  if (real?.ok !== true) return null;
  return [home, claudeHome].find((one) => {
    const place = isAbsolute(one) ? resolved(one) : null;
    return place?.ok === true && place.value !== dirname(place.value) && place.value !== real.value && holds(place.value, real.value);
  }) ?? null;
}
