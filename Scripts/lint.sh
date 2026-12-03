#!/usr/bin/env bash
#
# Runs the same format and lint checks as CI.
#
#   Scripts/lint.sh          Check only. Exits non-zero when anything needs attention.
#   Scripts/lint.sh --fix    Apply `swift format` and SwiftLint autocorrections first, then check.
#
# Requirements: a Swift 6 toolchain (ships `swift format`) and SwiftLint (`brew install swiftlint`).

set -euo pipefail
cd "$(dirname "$0")/.."

PATHS=(Sources Tests Package.swift)

if ! command -v swiftlint >/dev/null 2>&1; then
  echo "error: SwiftLint is not installed. Run 'brew install swiftlint'." >&2
  exit 1
fi

if [[ "${1:-}" == "--fix" ]]; then
  echo "==> swift format (in place)"
  swift format format --in-place --recursive "${PATHS[@]}"
  echo "==> swiftlint --fix"
  swiftlint --fix --quiet
fi

echo "==> swift format lint"
swift format lint --strict --recursive "${PATHS[@]}"

echo "==> swiftlint"
swiftlint --strict --quiet

echo "All format and lint checks passed."
