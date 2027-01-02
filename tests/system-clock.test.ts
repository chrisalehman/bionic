// The clock: the one place the program asks what time it is, and how much time has passed.
import "./preload.ts";
import { afterEach, describe, expect, expectTypeOf, jest, setSystemTime, test } from "bun:test";
import { parseTimestamp, type Timestamp } from "../payload/ts/core/time.ts";
import { type Clock, clock, localTime } from "../payload/ts/system/clock.ts";
import { valueOf } from "./support/value-of.ts";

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

describe("LOCAL", () => {
  const zone = process.env["TZ"];
  afterEach(() => {
    if (zone === undefined) delete process.env["TZ"];
    else process.env["TZ"] = zone;
  });
  const at = (moment: string, where: string): readonly string[] => {
    process.env["TZ"] = where;
    const { day, weekday, time } = localTime(valueOf(parseTimestamp(moment)));
    return [day, weekday, time];
  };

  test("a moment has the day and the time of the machine's own zone, whichever that is", () => {
    expect(at("2027-01-02T03:31:59Z", "Etc/UTC")).toEqual(["2027-01-02", "Saturday", "3:31 AM"]);
    expect(at("2027-01-02T03:31:59Z", "America/Los_Angeles")).toEqual(["2027-01-01", "Friday", "7:31 PM"]);
    expect(at("2027-01-02T03:31:59Z", "Asia/Kathmandu")).toEqual(["2027-01-02", "Saturday", "9:16 AM"]);
  });
  test("noon and midnight are twelve, and summer time is counted", () => {
    expect(at("2026-07-05T12:00:00Z", "Etc/UTC")).toEqual(["2026-07-05", "Sunday", "12:00 PM"]);
    expect(at("2026-07-05T00:05:00Z", "Etc/UTC")).toEqual(["2026-07-05", "Sunday", "12:05 AM"]);
    expect(at("2026-07-05T03:59:59Z", "America/New_York")).toEqual(["2026-07-04", "Saturday", "11:59 PM"]);
  });
  test("a year of fewer than four figures is filled up", () => {
    expect(at("0099-03-01T10:00:00Z", "Etc/UTC")).toEqual(["0099-03-01", "Sunday", "10:00 AM"]);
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

describe("AFTER", () => {
  afterEach(() => {
    jest.useRealTimers();
  });

  test("the work is done once, when so many seconds have passed and not before", () => {
    jest.useFakeTimers();
    const done: number[] = [];
    clock.after(600, () => { done.push(600); });
    clock.after(0.5, () => { done.push(0.5); });
    jest.advanceTimersByTime(499);
    expect(done).toEqual([]);
    jest.advanceTimersByTime(1);
    expect(done).toEqual([0.5]);
    jest.advanceTimersByTime(599_499);
    expect(done).toEqual([0.5]);
    jest.advanceTimersByTime(1);
    expect(done).toEqual([0.5, 600]);
    jest.advanceTimersByTime(1_200_000);
    expect(done).toEqual([0.5, 600]);
  });

  test("work that is called off is not done, and the other work is", () => {
    jest.useFakeTimers();
    const done: string[] = [];
    const callOff = clock.after(1, () => { done.push("off"); });
    clock.after(1, () => { done.push("on"); });
    callOff();
    jest.advanceTimersByTime(5000);
    expect(done).toEqual(["on"]);
  });
});
