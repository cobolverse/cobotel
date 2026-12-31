#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# TC-SDK-026. Fresh package cache, checkout and lock by exact commit.
set -euo pipefail
root=$PWD
rev=$(git rev-parse HEAD)
dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT
cd "$dir"
export COBPKG_HOME=$dir/cache
cat > cobpkg.toml <<MANIFEST
[package]
name = "consumer"
version = "1.0.0"
format = "fixed"
[dependencies]
cobotel = { git = "$root", rev = "$rev" }
MANIFEST
python3 "$COBPKG" fetch
python3 "$COBPKG" fetch --locked
grep -q "$rev" cobpkg.lock
sed 's/COPY OTELREC\./COPY OTELREC OF COBOTEL./' "$root/src/app/COBOTELDEMO.cbl" > host.cbl
cobc -x -static -Wall -Werror -I .cobpkg/include -o host host.cbl "$root/build/libcobotel.a" -lcurl
OTEL_TRACES_EXPORTER=console ./host 2> report.json
python3 - <<'PY'
import json
child, root = json.load(open("report.json"))["resourceSpans"][0]["scopeSpans"][0]["spans"]
assert child["parentSpanId"] == root["spanId"] and child["traceId"] == root["traceId"]
PY
