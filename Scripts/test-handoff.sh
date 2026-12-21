#!/bin/bash
# Interactive integration test on a disposable Homebrew prefix with two independent TCC clients.
set -euo pipefail
cd "$(dirname "$0")/.."
source_tap="${STEIN_TEST_TAP:-$PWD/../homebrew-tap}"
source_brew="${STEIN_TEST_BREW:-$(brew --repository)}"
test -f "$source_tap/Casks/stein-updater.rb"
test -d "$source_brew/.git"
test -d "$source_brew/Library/Homebrew/vendor/portable-ruby/current"
mkdir -p "$HOME/Applications"
root="$(mktemp -d "$HOME/Applications/stein-dual.XXXXXXXX")"
archives="$(mktemp -d /private/tmp/stein-dual.XXXXXXXX)"
echo "Lab prefix and logs: $root"
echo "Build artifacts: $archives"
export STEIN_LAB_ROOT="$root" STEIN_COMPONENT=both
git clone -q --local --no-hardlinks "$source_brew" "$root/brew"
ditto "$source_brew/Library/Homebrew/vendor/portable-ruby" "$root/brew/Library/Homebrew/vendor/portable-ruby"
tap="$root/brew/Library/Taps/hawkiyc-research/homebrew-tap"
mkdir -p "$root"/{apps,cache,config/homebrew,logs,staging,brew/Cellar} "$tap/Casks"
git -C "$tap" init -q -b main
export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INSTALL_FROM_API=1 HOMEBREW_NO_ANALYTICS=1
export HOMEBREW_NO_INSTALL_CLEANUP=1 HOMEBREW_NO_SUDO=1 HOMEBREW_NO_ENV_HINTS=1
export HOMEBREW_TEMP="$root/staging" HOMEBREW_CASK_OPTS="--appdir=$root/apps"
export HOMEBREW_LOGS="$root/logs" HOMEBREW_CACHE="$root/cache" XDG_CONFIG_HOME="$root/config"
core=Library/Taps/homebrew/homebrew-core
# Homebrew derives formula trust from the remote. Preserve the official
# origin on a local clone or a successful upgrade may report a postflight error.
official=https://github.com/Homebrew/homebrew-core
if [[ -d "$source_brew/$core/.git" ]] &&
   [[ "$(git -C "$source_brew/$core" remote get-url origin)" =~ ^https://github[.]com/Homebrew/homebrew-core([.]git)?$ ]]; then
    git clone -q --local --no-hardlinks "$source_brew/$core" "$root/brew/$core"
    git -C "$root/brew/$core" remote set-url origin "$official.git"
else
    git clone -q --depth=1 https://github.com/Homebrew/homebrew-core.git "$root/brew/$core"
fi
# SwiftPM and iconutil use shared outputs. Complete each build before changing flags.
assemble() {
    STEIN_LAB_STAGE="$1" STEIN_LAB_BUILD="$2" STEIN_LAB_MAIN="$3" STEIN_LAB_UPDATER="$4" \
    STEIN_OUTPUT_DIR="$archives/$1" bash Scripts/package.sh
}
assemble base 101 0.5.0 0.5.0
assemble middle 102 0.5.1 0.5.2
assemble final 103 0.6.0 0.5.3
/usr/bin/python3 -I Scripts/sign.py lab "$archives"/{base,middle,final}/{Stein,SteinUpdater}.app
export PATH="$root/brew/bin:/usr/bin:/bin:/usr/sbin:/sbin"
[[ "$(command -v brew)" == "$root/brew/bin/brew" && "$(brew --prefix)" == "$root/brew" ]]
/usr/bin/python3 -I Scripts/handoff_lab.py "$source_tap" "$archives"
