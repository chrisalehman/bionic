# tests/lib/notify-channel.sh — the one fixture writer of a declared push channel, no assertion.
#     . "$(dirname "$0")/lib/notify-channel.sh"
#   channel_on <config dir> [<topic>]  declares the channel in <config dir>/bionic/notify, its topic read from
#                                      <config dir>/cron.env (default topic fixture-topic-123)
#   channel_off <config dir>           removes the declaration; the cron.env stays, as a person's would

channel_on() {
  mkdir -p "$1/bionic"
  printf 'topic-from=cron.env:BIONIC_NTFY_TOPIC\ntitle-prefix=bionic-fixture\n' > "$1/bionic/notify"
  printf '# fixture cron env\nexport BIONIC_NTFY_TOPIC=%s\n' "${2:-fixture-topic-123}" > "$1/cron.env"
}
channel_off() { rm -f "$1/bionic/notify"; }
