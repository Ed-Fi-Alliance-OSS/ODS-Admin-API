#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Licensed to the Ed-Fi Alliance under one or more agreements.
# The Ed-Fi Alliance licenses this file to you under the Apache License, Version 2.0.
# See the LICENSE and NOTICES files in the project root for more information.

# Waits until the Admin API NuGet package is downloadable from Azure Artifacts,
# from the same URL the Dockerfiles use.
#
# Usage:
#   wait-for-package.sh --version <version> --packed-version <version> [--timeout <s>] [--interval <s>]
#
#   --version         Version the Docker build downloads, without the leading "v"
#   --packed-version  Version the pack job built, with the leading "v". MinVer can
#                     pack a different version than the tag (two tags on one
#                     commit); that package never appears, so fail at once.
#   --timeout         Seconds to keep trying (default 300)
#   --interval        Seconds between tries (default 5)
#
# Environment:
#   FEED_URL  Package versions URL. Defaults to the EdFi feed.

set -euo pipefail

fail() {
  echo "::error::$*" >&2
  exit 1
}

VERSION=""
PACKED_VERSION=""
TIMEOUT=300
INTERVAL=5
FEED_URL="${FEED_URL:-https://pkgs.dev.azure.com/ed-fi-alliance/Ed-Fi-Alliance-OSS/_apis/packaging/feeds/EdFi/nuget/packages/EdFi.Suite3.ODS.AdminApi/versions}"

while [[ $# -gt 0 ]]
do
  case "$1" in
    --version) VERSION="${2:-}"; shift 2 ;;
    --packed-version) PACKED_VERSION="${2:-}"; shift 2 ;;
    --timeout) TIMEOUT="${2:-}"; shift 2 ;;
    --interval) INTERVAL="${2:-}"; shift 2 ;;
    *) fail "Unknown argument: $1" ;;
  esac
done

[[ -n "$VERSION" && -n "$PACKED_VERSION" ]] || fail "--version and --packed-version are required"
[[ "v$VERSION" == "$PACKED_VERSION" ]] || fail "Tag version v$VERSION does not match the packed version $PACKED_VERSION"

URL="${FEED_URL}/${VERSION}/content"
elapsed=0

# --range 0-0 fetches one byte, enough to know the package can be downloaded
until curl --fail --silent --location --range 0-0 -o /dev/null "$URL"
do
  [[ $elapsed -lt $TIMEOUT ]] || fail "Package $VERSION not visible in Azure Artifacts after ${TIMEOUT}s: $URL"
  sleep "$INTERVAL"
  elapsed=$((elapsed + INTERVAL))
done

echo "Package $VERSION visible after ${elapsed}s"
