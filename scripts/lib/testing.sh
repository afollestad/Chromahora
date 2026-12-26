# shellcheck shell=bash
# Shared by setup.sh, test.sh and snapshots.sh, which source it after `cd`-ing to the repo root.

# Snapshot baselines only hold on the device they were recorded on, and fail anywhere else, so
# each suite runs only on its own device. Matches `SnapshotDevice`.
snapshot_phone_device="iPhone 18 Pro"
snapshot_wide_device="iPad mini (A17 Pro)"
snapshot_suites=(ChromahoraTests/SnapshotTests ChromahoraTests/WideSnapshotTests)

# Prints the device a snapshot test identifier runs on, or nothing for any other identifier.
snapshot_device() {
  case "$1" in
    ChromahoraTests/SnapshotTests|ChromahoraTests/SnapshotTests/*)
      echo "$snapshot_phone_device"
      ;;
    ChromahoraTests/WideSnapshotTests|ChromahoraTests/WideSnapshotTests/*)
      echo "$snapshot_wide_device"
      ;;
  esac
}

# Failed snapshot comparisons write the new image here, and a run's images replace the last
# run's, so they always describe its failures. A custom SNAPSHOT_ARTIFACTS is left alone.
# The simulator doesn't inherit this shell's environment; xcodebuild forwards `TEST_RUNNER_`
# variables with the prefix stripped. The path is absolute, since the test host resolves a
# relative one against its own directory.
prepare_snapshot_artifacts() {
  local default_artifacts="$PWD/.build/snapshot-failures"
  local artifacts=${SNAPSHOT_ARTIFACTS:-$default_artifacts}
  if [ "$artifacts" = "$default_artifacts" ]; then
    rm -rf "$artifacts"
  fi
  mkdir -p "$artifacts"
  TEST_RUNNER_SNAPSHOT_ARTIFACTS=$(cd "$artifacts" && pwd)
  export TEST_RUNNER_SNAPSHOT_ARTIFACTS
}

# xcodebuild exits 0 when an identifier matches nothing or a test is skipped, which would
# read as a pass. Takes the run's raw log, which names its result bundle, then its flags.
require_every_test_ran() {
  local raw_log=$1 results tests skipped flag name missing=""
  shift
  # In a UTF-8 locale, `sed` stops at the first byte that isn't, and a build can print one.
  results=$(LC_ALL=C sed -n 's/^[[:space:]]*\(\/.*\.xcresult\)$/\1/p' "$raw_log" | tail -1)
  if [ -z "$results" ]; then
    echo "error: the log names no result bundle, so the tests may not have started." >&2
    exit 1
  fi
  # A slash ends each name, so an identifier matches a whole suite or test, never the start of a
  # longer name.
  tests=$(xcrun xcresulttool get test-results tests --path "$results" |
    jq -r '.. | objects | select(.nodeType == "Test Case") | "ChromahoraTests/\(.nodeIdentifier)/ \(.result)"')
  skipped=$(sed -n 's|/ Skipped$||p' <<<"$tests")
  if [ -n "$skipped" ]; then
    echo "error: some tests were skipped:" >&2
    echo "$skipped" >&2
    exit 1
  fi
  for flag in "$@"; do
    name=${flag#-only-testing:}
    if [ "$name" != "$flag" ] && [[ $'\n'$tests != *$'\n'"$name"/* ]]; then
      missing+="$name"$'\n'
    fi
  done
  if [ -n "$missing" ]; then
    echo "error: no tests match these identifiers:" >&2
    printf '%s' "$missing" >&2
    echo "A single test's needs its parentheses and argument labels, as in ChromahoraTests/Suite/test(label:)." >&2
    exit 1
  fi
}
