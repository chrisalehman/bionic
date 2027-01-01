// What an entry of the list hands its tool: the entry's own input, with each `${name}` or `${name.member}` in its texts replaced from
// the event. It is read in Claude Code's documentation and was tried for each kind of value.
import { isList, isObject, isText, type Members } from "./json.ts";

/** A text arrives as it is, what is not there as nothing, and anything else as its JSON. What was put in is not filled a second time. */
export function filledText(text: string, sent: Members): string {
  return text.replace(/\$\{([A-Za-z_]\w*(?:\.\w+)*)\}/g, (_, path: string) => {
    const found = path.split(".").reduce<unknown>((within, name) => (isObject(within) && Object.hasOwn(within, name) ? within[name] : undefined), sent);
    return found === undefined || found === null ? "" : isText(found) ? found : JSON.stringify(found);
  });
}

/** A value of an entry's input, its texts filled however deep they stand. */
export function filled(value: unknown, sent: Members): unknown {
  if (isText(value)) return filledText(value, sent);
  if (isList(value)) return value.map((one) => filled(one, sent));
  return isObject(value) ? Object.fromEntries(Object.entries(value).map(([name, one]) => [name, filled(one, sent)])) : value;
}
