#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Licensed to the Ed-Fi Alliance under one or more agreements.
# The Ed-Fi Alliance licenses this file to you under the Apache License, Version 2.0.
# See the LICENSE and NOTICES files in the project root for more information.

# Tests for eng/wait-for-package.sh. Run with: bash eng/tests/wait-for-package.test.sh
# Uses a local file:// feed, so no network is needed.

set -u

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPT="$HERE/../wait-for-package.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
failures=0
OUT=""
RC=0

mkdir -p "$TMP/feed/2.4.1-alpha.0.25"
echo package > "$TMP/feed/2.4.1-alpha.0.25/content"

run() {
  OUT="$(FEED_URL="file://$TMP/feed" bash "$SCRIPT" "$@" 2>&1)"
  RC=$?
}

assert_eq() {
  local expected="$1" actual="$2" name="$3"
  if [[ "$expected" == "$actual" ]]
  then
    echo "PASS $name"
  else
    echo "FAIL $name: expected [$expected] got [$actual]"
    failures=$((failures + 1))
  fi
}

run --version 2.4.1-alpha.0.25 --packed-version v2.4.1-alpha.0.25
assert_eq "0" "$RC" "visible_succeeds"
assert_eq "Package 2.4.1-alpha.0.25 visible after 0s" "$OUT" "visible_message"

run --version 2.3.3-alpha.0.273 --packed-version v2.3.3-alpha.0.274
assert_eq "1" "$RC" "version_mismatch_fails"
assert_eq "::error::Tag version v2.3.3-alpha.0.273 does not match the packed version v2.3.3-alpha.0.274" "$OUT" "version_mismatch_message"

run --version 9.9.9 --packed-version v9.9.9 --timeout 2 --interval 1
assert_eq "1" "$RC" "missing_package_times_out"
assert_eq "::error::Package 9.9.9 not visible in Azure Artifacts after 2s: file://$TMP/feed/9.9.9/content" "$OUT" "missing_package_message"

# Package appears while waiting
( sleep 1; mkdir -p "$TMP/feed/2.5.0"; echo package > "$TMP/feed/2.5.0/content" ) &
run --version 2.5.0 --packed-version v2.5.0 --timeout 5 --interval 1
wait
assert_eq "0" "$RC" "appears_later_succeeds"

run --version 2.4.1-alpha.0.25
assert_eq "1" "$RC" "missing_argument_fails"

if [[ $failures -gt 0 ]]
then
  echo "$failures test(s) failed"
  exit 1
fi

echo "All tests passed"
