// The folder gh is started in, which has to stay empty: gh runs git where it stands, so nothing may lie there that git would read.
// It is a place of the home store and no format, and no format may have its file in it.
import { fixedName } from "../../core/ids.ts";
import type { Place } from "../format.ts";

export const ghFolder: Place<never> = { in: "home-store", names: [fixedName("gh")] };
