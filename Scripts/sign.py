#!/usr/bin/env python3
"""Seal Stein bundles with a pinned release identity or one ephemeral lab identity."""
from concurrent.futures import ThreadPoolExecutor
import hashlib
import os
from pathlib import Path
import plistlib
import re
import secrets
import stat
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
STORE = Path.home() / ".release-signing"
KEY = STORE / "Stein.p12"
PIN = ROOT / "Packaging/ReleaseSigner.sha256"
SIGNER = ROOT / ".build/SteinSigner"
OPENSSL = "/usr/bin/openssl"
VERSION = r"(?:0|[1-9][0-9]{0,8})(?:\.(?:0|[1-9][0-9]{0,8})){2}"


def require(ok, message):
    if not ok:
        raise SystemExit(message)


def run(*args, data=None, fds=()):
    return subprocess.run(args, input=data, stdout=subprocess.PIPE, check=True,
                          pass_fds=fds, timeout=120).stdout


def build_signer():
    SIGNER.parent.mkdir(exist_ok=True)
    require(not SIGNER.is_symlink() and SIGNER.parent.resolve() == SIGNER.parent, "Invalid signer location")
    run("/usr/bin/xcrun", "clang", "-fobjc-arc", "-Wall", "-Werror", "-mmacosx-version-min=15.0",
        ROOT / "Scripts/Signer.m", "-framework", "Foundation", "-framework", "Security", "-o", SIGNER)


def new_identity(lab):
    # No private PEM file, secret argument, or shell tracing. Only encrypted
    # PKCS#12 leaves this process for the persistent identity.
    title = "Stein Disposable Lab" if lab else "Stein Release Signing"
    pem = run(OPENSSL, "req", "-x509", "-newkey", "rsa:3072", "-sha256", "-nodes",
              "-days", "2" if lab else "7300", "-subj", "/CN=" + title,
              "-addext", "basicConstraints=critical,CA:FALSE",
              "-addext", "keyUsage=critical,digitalSignature",
              "-addext", "extendedKeyUsage=critical,codeSigning", "-keyout", "/dev/fd/1")
    cert = run(OPENSSL, "x509", "-outform", "der", data=pem)
    pin = hashlib.sha256(cert).hexdigest()
    password = secrets.token_hex(32).encode("ascii")
    reader, writer = os.pipe()
    try:
        with os.fdopen(writer, "wb") as pipe:
            pipe.write(password + b"\n")
        p12 = run(OPENSSL, "pkcs12", "-export", "-name", title, "-passout", f"fd:{reader}",
                  "-keypbe", "PBE-SHA1-3DES", "-certpbe", "PBE-SHA1-3DES",
                  "-macalg", "sha256", data=pem, fds=(reader,))
    finally:
        os.close(reader)
    return pin, password, p12


def check_login_keychain():
    default = run("/usr/bin/security", "default-keychain", "-d", "user").decode().strip().strip('"')
    require(Path(default) == Path.home() / "Library/Keychains/login.keychain-db",
            "Expected the user's login keychain as the default")


def check_store():
    info = STORE.lstat()
    require(STORE.resolve() == STORE and stat.S_ISDIR(info.st_mode) and info.st_uid == os.getuid()
            and stat.S_IMODE(info.st_mode) == 0o700, "Expected an owner-only ~/.release-signing directory (0700)")


def check_key(info):
    require(stat.S_ISREG(info.st_mode) and info.st_uid == os.getuid() and info.st_nlink == 1
            and info.st_size > 0 and stat.S_IMODE(info.st_mode) == 0o400
            and info.st_flags & stat.UF_IMMUTABLE, "Expected a private, locked Stein.p12 (0400, uchg)")


def save_key(payload):
    # Only lock this project's key. Other projects must still be able to add theirs.
    check_store()
    flags = os.O_WRONLY | os.O_CREAT | os.O_EXCL | os.O_NOFOLLOW
    with os.fdopen(os.open(KEY, flags, 0o400), "wb") as file:
        file.write(payload)
        file.flush()
        os.fsync(file.fileno())
        os.fchmod(file.fileno(), 0o400)
        info = os.fstat(file.fileno())
        require(os.path.samestat(info, KEY.lstat()), "Signing key changed during creation")
        os.chflags(KEY, info.st_flags | stat.UF_IMMUTABLE, follow_symlinks=False)
        check_key(os.fstat(file.fileno()))


def read_key():
    check_store()
    info = KEY.lstat()
    check_key(info)
    with os.fdopen(os.open(KEY, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK), "rb") as file:
        current = os.fstat(file.fileno())
        require(os.path.samestat(info, current), "Signing key changed while opening")
        check_key(current)
        return file.read()


def default_mode():
    if os.getenv("STEIN_SIGN_IDENTITY"):
        return "development"
    try:
        KEY.lstat()
    except FileNotFoundError:
        return "development"
    # A broken link or insecure key must fail release validation, never downgrade silently.
    return "release"


def initialize():
    require(not KEY.exists() and not KEY.is_symlink() and not PIN.exists() and not PIN.is_symlink(),
            "Refusing to rotate an existing identity")
    check_login_keychain()
    STORE.mkdir(mode=0o700, exist_ok=True)
    check_store()
    pin, password, payload = new_identity(False)
    run(SIGNER, "check", pin, data=password + payload)
    run(SIGNER, "initialize", pin, data=password + payload)
    save_key(payload)
    with PIN.open("x") as file:
        file.write(pin + "\n")
    print("Stored encrypted release identity. Public certificate SHA-256:", pin)


