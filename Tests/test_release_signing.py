"""Exercise on-disk protection with inert data and an isolated directory."""
import importlib.util
import os
from pathlib import Path
import stat
import sys
import tempfile
import unittest
from unittest.mock import patch


spec = importlib.util.spec_from_file_location("sign", Path(__file__).resolve().parents[1] / "Scripts/sign.py")
sign = importlib.util.module_from_spec(spec)
spec.loader.exec_module(sign)


@unittest.skipUnless(sys.platform == "darwin", "Requires macOS file flags")
class ReleaseKeyTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        root = Path(tmp.name).resolve()
        self.store = root / ".release-signing"
        self.key = self.store / "Stein.p12"
        self.pin = root / "test.sha256"
        overrides = patch.multiple(sign, STORE=self.store, KEY=self.key, PIN=self.pin)
        overrides.start()
        self.addCleanup(overrides.stop)
        self.addCleanup(self.unlock_fixture)

    def unlock_fixture(self):
        if self.key.is_file() and not self.key.is_symlink():
            os.chflags(self.key, 0, follow_symlinks=False)

    def test_initialize_locks_only_the_new_key_and_prevents_rotation(self):
        with patch.object(sign, "new_identity", return_value=("a" * 64, b"mock", b"inert")), \
                patch.object(sign, "run"), patch.object(sign, "check_login_keychain"):
            sign.initialize()
            self.assertEqual(stat.S_IMODE(self.store.stat().st_mode), 0o700)
            self.assertFalse(self.store.stat().st_flags & stat.UF_IMMUTABLE)
            self.assertEqual(stat.S_IMODE(self.key.stat().st_mode), 0o400)
            self.assertTrue(self.key.stat().st_flags & stat.UF_IMMUTABLE)
            self.assertEqual(sign.read_key(), b"inert")
            with self.assertRaises(PermissionError):
                self.key.rename(self.store / "moved")
            with self.assertRaises(SystemExit):
                sign.initialize()
            with self.assertRaises(FileExistsError):
                sign.save_key(b"other")
            self.assertEqual(sign.read_key(), b"inert")
            (self.store / "another-project").touch()

    def test_unlocked_key_is_rejected_even_when_read_only(self):
        self.store.mkdir(mode=0o700)
        self.key.write_bytes(b"inert")
        for mode in (0o600, 0o400):
            self.key.chmod(mode)
            with self.assertRaises(SystemExit):
                sign.read_key()

    def test_directory_and_key_links_are_rejected(self):
        self.store.mkdir(mode=0o700)
        self.key.symlink_to(self.pin)
        with patch.dict(os.environ, STEIN_SIGN_IDENTITY=""):
            self.assertEqual(sign.default_mode(), "release")
        with self.assertRaises(SystemExit):
            sign.read_key()
        with self.assertRaises(FileExistsError):
            sign.save_key(b"inert")
        self.assertFalse(self.pin.exists())
        alias = self.store.parent / "alias"
        alias.symlink_to(self.store)
        with patch.object(sign, "STORE", alias), self.assertRaises(SystemExit):
            sign.check_store()

    def test_auto_selection_and_directory_permissions(self):
        self.store.mkdir(mode=0o700)
        with patch.dict(os.environ, STEIN_SIGN_IDENTITY=""):
            self.assertEqual(sign.default_mode(), "development")
            sign.save_key(b"inert")
            self.assertEqual(sign.default_mode(), "release")
        with patch.dict(os.environ, STEIN_SIGN_IDENTITY="test"):
            self.assertEqual(sign.default_mode(), "development")
        self.store.chmod(0o750)
        with self.assertRaises(SystemExit):
            sign.read_key()


if __name__ == "__main__":
    unittest.main()
