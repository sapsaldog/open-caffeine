#!/bin/bash
# Renders the screen-lock mockups into ../images and the copy table into ../copy.md.
#
# The mockups compile against the app's own SwiftUI sources (settings rows and
# switch, design tokens, menu-bar glyph), so they use the real components.
# Rendering is offscreen (ImageRenderer): no window opens and nothing on the Mac
# changes. Needs Xcode 26 (macOS 26 SDK).
#
#   docs/design/auto-lock/prototype/render.sh            # everything
#   docs/design/auto-lock/prototype/render.sh b1-panel   # names containing "b1-panel"
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
repo="$(cd "$here/../../../.." && pwd)"
build="$(mktemp -d)"
trap 'rm -rf "$build"' EXIT

swiftc -O -parse-as-library -swift-version 5 \
  -o "$build/render-mockups" \
  "$repo/OpenCaffeine/Settings/SettingsComponents.swift" \
  "$repo/OpenCaffeine/Resources/Theme.swift" \
  "$repo/OpenCaffeine/MenuBar/CoffeeGlyph.swift" \
  "$repo/OpenCaffeine/Models/MenuBarIconStyle.swift" \
  "$here"/Sources/*.swift

mkdir -p "$here/../images"
"$build/render-mockups" "$repo" "$here/../images" "$here/../copy.md" "$@"
