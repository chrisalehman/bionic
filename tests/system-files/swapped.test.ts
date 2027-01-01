// A place that changes between the removal's first look and its last. The change is made while the removal reads what the
// place holds, which is the one wait between the two looks, and a recorder stands in place of the system's removal.
import "../preload.ts";
import { afterAll, describe, expect, mock, test } from "bun:test";
import { lstatSync, mkdirSync, mkdtempSync, realpathSync, renameSync, symlinkSync } from "node:fs";
import * as promised from "node:fs/promises";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { fixedName } from "../../payload/ts/core/ids.ts";
import { removeOwned } from "../../payload/ts/system/files.ts";
import { stateFolder } from "../../payload/ts/system/owned.ts";

const real = { ...promised };
afterAll(() => { void mock.module("node:fs/promises", () => real); });

describe("SWAPPED", () => {
  /**
   * Lays a world with the folder deep/run-1 in a project's state folder and the same names in another one beside it, asks for the
   * removal of run-1, and makes the change at the first reading of it.
   */
  async function asked(change: (project: string, other: string) => void): Promise<{ readonly said: string; readonly taken: number; readonly swaps: number }> {
    const world = realpathSync(mkdtempSync(join(tmpdir(), "swapped-")));
    const [project, other] = [join(world, "project"), join(world, "other")];
    for (const one of [project, other]) mkdirSync(join(one, ".bionic/state/deep/run-1/in"), { recursive: true });
    const owner = stateFolder(project);
    if (!owner.ok) throw new Error(`this case is built from an error: ${owner.error.why}`);

    const target = join(project, ".bionic/state/deep/run-1");
    let [swaps, taken] = [0, 0];
    const swapping = async (path: string, options: { readonly withFileTypes: true }): Promise<unknown> => {
      const found = await real.readdir(path, options);
      if (path === target) {
        swaps += 1;
        change(project, other);
      }
      return found;
    };
    void mock.module("node:fs/promises", () => ({ ...real, readdir: swapping }));
    const record = async (path: string): Promise<void> => {
      expect(path).toBe(target);
      taken += 1;
    };
    const answer = await removeOwned({ owner: owner.value, names: [fixedName("deep"), fixedName("run-1")] }, record);
    return { said: answer.ok ? answer.value : answer.error.why, taken, swaps };
  }
  /** Puts a folder aside, and a link to another in its place. */
  function swap(place: string, to: string): void {
    renameSync(place, join(dirname(place), "aside"));
    symlinkSync(to, place);
    expect(lstatSync(place).isSymbolicLink()).toBe(true);
  }

  test("with no change the place reaches the recorder, once", async () => {
    expect(await asked(() => {})).toEqual({ said: "removed", taken: 1, swaps: 1 });
  });

  const links: readonly (readonly [string, string, string])[] = [
    ["the folder itself", ".bionic/state/deep/run-1", "link"], ["the folder it is in", ".bionic/state/deep", "link"], ["the owned folder", ".bionic/state", "link"], ["the folder above the owned one", ".bionic", "link"],
  ];
  test.each(links)("%s swapped for a link to the same names elsewhere is refused", async (_, place, said) => {
    expect(await asked((project, other) => { swap(join(project, place), join(other, place)); })).toEqual({ said, taken: 0, swaps: 1 });
  });
  test("the project swapped for a link is refused", async () => {
    expect(await asked((project, other) => { swap(project, other); })).toEqual({ said: "no-proof", taken: 0, swaps: 1 });
  });

  test("another folder in its place is refused, whatever moved it there, and a place that is gone too", async () => {
    for (const place of [".bionic/state/deep/run-1", ".bionic/state/deep", ".bionic"]) {
      const answer = await asked((project, other) => {
        renameSync(join(project, place), join(project, "aside"));
        renameSync(join(other, place), join(project, place));
      });
      expect({ place, ...answer }).toEqual({ place, said: "changed", taken: 0, swaps: 1 });
    }
    expect(await asked((project) => { renameSync(join(project, ".bionic/state/deep"), join(project, "aside")); })).toEqual({ said: "changed", taken: 0, swaps: 1 });
  });
});
