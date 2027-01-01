// The project's configuration is read as the shell reads it: each setting by the function of the shell that reads it, or by what the
// shell does with its words where no function of its own does. Where nothing that counts is stated the shell's default is put here,
// since the new code leaves it open.
import "../preload.ts";
import { describe } from "bun:test";
import { succeeded } from "../../payload/ts/core/result.ts";
import { type Configuration, type ConfigurationValues, readConfiguration } from "../../payload/ts/formats/documents/configuration.ts";
import { FINAL_BUILD } from "../../tools/ts/recorded.ts";
import { configurations } from "../formats/documents/inputs.ts";
import { bytesOf } from "../formats/samples.ts";
import { comparison } from "./tool.ts";

function configurationOf(text: string): Configuration {
  const reading = readConfiguration(succeeded(bytesOf(text)));
  if (!reading.ok || !reading.value.found) throw new Error("the configuration was not read");
  return reading.value.value;
}
const given = (text: string) => ({ files: { ".bionic/config.yaml": text } });
const LIBRARIES = ["payload/scripts/lib/run.sh", "payload/scripts/lib/roots.sh", "payload/scripts/lib/prose.sh", "payload/scripts/lib/acts.sh", "payload/scripts/lib/patrol.sh", "payload/scripts/lib/observe.sh", "payload/scripts/lib/owed.sh"];
const printed = (lines: readonly string[]): string => lines.map((line) => `${line}\n`).join("");
/** The configuration with its lines in the other order, so that of two lines of one key the last is taken. */
const turned = (text: string): string => text.split("\n").toReversed().join("\n");

const WORDS = ["archive-root", "docs-tracked", "host-account", "landing-command", "landing-fail", "pr-template", "regression-command", "release-check", "release-limits", "test-command"] as const;
const BY_BLANKS = ["release-check-files", "size-files", "test-files"] as const;
const GENERATED = ["a/b.md", "c d"] as const;

describe("SETTINGS", () => {
  const settingsOf = ({ values, generated, faults }: Configuration): string => {
    const wrong = (key: keyof ConfigurationValues): boolean => faults.some((one) => "key" in one && one.key === key && one.how === "not-a-value");
    return printed([
      ...WORDS.map((key) => `${key}=${values[key] ?? ""}`),
      ...GENERATED.map((file) => `generated ${file}=${generated.find((one) => one.file === file)?.command ?? ""}`),
      ...BY_BLANKS.flatMap((key) => (values[key] ?? []).map((one) => `${key}[${one}]`)),
      ...(values["heavy-commands"] ?? []).map((one) => `heavy[${one}]`),
      ...(values.prose ?? []).map((one) => `prose[${one}]`),
      `archive-on-close ${values["archive-on-close"] !== false}`, `permission-answers ${values["permission-answers"] !== false}`, `screen ${values["permission-screen"] !== "off"}`,
      `decision-line ${values["decision-line"] ?? 160}`, `pr-draft ${values["pr-draft"] === true ? 0 : wrong("pr-draft") ? 2 : 1}`, `regression ${values.regression ?? "-"}`,
    ]);
  };
  comparison<string, string>({
    commit: FINAL_BUILD, load: LIBRARIES, inputs: configurations, given,
    ask: `
      set -f
      for k in ${WORDS.join(" ")} ${GENERATED.map((file) => `'generated ${file}'`).join(" ")}; do config_read "$k" .bionic/config.yaml; printf '%s=%s\\n' "$k" "$CONFIG_VALUE"; done
      for k in ${BY_BLANKS.join(" ")}; do config_read "$k" .bionic/config.yaml; for w in $CONFIG_VALUE; do printf '%s[%s]\\n' "$k" "$w"; done; done
      heavy_commands . | awk '{ n = split($0, a, ","); for (i = 1; i <= n; i++) { gsub(/^[ \\t\\r]+|[ \\t\\r]+$/, "", a[i]); if (a[i] != "") print "heavy[" a[i] "]" } }'
      docs_root() { :; }; docs_tracked() { :; }
      prose_list . | sed '1,6d; s/.*/prose[&]/'
      is() { if "$@"; then echo true; else echo false; fi; }
      echo "archive-on-close $(is [ "$(config_value . archive-on-close true)" != false ])"
      echo "permission-answers $(is [ "$(config_value . permission-answers true)" != false ])"
      echo "screen $(is [ "$(config_value . permission-screen "")" != off ])"
      echo "decision-line $(decision_line .)"
      pr_draft . >/dev/null; echo "pr-draft $?"
      v="$(config_value . regression "")"; plan_regression_ok "$v" || v=-; echo "regression $v"`,
    read: ({ out }) => out,
    ours: (text) => settingsOf(configurationOf(text)),
    fault: (text) => settingsOf(configurationOf(turned(text))),
  });
});

