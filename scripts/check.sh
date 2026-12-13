#!/usr/bin/env bash
# Usage: scripts/check.sh [Tests/File.swift]
# No argument: run every standalone check in Tests/, then the iOS Simulator build.
set -euo pipefail
cd "$(dirname "$0")/.."

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

run_check() {
  local name
  name=$(basename "$1" .swift)
  xcrun swiftc Steak/Models/*.swift Steak/Services/*.swift Steak/Shared/Units.swift "$1" -o "$tmp/$name"
  "$tmp/$name"
}

if [ $# -gt 0 ]; then
  run_check "$1"
  exit 0
fi

for test in Tests/*.swift; do run_check "$test"; done
xcodebuild -project Steak.xcodeproj -scheme Steak -configuration Debug \
  -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO -quiet build
echo "** BUILD SUCCEEDED **"
