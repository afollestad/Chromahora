# shellcheck shell=bash
# Shared by run.sh and screenshots.sh.

# Prints `<udid>\t<name>\t<runtime>\t<device type>` for the available simulator with this name or
# UDID, or nothing. Several can share a name, and of those xcodebuild tests on the one with the
# newest runtime, so the app opens on that one too.
find_simulator() {
  xcrun simctl list --json |
    jq -r --arg device "$1" '
      (.runtimes | map({key: .identifier, value: (.version | split(".") | map(tonumber))}) | from_entries) as $versions
      | [.devices | to_entries[] | .key as $runtime | .value[]
          | select(.isAvailable and (.name == $device or .udid == $device)) | . + {$runtime}]
      | max_by($versions[.runtime]) // empty
      | [.udid, .name, .runtime, .deviceTypeIdentifier] | @tsv'
}