describe("LISTS", () => {
  const listsOf = ({ values, faults }: Configuration): string => {
    const repeat = values["notify-repeat"];
    const [bad] = faults.flatMap((one) => (one.how === "not-a-value" && one.key === "screen-commands" ? [one.part] : []));
    return printed([
      // The shell keeps the parts of a row with a tab between, and puts one for each `|` of the question too.
      ...(values["screen-commands"] ?? []).map((one) => `${one.command}\t${one.class}\t-\t-\t${one.question.replaceAll("|", "\t")}`), `bad ${bad === undefined ? "-" : `'${bad}' lacks a face or a question`}`,
      `repeat ${repeat?.[0] ?? 1800} ${repeat === null ? 14_400 : Math.max(...repeat)}`,
    ]);
  };
  comparison<string, string>({
    commit: FINAL_BUILD, load: LIBRARIES, inputs: configurations, given,
    ask: `
      _acts_rows "$(config_value . screen-commands "")"
      printf '%s' "$_ACTS_OWN" | awk -F'\\t' '$2 != "!"'
      echo "bad \${ACTS_BAD:--}"
      _OWED_R=.; _owed_repeat; echo "repeat $_OWED_FIRST $_OWED_MAX"`,
    read: ({ out }) => out,
    ours: (text) => listsOf(configurationOf(text)),
    // The longest span is taken for the first.
    fault: (text) => {
      const read = configurationOf(text);
      return listsOf({ ...read, values: { ...read.values, "notify-repeat": read.values["notify-repeat"]?.toReversed() ?? null } });
    },
  });
});

describe("UNQUOTED", () => {
  const unquotedOf = ({ values, faults }: Configuration): string => {
    const interval = (key: "poker-interval" | "watch-interval"): string => String(values[key] ?? (faults.some((one) => one.how === "not-a-value" && one.key === key) ? "none" : 7));
    const short = values["farm-out-short-ms"] ?? 120_000;
    return printed([`poker ${interval("poker-interval")}`, `watch ${interval("watch-interval")}`, `mode ${values["farm-out-mode"] ?? "block"}`, `short ${short < 6000 ? 0 : short}`, `minimum ${values["rigor-minimum"] ?? "-"}`]);
  };
  comparison<string, string>({
    commit: FINAL_BUILD, load: LIBRARIES, inputs: configurations, given,
    // These stand in files that are started and never loaded, so each is taken out of its file by its first line and its last.
    ask: `
      eval "$(cd "$SHELL_TREE" && sed -n '/^poker_interval_seconds()/,/^}/p; /^poker_watch_interval_seconds()/,/^}/p; /^rigor_minimum_of()/,/^}/p; /^_fo_short_limit()/,/^}/p' \\
        hooks/session-poker.sh hooks/canonical-sdlc-governing-skill.sh payload/scripts/lib/walls.sh)"
      eval "mode_of() { local MODE _cfg _seg
      $(sed -n '/^MODE="block"/,/^fi/p' "$SHELL_TREE/payload/scripts/lib/walls.sh")
      echo \\"\\$MODE\\"; }"
      project_root() { echo .; }
      BIONIC_ROOT=.; _FO_SHORT_FLOOR_MS=6000; POKER_INTERVAL_DEFAULT=7s; WATCH_INTERVAL_DEFAULT=7; WATCH_INTERVAL_MAX=99999999
      v="$(poker_interval_seconds)" || v=none; echo "poker $v"
      v="$(poker_watch_interval_seconds)" || v=none; echo "watch $v"
      echo "mode $(mode_of)"
      _fo_short_limit; echo "short $_FO_SHORT_MS"
      v="$(rigor_minimum_of "$(cat .bionic/config.yaml)")"; rigor_level "$v" >/dev/null || v=-; echo "minimum $v"`,
    read: ({ out }) => out,
    ours: (text) => unquotedOf(configurationOf(text)),
    // A quotation mark on each side is no part of the value.
    fault: (text) => unquotedOf(configurationOf(text.replace(/"([^"\n]*)"/g, "$1"))),
  });
});
