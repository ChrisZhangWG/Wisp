#!/bin/bash
set -eu
cd "$(dirname "$0")"
export MACOSX_DEPLOYMENT_TARGET=14.0
mkdir -p Folio.app/Contents/{MacOS,Resources}
cp Info.plist Folio.app/Contents/
cp Assets/Folio.icns Folio.app/Contents/Resources/
swiftc -O -whole-module-optimization -swift-version 5 Sources/*.swift -o Folio.app/Contents/MacOS/Folio
codesign --force --sign - Folio.app
codesign --verify --strict Folio.app
