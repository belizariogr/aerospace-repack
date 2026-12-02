#!/usr/bin/env bash
# The same checks as ./test.sh, but everything is compiled in the release configuration. Used in GitHub Actions
cd "$(dirname "$0")/.."
source ./script/setup.sh

export SWIFTPM_WARNINGS_AS_ERRORS=1
./generate.sh --ignore-xcodeproj

# SwiftPM doesn't produce the index store in the release configuration, but periphery (see lint.sh) needs it
index_store="$PWD/.build/index-store"
./swift-test.sh -c release -Xswiftc -enable-testing -Xswiftc -index-store-path -Xswiftc "$index_store"

./lint.sh --index-store-path "$index_store"
./generate.sh
./script/check-uncommitted-files.sh

echo
echo "✅ All tests have passed successfully"
