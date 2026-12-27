"""Safety checks for reusing a live ERPNext demo without touching its services."""

import importlib.util
from contextlib import redirect_stdout
import io
import json
from pathlib import Path
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location("erpnext_demo_launcher", Path(__file__).with_name("start.py"))
launcher = importlib.util.module_from_spec(spec)
spec.loader.exec_module(launcher)


class LauncherTests(unittest.TestCase):
    def test_healthy_server_reuse_never_runs_docker_or_setup(self):
        with patch.object(launcher, "healthy", return_value=True), patch.object(
            launcher, "private_run", side_effect=AssertionError("No service mutation expected")
        ):
            self.assertEqual(launcher.ensure_backend(), launcher.BASE_URL + launcher.PAGE)
            self.assertEqual(launcher.ensure_backend(setup=True), launcher.BASE_URL + launcher.PAGE)

    def test_read_only_check_does_not_start_unavailable_services(self):
        with patch.object(launcher, "healthy", return_value=False), patch.object(
            launcher, "private_run", side_effect=AssertionError("No service mutation expected")
        ), patch("sys.argv", ["start.py", "--check"]), redirect_stdout(io.StringIO()):
            self.assertEqual(launcher.main(), 1)

    def test_unknown_server_does_not_start_local_stack(self):
        with patch.object(launcher, "healthy", return_value=False), patch.object(
            launcher, "private_run", side_effect=AssertionError("No service mutation expected")
        ):
            with self.assertRaisesRegex(RuntimeError, "selected server is unavailable"):
                launcher.ensure_backend(base_url="http://127.0.0.1:18999")

    def test_diagnostics_stay_outside_public_demo_folder(self):
        self.assertFalse(launcher.STATE.is_relative_to(launcher.ROOT / "demo"))

    def test_setup_refuses_another_checkouts_existing_stack(self):
        metadata = [{"Mounts": [{
            "Type": "bind",
            "Destination": "/home/frappe/frappe-bench/apps/sarathy",
            "Source": "/another-checkout/Backend/frappe-bench-app/sarathy",
        }]}]
        with patch.object(launcher, "private_run", side_effect=["existing-id\n", json.dumps(metadata)]):
            with self.assertRaisesRegex(RuntimeError, "another checkout"):
                launcher.check_setup_location()

    def test_portable_bundle_explains_missing_backend_without_starting_services(self):
        with patch.object(launcher, "BACKEND", Path("/does-not-exist/Backend")), patch.object(
            launcher, "private_run", side_effect=AssertionError("No service mutation expected")
        ):
            with self.assertRaisesRegex(RuntimeError, "full Transit-App repository"):
                launcher.resume_existing()


if __name__ == "__main__":
    unittest.main()
