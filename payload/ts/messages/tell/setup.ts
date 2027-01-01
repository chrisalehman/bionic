// What setup's tools say, beside what a rule says.
import type { Wordings } from "../wording.ts";

export type Facts = {
  /** `version` is empty where the plugin's declaration names none. */
  readonly "setup-version": { readonly version: string; readonly folder: string };
  readonly "setup-version-no-folder": { readonly name: string };
};
export const wordings: Wordings<Facts> = {
  "setup-version": ({ version, folder }) => `bionic ${version === "" ? "of an unknown version" : version}. This session runs it, from ${folder}.`,
  "setup-version-no-folder": ({ name }) => `bionic: which version runs in this session is not known, because ${name} holds no whole path in its environment.`,
};
