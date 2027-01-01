/** Whether a path goes up at some place, which hides the folder it means: behind a link, what goes up leads elsewhere than its text says. */
export const climbs = (path: string): boolean => path.split("/").includes("..");
export const isRooted = (path: string): boolean => path.startsWith("/");
/** A path in a folder, without the parts that say nothing. Its `..` stays: it leads back by where a link leads, and that is not in the text. */
export const pathIn = (folder: string, path: string): string => `/${(isRooted(path) ? path : `${folder}/${path}`).split("/").filter((part) => part !== "" && part !== ".").join("/")}`;
/** Every path a name may stand for, from each of these folders. Null where that is not known. */
export const pathsOf = (folders: readonly string[] | null, named: string): readonly string[] | null => (isRooted(named) ? [pathIn("/", named)] : folders?.map((folder) => pathIn(folder, named)) ?? null);
/** The last part of a path: the name of a file without its folders. Empty where the path ends in a slash. */
export const nameIn = (path: string): string => path.slice(path.lastIndexOf("/") + 1);
