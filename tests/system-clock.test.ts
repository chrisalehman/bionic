// The clock: the one place the program asks what time it is, and how much time has passed.
import "./preload.ts";
import { afterEach, describe, expect, expectTypeOf, setSystemTime, test } from "bun:test";
import type { Timestamp } from "../payload/ts/core/time.ts";
import { type Clock, clock } from "../payload/ts/system/clock.ts";

const AT = Date.UTC(2026, 11, 31, 23, 59, 58, 900);
const HOUR = 3_600_000;
afterEach(() => {
  setSystemTime();
});

describe("NOW", () => {
  test("now is the machine's time as a timestamp, a part of a second cut off", () => {
    setSystemTime(AT);
    expect<string>(clock.now()).toBe("2026-12-31T23:59:58Z");
    expectTypeOf<ReturnType<Clock["now"]>>().toEqualTypeOf<Timestamp>();
  });

  test("a machine whose clock stands outside the years a timestamp has is an error and no moment", () => {
    setSystemTime(Date.UTC(9999, 11, 31, 23, 59, 59));
    expect<string>(clock.now()).toBe("9999-12-31T23:59:59Z");
    setSystemTime(Date.UTC(10_000, 0, 1));
    expect(() => clock.now()).toThrow("the machine's clock");
  });
});

describe("PASSED", () => {
  test("the seconds passed are seconds", async () => {
    const outer = process.hrtime.bigint();
    const before = clock.passed();
    await Bun.sleep(50);
    const since = clock.passed() - before;
    expect(since).toBeGreaterThan(0.045);
    expect(since).toBeLessThanOrEqual(Number(process.hrtime.bigint() - outer) / 1e9);
  });

  test("setting the machine's clock an hour back or forward moves now and not the seconds passed", () => {
    for (const set of [-HOUR, HOUR]) {
      setSystemTime(AT);
      const [now, passed] = [clock.now(), clock.passed()];
      setSystemTime(AT + set);
      expect(clock.now() < now).toBe(set < 0);
      const since = clock.passed() - passed;
      expect(since).toBeGreaterThanOrEqual(0);
      expect(since).toBeLessThan(60);
    }
  });
});
