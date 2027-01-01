// The plugin's own declaration, `.claude-plugin/plugin.json`, as far as bionic reads it: the version the plugin was released under.
import { type Contents, textOf } from "../format.ts";
import { isObject } from "../shape.ts";

/** The path of it, from the plugin's folder. */
export const PLUGIN_DECLARATION = ".claude-plugin/plugin.json";

/** One word, since it is shown in a line of text. */
const isVersion = (found: unknown): found is string => typeof found === "string" && /^[\w.+-]{1,100}$/.test(found);

/** The version it names, and null where it names none or cannot be read: a person who asks is then told that it is unknown. */
export function versionIn(contents: Contents<unknown>): string | null {
  const text = contents.ok && contents.value !== null ? textOf(contents.value) : null;
  if (text === null) return null;
  try {
    const declared = JSON.parse(text) as unknown;
    const version = isObject(declared) ? declared["version"] : null;
    return isVersion(version) ? version : null;
  } catch {
    return null;
  }
}
