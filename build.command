#!/bin/zsh
set -euo pipefail
cd "${0:A:h}"

target=arm64-apple-macos14.0
cache="$PWD/.build/ModuleCache"
mkdir -p "$cache"
xcrun clang -target "$target" -Wall -Wextra -O2 -c Sources/SMC.c -o .build/SMC.o
common=(-target "$target" -module-cache-path "$cache" -import-objc-header Sources/SMC.h
        .build/SMC.o -framework IOKit)

if [[ ${1:-} == --test ]]; then
    xcrun swiftc "$common[@]" Sources/{Temperature,CSVLog}.swift Tests/Tests.swift -o .build/tests
    .build/tests
    exit
fi

app="$PWD/ThermoBar.app"
mkdir -p "$app/Contents/"{MacOS,Resources} .build/ThermoBar.iconset
xcrun swiftc "$common[@]" -O Sources/*.swift -o .build/ThermoBar
xcrun swift -module-cache-path "$cache" Scripts/Icon.swift .build/ThermoBar.iconset
iconutil -c icns .build/ThermoBar.iconset -o "$app/Contents/Resources/ThermoBar.icns"
cp Info.plist "$app/Contents/"
cp LICENSE "$app/Contents/Resources/LICENSE.txt"
install -m 755 .build/ThermoBar "$app/Contents/MacOS/ThermoBar"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
print "已生成：$app"
