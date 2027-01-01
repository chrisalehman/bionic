/** Whether a path goes up at some place, which hides the folder it means: behind a link, what goes up leads elsewhere than its text says. */
export const climbs = (path: string): boolean => path.split("/").includes("..");
/** The last part of a path: the name of a file without its folders. Empty where the path ends in a slash. */
export const nameIn = (path: string): string => path.slice(path.lastIndexOf("/") + 1);
