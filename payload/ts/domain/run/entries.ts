// What a record says of one kind: how every part of the domain reads the entries it asks for.
import type { EntryOf, Logged } from "./types.ts";

/** The entries of one kind, in the order of the record: when each was added, and what it says. */
export function entriesOfKind<Entry extends Logged, Kind extends Entry["entry"]["kind"]>(record: readonly Entry[], kind: Kind): readonly EntryOf<Entry, Kind>[] {
  const isOf = (entry: Entry["entry"]): entry is Extract<Entry["entry"], { readonly kind: Kind }> => entry.kind === kind;
  return record.flatMap(({ at, entry }) => {
    if (!isOf(entry)) return [];
    const { kind: _, ...says } = entry;
    return [{ at, ...says }];
  });
}
