// The rule on a database. It looks for the words of a statement anywhere in a command that names a database's client, whoever they are
// for: a statement may come to the client by any of its options, by a pipe or in a file the command writes.
import type { RawText } from "../../core/calls.ts";
import { refuses } from "../../core/rule.ts";

const CLIENT = /(?:psql|mysql|sqlite3|mongosh|clickhouse-client|cqlsh|cockroach sql|pg_|mariadb)\b|mongo /i;
const DROPS = /DROP\s+(?:TABLE|DATABASE|SCHEMA|INDEX|COLLECTION|VIEW|FUNCTION|TRIGGER|PROCEDURE|SEQUENCE|TYPE)/i;
const TRUNCATES = /TRUNCATE\s/i;
/** What stands in one statement on one line. */
const statements = (text: string): readonly string[] => text.split(/[;\n]/);
const deletesAll = (statement: string): boolean => /DELETE\s+FROM\s/i.test(statement) && !/DELETE\s+FROM\s+\S+\s+WHERE\s/i.test(statement);
function altersByDrop(line: string): boolean {
  const from = line.search(/ALTER\s+TABLE\s/i);
  return from >= 0 && /DROP\s/i.test(line.slice(from));
}
const WIPES = /\.drop\(\)|\.dropDatabase\(\)|\.deleteMany\(\s*\{\s*\}\s*\)/i;
/** A statement that is fed to a client, or stands in a text that is fed to some program. */
const FEEDS = /\|\s*(?:psql|mysql|sqlite3|mongosh)|<< /i;
const FED = /DROP\s+(?:TABLE|DATABASE|SCHEMA|VIEW|FUNCTION|TRIGGER|PROCEDURE)|TRUNCATE\s/i;

type Destroys = { readonly does: "drops" | "truncates" | "deletes-all" | "alters-by-drop" | "wipes-collection" | "feeds" };
export const noDestructiveDatabaseStatement = refuses({
  name: "no-destructive-database-statement",
  decides: "No command drops a part of a database or empties a table of it: a migration is run by the principal, and a delete says which rows.",
  appliesTo: "shell-command", override: "allowed", measuredAfresh: [],
  decide: ({ raw }: RawText): Destroys | null => {
    if (CLIENT.test(raw)) {
      if (DROPS.test(raw)) return { does: "drops" };
      if (TRUNCATES.test(raw)) return { does: "truncates" };
      if (statements(raw).some(deletesAll)) return { does: "deletes-all" };
      if (raw.split("\n").some(altersByDrop)) return { does: "alters-by-drop" };
      if (WIPES.test(raw)) return { does: "wipes-collection" };
    }
    return FED.test(raw) && FEEDS.test(raw) ? { does: "feeds" } : null;
  },
});

export const databaseRules = [noDestructiveDatabaseStatement] as const;
