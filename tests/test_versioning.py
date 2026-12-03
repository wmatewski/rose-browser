import importlib.util
import pathlib
import sys
import unittest

MODULE = pathlib.Path(__file__).parents[1] / "packaging" / "versioning.py"
SPEC = importlib.util.spec_from_file_location("rose_versioning", MODULE)
versioning = importlib.util.module_from_spec(SPEC)
sys.modules[SPEC.name] = versioning
SPEC.loader.exec_module(versioning)


class PackageVersionTests(unittest.TestCase):
    def test_development_versions_map_to_each_package_manager(self):
        value = versioning.native_versions("0.1.0-dev.10")
        self.assertEqual(value.package_name, "rose-browser-dev")
        self.assertEqual(value.apt, "0.1.0~dev.10")
        self.assertEqual((value.rpm_version, value.rpm_release), ("0.1.0", "0.dev.10"))
        self.assertEqual((value.pacman_pkgver, value.pacman_pkgrel), ("0.1.0.dev.10", "1"))

    def test_development_serial_must_increase(self):
        current = versioning.native_versions("0.1.0-dev.2")
        versioning.ensure_monotonic(current, "0.1.0-dev.1")
        with self.assertRaisesRegex(ValueError, "serial must increase"):
            versioning.ensure_monotonic(current, "0.1.0-dev.2")
        with self.assertRaisesRegex(ValueError, "cannot move backwards"):
            versioning.ensure_monotonic(current, "0.2.0-dev.1")

    def test_stable_versions_map_to_distinct_package(self):
        value = versioning.native_versions("1.2.3")
        self.assertEqual(value.package_name, "rose-browser")
        self.assertEqual(value.apt, "1.2.3")
        self.assertEqual((value.rpm_version, value.rpm_release), ("1.2.3", "1"))
        self.assertEqual(value.pacman_pkgver, "1.2.3")

    def test_invalid_or_cross_channel_versions_are_rejected(self):
        with self.assertRaises(ValueError):
            versioning.native_versions("0.1.0-dev.01")
        with self.assertRaisesRegex(ValueError, "different channels"):
            versioning.ensure_monotonic(versioning.native_versions("1.0.0"), "0.1.0-dev.1")


if __name__ == "__main__":
    unittest.main()
