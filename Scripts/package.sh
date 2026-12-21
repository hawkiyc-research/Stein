#!/bin/bash
# Assemble a local, self-contained macOS application. No installation or launch.
set -euo pipefail
cd "$(dirname "$0")/.."
workers="${STEIN_BUILD_JOBS:-4}"
flags=(-c release)
if [[ -n "${STEIN_LAB_ROOT:-}" ]]; then
    [[ "$STEIN_LAB_ROOT" == "$HOME/Applications/stein-dual."* && -d "$STEIN_LAB_ROOT/brew" ]] || exit 1
    [[ "$STEIN_OUTPUT_DIR" =~ ^/private/tmp/stein-dual\.[A-Za-z0-9]+/ ]] || exit 1
    flags+=(--scratch-path "$PWD/.build/lab-build" -Xswiftc -DSTEIN_LAB)
    case "$STEIN_LAB_VERSION" in
        0.5.0) flags+=(-Xswiftc -DSTEIN_LAB_FIRST) ;;
        0.5.1) ;;
        *) exit 1 ;;
    esac
fi
swift build "${flags[@]}" -j "$workers"
bin="$(swift build "${flags[@]}" --show-bin-path)"
out="${STEIN_OUTPUT_DIR:-$PWD/dist}"
app="$out/Stein.app"
updater="$out/SteinUpdater.app"
if [[ -e "$updater" ]]; then
    [[ ! -L "$updater" && "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$updater/Contents/Info.plist")" == "app.stein.SteinUpdater" ]] || exit 1
fi
mkdir -p "$updater/Contents/MacOS" "$updater/Contents/Resources"
cp Packaging/SteinUpdater-Info.plist "$updater/Contents/Info.plist"
cp "$bin/SteinUpdater" "$updater/Contents/MacOS/"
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
    other="$updater/Contents/Resources/$language.lproj"
    mkdir -p "$other"
    cp "Packaging/$sourceLanguage.lproj/Updater.strings" "$other/InfoPlist.strings"
    /usr/bin/plutil -lint "$other/InfoPlist.strings"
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
cp "$contents/Resources/Stein.icns" "$updater/Contents/Resources/Stein.icns"
version="$(/usr/bin/plutil -extract CFBundleShortVersionString raw "$contents/Info.plist")"
if [[ -n "${STEIN_LAB_ROOT:-}" ]]; then
    version="${STEIN_LAB_VERSION:?}"
    [[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || exit 1
    for name in Stein SteinUpdater; do
        plist="$out/$name.app/Contents/Info.plist"
        /usr/bin/plutil -replace CFBundleIdentifier -string "app.stein.lab.$name" "$plist"
        /usr/bin/plutil -replace CFBundleDisplayName -string "${name}Lab" "$plist"
        /usr/bin/plutil -replace CFBundleName -string "${name}Lab" "$plist"
        /usr/bin/plutil -insert SteinLabPrefix -string "$STEIN_LAB_ROOT/brew" "$plist"
        /usr/bin/plutil -replace CFBundleShortVersionString -string "$version" "$plist"
    done
    /usr/bin/plutil -replace CFBundleShortVersionString -string "$version" "$helper/Contents/Info.plist"
fi
for other in "$updater" "$helper"; do
    [[ "$(/usr/bin/plutil -extract CFBundleShortVersionString raw "$other/Contents/Info.plist")" == "$version" ]] || exit 1
done
/usr/bin/codesign --force --sign "$identity" "$updater"
/usr/bin/codesign --verify --deep --strict --verbose=2 "$updater"
/usr/bin/codesign --force --sign "$identity" --identifier app.stein.Stein.login "$contents/MacOS/SteinLogin"
/usr/bin/codesign --force --sign "$identity" --identifier app.stein.Stein.askpass "$helper"
/usr/bin/codesign --force --sign "$identity" "$app"
/usr/bin/codesign --verify --deep --strict --verbose=2 "$app"
# Archive only the two independently signed bundles.
printf '%s\n' Stein SteinUpdater | /usr/bin/xargs -P "$icon_jobs" -n 1 /bin/bash -ec '
    out=$1
    version=$2
    name=$3
    /usr/bin/ditto -c -k --keepParent --norsrc "$out/$name.app" "$out/$name-$version.zip"
    /usr/bin/shasum -a 256 "$out/$name-$version.zip"
' archive "$out" "$version"
printf '%s\n' "$app" "$updater"
