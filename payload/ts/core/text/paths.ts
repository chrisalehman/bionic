/** Whether a path goes up at some place, which hides the folder it means: behind a link, what goes up leads elsewhere than its text says. */
export const climbs = (path: string): boolean => path.split("/").includes("..");
