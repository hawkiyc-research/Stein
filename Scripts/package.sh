#!/bin/bash
# Assemble a local, self-contained macOS application. No installation or launch.
set -euo pipefail
cd "$(dirname "$0")/.."
requested="${STEIN_BUILD_JOBS:-4}"
[[ "$requested" =~ ^[1-9][0-9]*$ ]] || exit 2
# Reserve at least half the available pages and budget 1 GiB per Swift frontend.
workers=$(/usr/bin/vm_stat | /usr/bin/awk -v cpu="$(/usr/sbin/sysctl -n hw.ncpu)" -v jobs="$requested" '
    NR == 1 { page = $(NF - 1) }
    /^Pages (free|inactive):/ { pages += $3 }
    END {
        memory = int(pages * page / (2 * 1024 * 1024 * 1024))
        if (jobs > cpu - 1) jobs = cpu - 1
        if (jobs > memory) jobs = memory
        print (jobs > 1 ? int(jobs) : 1)
    }
')
export STEIN_BUILD_JOBS="$workers"
component="${STEIN_COMPONENT:-both}"
case "$component" in both|stein|stein-updater) ;; *) exit 2;; esac
# The encrypted identity stays outside the project. Only the local signer reads it.
flags=(-c release)
if [[ -n "${STEIN_LAB_ROOT:-}" ]]; then
    [[ "$STEIN_LAB_ROOT" == "$HOME/Applications/stein-dual."* && -d "$STEIN_LAB_ROOT/brew" ]] || exit 1
    [[ "$STEIN_OUTPUT_DIR" =~ ^/private/tmp/stein-dual\.[A-Za-z0-9]+/ ]] || exit 1
    flags+=(--scratch-path "$PWD/.build/lab-build" -Xswiftc -DSTEIN_LAB)
    [[ "$component" == both ]]
    case "$STEIN_LAB_STAGE" in
        base) flags+=(-Xswiftc -DSTEIN_LAB_FIRST) ;;
        middle) flags+=(-Xswiftc -DSTEIN_LAB_MIDDLE) ;;
        final) ;;
        *) exit 1 ;;
    esac
fi
swift build "${flags[@]}" -j "$workers"
bin="$(swift build "${flags[@]}" --show-bin-path)"
out="${STEIN_OUTPUT_DIR:-$PWD/dist}"
app="$out/Stein.app"
updater="$out/SteinUpdater.app"
# Assemble shared resources in scratch space for any unselected component.
# Never overwrite its previously signed archive or bundle in the output directory.
if [[ "$component" == stein ]]; then updater="$(mktemp -d "$PWD/.build/skip-updater.XXXXXXXX")/SteinUpdater.app"; fi
if [[ "$component" == stein-updater ]]; then app="$(mktemp -d "$PWD/.build/skip-main.XXXXXXXX")/Stein.app"; fi
if [[ -e "$updater" ]]; then
    [[ ! -L "$updater" && "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$updater/Contents/Info.plist")" == "app.stein.SteinUpdater" ]] || exit 1
fi
mkdir -p "$updater/Contents/MacOS" "$updater/Contents/Resources"
cp Packaging/SteinUpdater-Info.plist "$updater/Contents/Info.plist"
cp "$bin/SteinUpdater" "$updater/Contents/MacOS/"
contents="$app/Contents"
helper="$contents/Helpers/SteinAskPass.app"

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
# AskPass shares Stein's release. The companion has its own version and build.
if [[ -n "${STEIN_LAB_ROOT:-}" ]]; then
    for name in Stein SteinUpdater; do
        plist="$out/$name.app/Contents/Info.plist"
        label="${name}SignedLab"
        id="${STEIN_LAB_ROOT##*/}"
        /usr/bin/plutil -replace CFBundleIdentifier -string "app.stein.lab.${id/./-}.$name" "$plist"
        /usr/bin/plutil -replace CFBundleDisplayName -string "$label" "$plist"
        /usr/bin/plutil -replace CFBundleName -string "$label" "$plist"
        /usr/bin/plutil -insert SteinLabPrefix -string "$STEIN_LAB_ROOT/brew" "$plist"
        version="$STEIN_LAB_MAIN"
        if [[ "$name" == SteinUpdater ]]; then version="$STEIN_LAB_UPDATER"; fi
        /usr/bin/plutil -replace CFBundleShortVersionString -string "$version" "$plist"
        /usr/bin/plutil -replace CFBundleVersion -string "$STEIN_LAB_BUILD" "$plist"
    done
    /usr/bin/plutil -replace CFBundleIdentifier -string "app.stein.lab.${id/./-}.Stein.askpass" "$helper/Contents/Info.plist"
fi
for key in CFBundleShortVersionString CFBundleVersion; do
    /usr/bin/plutil -replace "$key" -string "$(/usr/bin/plutil -extract "$key" raw "$contents/Info.plist")" "$helper/Contents/Info.plist"
done
if [[ -n "${STEIN_LAB_ROOT:-}" || "${STEIN_ASSEMBLE_ONLY:-0}" == 1 ]]; then
    echo "Assembly only. Run the signing step before distribution."
    exit 0
fi
targets=()
if [[ "$component" != stein-updater ]]; then targets+=("$app"); fi
if [[ "$component" != stein ]]; then targets+=("$updater"); fi
mode="${STEIN_SIGNING:-development}"
if [[ -z "${STEIN_SIGNING:-}" && -z "${STEIN_SIGN_IDENTITY:-}" && -e "$HOME/Library/Application Support/Stein Signing/Release.p12" ]]; then
    mode=release
fi
case "$mode" in
    development) echo "Local development build. Use STEIN_SIGNING=release for distribution." >&2 ;;
    release) ;;
    *) exit 2 ;;
esac
/usr/bin/python3 -I Scripts/sign.py "$mode" "${targets[@]}"
