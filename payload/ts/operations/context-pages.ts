// The pages of the plugin that an agent is told at its start, as they stand in its folder. What is asked of an agent by one of them is read
// from that page too, so no list of it stands beside it.
import type { Page } from "../domain/agents/at-start.ts";
import { readEnvironment } from "../system/environment.ts";
import { readText } from "../system/files.ts";

/** One of the pages an agent is told at its start. */
export interface PageText {
  readonly page: Page;
  readonly path: string;
  readonly text: string;
}
/** It throws where a page cannot be read: an agent is then never told less than it is meant to know. */
export async function textsOf(pages: readonly Page[]): Promise<readonly PageText[]> {
  const { plugin } = readEnvironment();
  if (!plugin.ok) throw new Error(`the plugin's folder is not known: ${plugin.error.why}`);
  return Promise.all(pages.map(async (page) => {
    const path = `${plugin.value}/context/${page}.md`;
    const text = await readText(path);
    if (!text.ok || text.value === null) throw new Error(`the page ${path} was not read: ${text.ok ? "absent" : text.error.code}`);
    return { page, path, text: text.value };
  }));
}
