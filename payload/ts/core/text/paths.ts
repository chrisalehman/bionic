/** Whether a path goes up at some place, which hides the folder it means: behind a link, what goes up leads elsewhere than its text says. */
export const climbs = (path: string): boolean => path.split("/").includes("..");
export const isRooted = (path: string): boolean => path.startsWith("/");
/** A path in a folder, without the parts that say nothing. Its `..` stays: it leads back by where a link leads, and that is not in the text. */
export const pathIn = (folder: string, path: string): string => `/${(isRooted(path) ? path : `${folder}/${path}`).split("/").filter((part) => part !== "" && part !== ".").join("/")}`;
/** Every path a name may stand for, from each of these folders. Null where that is not known. */
export const pathsOf = (folders: readonly string[] | null, named: string): readonly string[] | null => (isRooted(named) ? [pathIn("/", named)] : folders?.map((folder) => pathIn(folder, named)) ?? null);
/** Whether a path lies under a folder, which does not lie under itself. Both are written from the same place. */
export const isUnder = (folder: string, path: string): boolean => path !== folder && path.startsWith(folder.endsWith("/") ? folder : `${folder}/`);
/** Whether a path is a folder or lies under it. */
export const isWithin = (folder: string, path: string): boolean => path === folder || isUnder(folder, path);
/** The last part of a path: the name of a file without its folders. Empty where the path ends in a slash. */
export const nameIn = (path: string): string => path.slice(path.lastIndexOf("/") + 1);
/** The path of a file that goes by its name alone where it lies in one folder. Any other goes by its path, and one at the top has a dot before it. */
export const goingBy = (named: string, folder: string): string => (named.includes("/") ? named.replace(/^(?:\.\/)+/, "") : `${folder}/${named}`);
/** The folder a whole path lies in, by its text. The top of the disk lies in itself. */
export const folderOf = (path: string): string => path.slice(0, path.lastIndexOf("/")) || "/";
/** A whole path with each `..` taken with the part before it, by its text alone: as a shell keeps its folder, and as a program does that hands the system no path that goes up. */
export const unfolded = (path: string): string => `/${path.split("/").reduce<readonly string[]>((kept, part) => (part === "" || part === "." ? kept : part === ".." ? kept.slice(0, -1) : [...kept, part]), []).join("/")}`;
