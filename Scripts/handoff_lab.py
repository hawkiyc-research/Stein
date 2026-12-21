"""Run three real, sequential upgrades against only the isolated, signed lab apps."""
from concurrent.futures import ThreadPoolExecutor
import hashlib
import json
import os
from pathlib import Path
import plistlib
import re
import subprocess
import sys
import time

root = Path(os.environ["STEIN_LAB_ROOT"])
source, builds = map(Path, sys.argv[1:])
prefix = root / "brew"
recipes = prefix / "Library/Taps/hawkiyc-research/homebrew-tap/Casks"
apps = {"stein": root / "apps/SteinSignedLab.app",
        "stein-updater": prefix / "libexec/stein/SteinUpdaterSignedLab.app"}
names = {"stein": "Stein", "stein-updater": "SteinUpdater"}
stages = {"stein": {"0.5.0": "base", "0.5.1": "middle", "0.6.0": "final"},
          "stein-updater": {"0.5.0": "base", "0.5.2": "middle", "0.5.3": "final"}}
# At most two streaming file readers, with 64 MiB headroom per reader.
pages = subprocess.check_output(["/usr/bin/vm_stat"], text=True, timeout=10)
available = sum(int(v) for v in re.findall(r"Pages (?:free|inactive):\s+(\d+)", pages))
available *= int(re.search(r"page size of (\d+)", pages)[1])
workers = max(1, min(int(os.getenv("STEIN_BUILD_JOBS", "4")), 2, os.cpu_count() or 1, available // (128 * 1024**2)))


def require(ok, reason):
    if not ok:
        raise RuntimeError(reason)


def command(*args):
    return subprocess.run(args, check=True, stdout=subprocess.PIPE, text=True, timeout=180).stdout.strip()


def identifier(token):
    return "app.stein.lab." + root.name.replace(".", "-") + "." + names[token]


def sha(path):
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def recipe(item):
    token, version = item
    name = names[token]
    archive = builds / stages[token][version] / f"{name}-{version}.zip"
    text = (source / "Casks" / (token + ".rb")).read_text()
    for key, value in [("version", version), ("sha256", sha(archive)), ("url", archive.as_uri())]:
        text, count = re.subn(rf'^  {key} "[^"]+"$', f'  {key} "{value}"', text, flags=re.M)
        require(count == 1, "Unexpected recipe")
    text = text.replace("app.stein." + name, identifier(token))
    text = text.replace('  app "Stein.app"', '  app "Stein.app", target: "SteinSignedLab.app"')
    text = text.replace("/libexec/stein/SteinUpdater.app", "/libexec/stein/SteinUpdaterSignedLab.app")
    text = re.sub(r"  zap trash: \[.*?\]\n", "", text, flags=re.S)
    require(f'{name}SignedLab.app"' in text and f'uninstall quit: "{identifier(token)}"' in text,
            "Unexpected test destination")
    (recipes / (token + ".rb")).write_text(text)


def inspect(item):
    token, version = item
    name, path = names[token], apps[token]
    original = builds / stages[token][version] / f"{name}.app"
    receipt = prefix / "Caskroom" / token / ".metadata/INSTALL_RECEIPT.json"
    info = plistlib.loads((path / "Contents/Info.plist").read_bytes())
    require(info["CFBundleShortVersionString"] == version and info["CFBundleIdentifier"] == identifier(token)
            and info["SteinLabPrefix"] == str(prefix) and not path.is_symlink(), "Wrong application")
    require(json.loads(receipt.read_bytes())["source"]["version"] == version, "Wrong receipt")
    binary = path / "Contents/MacOS" / name
    require(sha(binary) == sha(original / "Contents/MacOS" / name), "Wrong executable")
    command("/usr/bin/codesign", "--verify", "--deep", "--strict", path)
    return dict(version=version, executable=sha(binary), receipt=sha(receipt), inode=binary.stat().st_ino,
                receipt_inode=receipt.stat().st_ino, signer=info["SteinSignerSHA256"])


def snapshot(versions, pool):
    actual = dict(zip(versions, pool.map(inspect, versions.items())))
    require(len({app["signer"] for app in actual.values()}) == 1, "Signer mismatch")
    return actual


def logs():
    return {f for p in ["stein-*.log", "updater-*.log"] for f in root.glob(p)}


def wait_for_finish(label, existing, changes):
    deadline = time.monotonic() + 900
    while time.monotonic() < deadline:
        current = logs() - existing
        lines = "\n".join(f.read_text() for f in sorted(current))
        if "UpdateStatus.failed(" in lines:
            raise RuntimeError(f"Failed {label} upgrade. Inspect {root} before retrying.")
        if "lab finished" in lines:
            main = "stein" in changes
            require("one selection for " in lines and "post-update permissions allowed" in lines,
                    "Missing selection or permissions")
            require(("acknowledged PID" in lines) == main, "Unexpected handoff")
            verified = set(re.findall(r"/tap\|(stein(?:-updater)?) .*?verified", lines))
            require(verified == set(changes), f"Wrong verified components: {verified}")
            start = re.findall(r"start PID (\d+)", lines)
            result = re.findall(r"result PID (\d+)", lines)
            require(result and len(result) == 1 and start and ((result[0] != start[-1]) == main),
                    "Unexpected main process change")
            if main:
                require("acknowledged PID " + result[0] in lines, "Unconfirmed main process")
            for _ in range(60):
                if all(subprocess.run(["/usr/bin/pgrep", "-f", "^" + re.escape(str(p)) + "/Contents/MacOS/"],
                                      stdout=subprocess.DEVNULL).returncode == 1 for p in apps.values()):
                    return dict(start=start[-1], result=result[0], verified=sorted(verified),
                                logs=sorted(f.name for f in current))
                time.sleep(0.25)
            raise RuntimeError("Test process still running")
        time.sleep(1)
    raise RuntimeError(f"Timeout observing {label}. Do not interrupt an active Homebrew operation.")


def main():
    require(root == root.resolve() and root.parent == Path.home() / "Applications"
            and re.fullmatch(r"stein-dual\.[a-zA-Z0-9]+", root.name)
            and command("brew", "--prefix") == str(prefix)
            and os.environ["XDG_CONFIG_HOME"] == str(root / "config")
            and os.environ["HOMEBREW_CASK_OPTS"] == "--appdir=" + str(root / "apps")
            and not (root / "run").exists(), "Invalid isolated environment")
    versions = {"stein": "0.5.0", "stein-updater": "0.5.0"}
    with ThreadPoolExecutor(max_workers=workers) as pool:
        list(pool.map(recipe, versions.items()))
        # Both preview and postflight may resolve pkgconf even for a cask-only plan.
        # Never extend trust in the user's primary Homebrew configuration.
        command("brew", "trust", "--formula", "homebrew/core/pkgconf")
        command("brew", "trust", "--cask", "hawkiyc-research/tap/stein-updater", "hawkiyc-research/tap/stein")
        print(command("brew", "install", "--cask", "hawkiyc-research/tap/stein"), flush=True)
        before = snapshot(versions, pool)
        print("Allow App Management for SteinSignedLab and SteinUpdaterSignedLab only.", flush=True)
        # The next round must start from the precise receipts and binaries left by the last one.
        for label, changes in [("main", {"stein": "0.5.1"}), ("updater", {"stein-updater": "0.5.2"}),
                               ("both", {"stein": "0.6.0", "stein-updater": "0.5.3"})]:
            list(pool.map(recipe, changes.items()))
            existing = logs()
            flag = root / "run"
            try:
                flag.touch(exist_ok=False)
                command("/usr/bin/open", "-g", "-n", apps["stein"])
                result = wait_for_finish(label, existing, changes)
            finally:
                if flag.is_file():
                    flag.rename(root / ("finished-" + label))
            versions.update(changes)
            after = snapshot(versions, pool)
            for token in versions:
                if token in changes:
                    require(before[token]["executable"] != after[token]["executable"], "Unchanged binary")
                else:
                    require(before[token] == after[token], "Companion reinstalled unexpectedly")
            require(before["stein"]["signer"] == after["stein"]["signer"], "Signing identity changed")
            (root / (label + ".json")).write_text(json.dumps(dict(before=before, after=after, **result), indent=2))
            print(label, versions, result, flush=True)
            before = after


if __name__ == "__main__":
    main()
