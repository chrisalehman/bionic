# tests/lib/seal-fixture.sh — a no-op: a test writes the run's one log through run_log, so no copy is made; one made from the address would bring a published log back into the home.
seal_fixture() {  # [--found] <plan> [<log>] -> 0
  return 0
}
