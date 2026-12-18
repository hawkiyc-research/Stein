#!/bin/bash
# Assemble a local, self-contained macOS application. No installation or launch.
set -euo pipefail
cd "$(dirname "$0")/.."
workers="${STEIN_BUILD_JOBS:-4}"
swift build -c release -j "$workers"
bin="$(swift build -c release --show-bin-path)"
out="${STEIN_OUTPUT_DIR:-$PWD/dist}"
app="$out/Stein.app"
contents="$app/Contents"
identity="${STEIN_SIGN_IDENTITY:--}"
if [[ -e "$app" ]]; then
    [[ ! -L "$app" && "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$contents/Info.plist")" == "app.stein.Stein" ]] || exit 1
fi
mkdir -p "$contents/MacOS" "$contents/Resources" "$contents/Library/LaunchAgents" ".build/Stein.iconset"
cp Packaging/Info.plist "$contents/"
cp Packaging/app.stein.Stein.login.plist "$contents/Library/LaunchAgents/"
cp Design/BrewBell-D.png "$contents/Resources/Mug.png"
cp Design/Stein-update-selection.png "$contents/Resources/Selection.png"
cp "$bin/Stein" "$bin/SteinLogin" "$bin/SteinAskPass" "$contents/MacOS/"
# Bound independent image conversions. Large source data is decoded once per size.
export STEIN_ICONSET="$PWD/.build/Stein.iconset"
printf '%s\n' 16 32 128 256 512 | xargs -n 1 -P 2 /bin/bash -ec '
    for scale in 1 2; do
        size=$(($1 * scale))
        suffix=""
        if [[ "$scale" = 2 ]]; then suffix="@2x"; fi
        /usr/bin/sips -z "$size" "$size" Design/BrewBell-D.png --out "$STEIN_ICONSET/icon_${1}x${1}$suffix.png" >/dev/null
    done
' icon
/usr/bin/iconutil -c icns .build/Stein.iconset -o "$contents/Resources/Stein.icns"
/usr/bin/plutil -lint "$contents/Info.plist" "$contents/Library/LaunchAgents/app.stein.Stein.login.plist"
/usr/bin/codesign --force --sign "$identity" --identifier app.stein.Stein.login "$contents/MacOS/SteinLogin"
/usr/bin/codesign --force --sign "$identity" --identifier app.stein.Stein.askpass "$contents/MacOS/SteinAskPass"
/usr/bin/codesign --force --sign "$identity" "$app"
/usr/bin/codesign --verify --deep --strict --verbose=2 "$app"
echo "$app"