def workers(count):
    # Reserve half of available pages and budget 256 MiB per verifier/archiver.
    vm = run("/usr/bin/vm_stat").decode()
    size = int(re.search(r"page size of (\d+)", vm)[1])
    pages = sum(int(v) for v in re.findall(r"Pages (?:free|inactive):\s+(\d+)", vm))
    return min(count, max(1, int(os.getenv("STEIN_BUILD_JOBS", "4"))),
               max(1, (os.cpu_count() or 1) - 1), max(1, pages * size // (512 * 1024**2)))


def leaf(path):
    with tempfile.TemporaryDirectory() as temp:
        prefix = temp + "/cert"
        run("/usr/bin/codesign", "--display", "--extract-certificates=" + prefix, path)
        return hashlib.sha256(Path(prefix + "0").read_bytes()).hexdigest()


def targets(app, lab):
    require(app.name in ("Stein.app", "SteinUpdater.app") and not app.is_symlink(), "Invalid app")
    contents = app / "Contents"
    info = plistlib.loads((contents / "Info.plist").read_bytes())
    name, identifier = app.stem, info["CFBundleIdentifier"]
    expected = "app.stein." + name
    if lab:
        prefix = Path(info["SteinLabPrefix"])
        require(prefix == Path(os.environ["STEIN_LAB_ROOT"]) / "brew" and prefix.name == "brew"
                and prefix.parent.parent == Path.home() / "Applications"
                and re.fullmatch(r"stein-dual\.[A-Za-z0-9]+", prefix.parent.name), "Invalid lab prefix")
        expected = "app.stein.lab." + prefix.parent.name.replace(".", "-") + "." + name
    require(identifier == expected and ("SteinLabPrefix" in info) == lab, "Wrong application identity")
    require(re.fullmatch(VERSION, info["CFBundleShortVersionString"])
            and info.get("SteinHandoffProtocols") == [1], "Invalid version or protocol")
    if name == "Stein":
        yield contents / "MacOS/SteinLogin", identifier + ".login"
        yield contents / "Helpers/SteinAskPass.app", identifier + ".askpass"
    yield app, identifier


def archive(app):
    info = plistlib.loads((app / "Contents/Info.plist").read_bytes())
    version = info["CFBundleShortVersionString"]
    path = app.parent / f"{app.stem}-{version}.zip"
    require(not path.is_symlink(), "Invalid ZIP destination")
    run("/usr/bin/ditto", "-c", "-k", "--keepParent", "--norsrc", app, path)
    return run("/usr/bin/shasum", "-a", "256", path).decode().strip()


def seal(apps, mode):
    require(1 <= len(apps) <= 8 and len(set(apps)) == len(apps), "Invalid signing batch")
    require(mode in ("development", "release", "lab"), "Unknown mode")
    lab = mode == "lab"
    codes = [item for app in apps for item in targets(app, lab)]
    identity = os.getenv("STEIN_SIGN_IDENTITY", "-")
    if lab:
        pin, password, payload = new_identity(True)
        secret = password + payload
    elif mode == "release":
        pin = PIN.read_text().strip()
        require(re.fullmatch("[a-f0-9]{64}", pin), "Invalid release pin")
        check_login_keychain()
        secret = read_key()
        mode = "local"
    else:
        pin = None
    # Sign the innermost code first. Never accept an ad hoc fallback on the release path.
    if mode == "development":
        for path, identifier in codes:
            run("/usr/bin/codesign", "--force", "--sign", identity, "--identifier", identifier, path)
        if identity != "-":
            pin = leaf(apps[0])
    if pin:
        for app in apps:
            run("/usr/bin/plutil", "-replace", "SteinSignerSHA256", "-string", pin, app / "Contents/Info.plist")
        if mode == "development":
            for app in apps:
                run("/usr/bin/codesign", "--force", "--sign", identity, app)
        else:
            run(SIGNER, mode, pin, *(value for pair in codes for value in pair), data=secret)
    def verify(pair):
        path, identifier = pair
        run("/usr/bin/codesign", "--verify", "--strict", "--deep", "-R=identifier \"" + identifier + "\"", path)
        if pin:
            require(leaf(path) == pin, f"Unexpected signer for {path.name}")
    with ThreadPoolExecutor(max_workers=workers(len(codes))) as pool:
        list(pool.map(verify, codes))
        for result in pool.map(archive, apps):
            print(result)


if __name__ == "__main__":
    os.umask(0o077)
    require(len(sys.argv) >= 2, "Expected initialize, release, lab or development")
    mode = default_mode() if sys.argv[1] == "auto" else sys.argv[1]
    require(mode in ("initialize", "release", "lab", "development"), "Unknown signing mode")
    if mode == "development":
        print("Local development build. Use STEIN_SIGNING=release for distribution.", file=sys.stderr)
    if mode in ("initialize", "release"):
        require("CI" not in os.environ, "Sign releases only on the maintainer’s Mac")
    if mode != "development":
        build_signer()
    if mode == "initialize":
        require(len(sys.argv) == 2, "Unexpected arguments")
        initialize()
    else:
        seal([Path(x).absolute() for x in sys.argv[2:]], mode)
