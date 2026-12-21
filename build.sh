#!/bin/bash
set -eu
cd "$(dirname "$0")"
export MACOSX_DEPLOYMENT_TARGET=14.0
mkdir -p Wisp.app/Contents/{MacOS,Resources}
cp Info.plist Wisp.app/Contents/
cp Assets/Wisp.icns Wisp.app/Contents/Resources/
swiftc -O -whole-module-optimization -swift-version 5 Sources/*.swift -o Wisp.app/Contents/MacOS/Wisp
codesign --force --sign - Wisp.app
codesign --verify --strict Wisp.app
