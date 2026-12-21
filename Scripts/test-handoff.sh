#!/bin/bash
# Interactive, real-Cask integration test. Never install or grant access to the production IDs.
set -euo pipefail
cd "$(dirname "$0")/.."
source_tap="${STEIN_TEST_TAP:-$PWD/../homebrew-tap}"
source_brew="$(brew --repository)"
test -f "$source_tap/Casks/stein-updater.rb"
test -d "$source_brew/.git"
test -d "$source_brew/Library/Homebrew/vendor/portable-ruby/current"
mkdir -p "$HOME/Applications"
root="$(mktemp -d "$HOME/Applications/stein-dual.XXXXXXXX")"
archives="$(mktemp -d /private/tmp/stein-dual.XXXXXXXX)"
echo "Lab prefix and logs: $root"
echo "Build artifacts: $archives"
# Launch Services does not reliably resolve the IDs of apps installed in /private/tmp.
# Keep only the build outputs there. Never register the production login helper.
export STEIN_LAB_ROOT="$root"
git clone -q --local --no-hardlinks "$source_brew" "$root/brew"
ditto "$source_brew/Library/Homebrew/vendor/portable-ruby" "$root/brew/Library/Homebrew/vendor/portable-ruby"
tap="$root/brew/Library/Taps/hawkiyc-research/homebrew-tap"
mkdir -p "$root"/{apps,cache,config/homebrew,logs,staging,brew/Cellar} "$tap/Casks"
git -C "$tap" init -q -b main
# SwiftPM and iconutil share their build outputs. Finish each version before changing flags.
for version in 0.5.0 0.5.1; do
    STEIN_LAB_VERSION="$version" STEIN_OUTPUT_DIR="$archives/$version" bash Scripts/package.sh
done
export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INSTALL_FROM_API=1 HOMEBREW_NO_ANALYTICS=1
export HOMEBREW_NO_INSTALL_CLEANUP=1 HOMEBREW_NO_SUDO=1 HOMEBREW_NO_ENV_HINTS=1
export HOMEBREW_TEMP="$root/staging" HOMEBREW_CASK_OPTS="--appdir=$root/apps"
export HOMEBREW_LOGS="$root/logs" HOMEBREW_CACHE="$root/cache" XDG_CONFIG_HOME="$root/config"
export PATH="$root/brew/bin:/usr/bin:/bin:/usr/sbin:/sbin"
[[ "$(command -v brew)" == "$root/brew/bin/brew" && "$(brew --prefix)" == "$root/brew" ]]
# Pre-fetch a shallow tree so a dry-run cannot start a full clone during the test.
git clone -q --depth=1 https://github.com/Homebrew/homebrew-core.git "$root/brew/Library/Taps/homebrew/homebrew-core"
lab_recipes() {
    /usr/bin/python3 -I - "$source_tap" "$tap" "$archives" "$1" <<'PY'
import hashlib
from pathlib import Path
import re
import sys

source, dest, builds = map(Path, sys.argv[1:4])
version = sys.argv[4]
for name, token in [("Stein", "stein"), ("SteinUpdater", "stein-updater")]:
    archive = builds / version / f"{name}-{version}.zip"
    digest = hashlib.sha256()
    with archive.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
    text = (source / "Casks" / f"{token}.rb").read_text()
    for key, value in [("version",version), ("sha256",digest.hexdigest()), ("url",archive.as_uri())]:
        text, count = re.subn(rf'^  {key} "[^"]+"$', f'  {key} "{value}"', text, flags=re.M)
        if count != 1:
            raise ValueError(f"Unexpected recipe field {key}")
    text = text.replace("app.stein.Stein","app.stein.lab.Stein")
    text = text.replace('  app "Stein.app"', '  app "Stein.app", target: "SteinLab.app"')
    text = text.replace("/libexec/stein/SteinUpdater.app","/libexec/stein/SteinUpdaterLab.app")
    text = re.sub(r"  zap trash: \[.*?\]\n", "", text, flags=re.S)
    if f'{name}Lab.app"' not in text or f'uninstall quit: "app.stein.lab.{name}"' not in text:
        raise ValueError("Unsafe lab identity or destination")
    (dest / "Casks" / f"{token}.rb").write_text(text)
PY
}
lab_recipes 0.5.0
brew install --cask hawkiyc-research/tap/stein-updater hawkiyc-research/tap/stein
main="$root/apps/SteinLab.app"
helper="$root/brew/libexec/stein/SteinUpdaterLab.app"
verify_pair() {
    local version="$1" component path
    for component in Stein SteinUpdater; do
        path="$main"
        if [[ "$component" == SteinUpdater ]]; then path="$helper"; fi
        [[ "$(plutil -extract CFBundleIdentifier raw "$path/Contents/Info.plist")" == "app.stein.lab.$component" ]]
        [[ "$(plutil -extract CFBundleShortVersionString raw "$path/Contents/Info.plist")" == "$version" ]]
        codesign --verify --deep --strict "$path"
        cmp "$path/Contents/MacOS/$component" "$archives/$version/$component.app/Contents/MacOS/$component"
    done
    [[ "$(brew list --cask --versions | LC_ALL=C sort)" == "$(printf 'stein %s\nstein-updater %s' "$version" "$version")" ]]
}
verify_pair 0.5.0
lab_recipes 0.5.1
open -n "$main"
echo 'Allow only the two Lab apps. Check that turning off SteinUpdaterLab disables Check for Updates, then enable it again.'
echo 'If a replacement needs fresh approval, allow the named Lab app in App Management and retry only failed items.'
read -r -p 'Press Return to test both upgrades with the real Homebrew CLI. ' unused
disarm() {
    if [[ -f "$root/run" ]]; then mv "$root/run" "$root/finished"; fi
}
trap disarm EXIT
touch "$root/run"
# This bounds observation only. Never interrupt an active brew process.
for ((i=0;i<600;i++)); do
    if grep -q 'acknowledged PID' "$root"/updater-*.log 2>/dev/null && grep -q 'result PID .* version 0.5.1' "$root"/stein-*.log 2>/dev/null; then
        verify_pair 0.5.1
        grep -q 'one selection for .*stein.*stein' "$root"/stein-*.log
        grep -q 'tap|stein .*verified' "$root"/stein-*.log
        grep -q 'tap|stein-updater .*verified' "$root"/stein-*.log
        echo "Both upgrades verified. Quit SteinLab and remove the Lab grants and test folders when finished."
        exit 0
    fi
    sleep 1
done
echo "No acknowledged return within 10 minutes. Inspect $root and the Lab UI." >&2
exit 1
