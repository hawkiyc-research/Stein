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
helper="$contents/Helpers/SteinAskPass.app"
identity="${STEIN_SIGN_IDENTITY:--}"
if [[ -e "$app" ]]; then
    [[ ! -L "$app" && "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$contents/Info.plist")" == "app.stein.Stein" ]] || exit 1
fi
mkdir -p "$contents/MacOS" "$contents/Resources" "$contents/Library/LaunchAgents" ".build/Stein.iconset" ".build/SteinAskPass.iconset"
# Retain any previous flat helper outside the new bundle when rebuilding in place.
if [[ -f "$contents/MacOS/SteinAskPass" ]]; then
    old="$(mktemp -d "$PWD/.build/old-askpass.XXXXXXXX")"
    mv "$contents/MacOS/SteinAskPass" "$old/SteinAskPass"
fi
mkdir -p "$helper/Contents/MacOS" "$helper/Contents/Resources"
cp Packaging/SteinAskPass-Info.plist "$helper/Contents/Info.plist"
cp Packaging/Info.plist "$contents/"
for language in en zh-Hant zh-Hans; do
    folder="$contents/Resources/$language.lproj"
    mkdir -p "$folder"
    sourceLanguage="$language"
    if [[ "$language" == zh-Hans ]]; then sourceLanguage=zh-Hant; fi
    cp "Packaging/$sourceLanguage.lproj/InfoPlist.strings" "$folder/"
    /usr/bin/plutil -lint "$folder/InfoPlist.strings"
done
cp Packaging/app.stein.Stein.login.plist "$contents/Library/LaunchAgents/"
cp Design/Stein-D.png "$contents/Resources/Mug.png"
cp Design/SteinAskPass-D.png "$helper/Contents/Resources/Mug.png"
cp Design/Stein-update-selection.png "$contents/Resources/Selection.png"
cp "$bin/Stein" "$bin/SteinLogin" "$contents/MacOS/"
cp "$bin/SteinAskPass" "$helper/Contents/MacOS/"
# Both icons have ten representations. Keep the image converters in one pool.
# Reserve 128 MiB per converter and use at most half the available pages.
icon_jobs=$(/usr/bin/vm_stat | /usr/bin/awk -v cpu="$(/usr/sbin/sysctl -n hw.ncpu)" -v jobs="$workers" '
    NR == 1 { page = $(NF - 1) }
    /^Pages (free|inactive):/ { pages += $3 }
    END {
        memory = int(pages * page / (2 * 128 * 1024 * 1024))
        if (jobs > cpu - 1) jobs = cpu - 1
        if (jobs > memory) jobs = memory
        if (jobs > 4) jobs = 4
        print (jobs > 1 ? int(jobs) : 1)
    }
')
for name in Stein SteinAskPass; do
    for size in 16 32 128 256 512; do printf '%s %s\n' "$name" "$size"; done
done | /usr/bin/xargs -n 2 -P "$icon_jobs" /bin/bash -ec '
    name="$1"
    for scale in 1 2; do
        size=$(($2 * scale))
        suffix=""
        if [[ "$scale" = 2 ]]; then suffix="@2x"; fi
        /usr/bin/sips -z "$size" "$size" "Design/$name-D.png" \
            --out ".build/$name.iconset/icon_${2}x${2}$suffix.png" >/dev/null
    done
' icon
/usr/bin/iconutil -c icns .build/Stein.iconset -o "$contents/Resources/Stein.icns"
/usr/bin/iconutil -c icns .build/SteinAskPass.iconset -o "$helper/Contents/Resources/SteinAskPass.icns"
/usr/bin/plutil -lint "$helper/Contents/Info.plist" "$contents/Info.plist" "$contents/Library/LaunchAgents/app.stein.Stein.login.plist"
/usr/bin/codesign --force --sign "$identity" --identifier app.stein.Stein.login "$contents/MacOS/SteinLogin"
/usr/bin/codesign --force --sign "$identity" --identifier app.stein.Stein.askpass "$helper"
/usr/bin/codesign --force --sign "$identity" "$app"
/usr/bin/codesign --verify --deep --strict --verbose=2 "$app"
echo "$app"
