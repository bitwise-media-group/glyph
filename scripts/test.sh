#!/bin/sh
# Copyright 2026 BitWise Media Group Ltd
# SPDX-License-Identifier: MIT
#
# swift test with coverage, then the two files the reusable CI uploads:
#   coverage/junit.xml               Swift Testing results (JUnit XML)
#   coverage/cobertura-coverage.xml  line coverage of Sources/, as Cobertura
# llvm-cov comes from the same toolchain as swift (the core:swift mise pin,
# or Xcode / the Command Line Tools through xcrun).
set -eu

mkdir -p coverage
swift test --enable-code-coverage --xunit-output coverage/xunit.xml "$@"
# Swift Testing writes its results beside the XCTest file, as <name>-swift-testing.xml
if [ -f coverage/xunit-swift-testing.xml ]; then
  mv coverage/xunit-swift-testing.xml coverage/junit.xml
fi
rm -f coverage/xunit.xml

bin=$(swift build --show-bin-path)
profile="$bin/codecov/default.profdata"

# The binaries that hold the coverage mapping. SwiftPM's native build system
# makes one GlyphPackageTests product; Swift Build, now the default (6.4
# deprecates native), makes one per test target. Per product, the first that
# exists wins:
#   <name>.xctest/Contents/MacOS/<name>  macOS, either build system
#   <name>.so                            Linux, Swift Build: the library that
#                                        <name>-test-runner loads, which holds
#                                        the test code (the launcher doesn't)
#   <name>.xctest                        Linux, native: the executable itself
set --
for dir in GlyphPackageTests Tests/*/; do
  name=$(basename "$dir")
  for candidate in "$bin/$name.xctest/Contents/MacOS/$name" "$bin/$name.so" "$bin/$name.xctest"; do
    if [ -f "$candidate" ]; then
      if [ $# -eq 0 ]; then
        set -- "$candidate"
      else
        set -- "$@" -object "$candidate"
      fi
      break
    fi
  done
done
if [ $# -eq 0 ]; then
  echo "test: no test binary under $bin to read coverage from" >&2
  exit 1
fi

llvm_cov=$(command -v llvm-cov || true)
if [ -z "$llvm_cov" ]; then
  swift_path=$(command -v swift)
  real_swift=$(readlink -f "$swift_path" 2>/dev/null || printf '%s' "$swift_path")
  if [ -x "$(dirname "$real_swift")/llvm-cov" ]; then
    llvm_cov="$(dirname "$real_swift")/llvm-cov"
  else
    llvm_cov=$(xcrun --find llvm-cov)
  fi
fi

"$llvm_cov" export -format=lcov -instr-profile "$profile" "$@" \
  -ignore-filename-regex '(\.build|Tests)/' >coverage/lcov.info

"$(dirname "$0")/lcov-to-cobertura.sh" "$(pwd)/" <coverage/lcov.info >coverage/cobertura-coverage.xml
rm -f coverage/lcov.info
echo "coverage: $(sed -n 's/.*<coverage line-rate="\([0-9.]*\)".*/\1/p' coverage/cobertura-coverage.xml) line rate -> coverage/cobertura-coverage.xml"
