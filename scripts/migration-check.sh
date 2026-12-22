#!/usr/bin/env bash
# Usage: scripts/migration-check.sh [baseline-commit]
# Seeds a SQLite store with the baseline models, then opens it with the current ones (SwiftData lightweight migration).
set -euo pipefail
cd "$(dirname "$0")/.."

base=${1:-aeb6f88}
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# Models need CalorieCalculator (Services) and the number formatting in Units.swift, as in check.sh.
mkdir -p "$tmp/old"
for path in $(git ls-tree --name-only "$base" Steak/Models/ Steak/Services/) Steak/Shared/Units.swift; do
  case "$path" in *.swift) git show "$base:$path" > "$tmp/old/$(basename "$path")" ;; esac
done

# Same module name as the app, so the stored entity names match.
xcrun swiftc -module-name Steak "$tmp"/old/*.swift Tests/Migration/Seed.swift -o "$tmp/seed"
xcrun swiftc -module-name Steak Steak/Models/*.swift Steak/Services/*.swift Steak/Shared/Units.swift Tests/Migration/Verify.swift -o "$tmp/verify"

"$tmp/seed" "$tmp/store.sqlite"
"$tmp/verify" "$tmp/store.sqlite"
