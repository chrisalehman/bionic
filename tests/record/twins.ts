// The two recordings of one commit that the sections of tests/record.test.ts compare. They are made once for that test file, so
// nothing but its sections may take them from here.
import { beforeAll } from "bun:test";
import { RECORD, workshop } from "./recorder.ts";

const made = workshop();
export const { TMP, record, repository } = made;
export const copy = (name: string, from: string = first): string => made.copy(name, from);

export let first = "";
export let second = "";
beforeAll(() => {
  first = record("first", RECORD, ["log.test.sh", "doctor.test.sh"]);
  second = record("second", RECORD, ["log.test.sh", "doctor.test.sh"]);
}, 600_000);
