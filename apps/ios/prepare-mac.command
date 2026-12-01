#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
if ! command -v xcodegen >/dev/null; then
  echo 'Install XcodeGen from Homebrew first: brew install xcodegen'
  exit 1
fi
if ! xcodebuild -version >/dev/null; then
  echo 'Open Xcode once and finish its first-launch setup.'
  exit 1
fi
xcodegen generate
open Daqqa.xcodeproj
