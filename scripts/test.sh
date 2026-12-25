#!/bin/bash
# Runs the tests. SYSBOX_BUILD_DIR works as in build-app.sh.
set -euo pipefail
cd "$(dirname "$0")/.."
out="${SYSBOX_BUILD_DIR:-$PWD/.build}"
flags=(--scratch-path "$out" --cache-path "$out/cache")

# With only the Command Line Tools, SwiftPM doesn't reliably find Swift Testing's macros.
macros="$(xcode-select -p)/usr/lib/swift/host/plugins/testing/libTestingMacros.dylib"
if [ -f "$macros" ]; then
    flags+=(-Xswiftc -load-plugin-library -Xswiftc "$macros")
fi

swift test "${flags[@]}" "$@"
