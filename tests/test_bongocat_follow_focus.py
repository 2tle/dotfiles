"""Run with python3 -m unittest discover -s tests."""
import ast
from pathlib import Path
import struct
import tempfile
import textwrap
import unittest
from unittest.mock import patch


SOURCE = Path(__file__).resolve().parents[1] / "modules/nixos/bongocat-follow-focus.nix"
script = textwrap.dedent(SOURCE.read_text().split("''\n", 1)[1].rsplit("''", 1)[0])
tree = ast.parse(script)
# Load helpers without starting the service or requiring a Wayland session.
tree.body = [node for node in tree.body if isinstance(
    node, (ast.Import, ast.ImportFrom, ast.FunctionDef, ast.Assign)
)]
module = {}
exec(compile(tree, str(SOURCE), "exec"), module)


class MenuBarPlacementTests(unittest.TestCase):
    def target(self, monitors, window):
        responses = {"monitors": monitors, "activewindow": window}
        with patch.dict(module, hypr_json=responses.get):
            return module["pick_target"]()

    def test_tracks_window_between_menu_groups(self):
        monitors = [{"id": 0, "name": "DP-1", "x": 0, "width": 1920}]
        for x, expected in [(0, -480), (760, -100), (860, 0), (1720, 480)]:
            window = {"monitor": 0, "at": [x, 0], "size": [200, 600]}
            self.assertEqual(self.target(monitors, window), ("DP-1", 1920, expected))

    def test_resize_restarts_overlay_even_when_offset_stays_zero(self):
        monitor = {"id": 0, "name": "DP-1", "width": 1440}
        with patch.dict(module, hypr_json={"activewindow": {}, "monitors": [monitor]}.get,
                        keyboard_devices=lambda: []):
            before, config = module["render_config"]()
            monitor["width"] = 1024
            after, resized = module["render_config"]()
            self.assertNotEqual(before, after)
            self.assertEqual(config, resized)

    def test_scaled_rotated_monitor_and_empty_desktop(self):
        monitors = [
            {"id": 0, "name": "eDP-1", "x": 0, "width": 1920, "focused": True},
            {"id": 1, "name": "DP-1", "x": -1280, "width": 2560, "height": 1920,
             "scale": 1.5, "transform": 1},
        ]
        window = {"monitor": 1, "at": [-840, 0], "size": [400, 800]}
        self.assertEqual(self.target(monitors, window), ("DP-1", 1280, 0))
        self.assertEqual(self.target(monitors, {}), ("eDP-1", 1920, 0))
        self.assertEqual(self.target([], {}), ("", 0, 0))


class KeyboardDetectionTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)

    def device(self, event, *keys):
        bits = sum(1 << key for key in set(keys))
        width = struct.calcsize("L") * 8
        words = []
        while bits:
            words.append(format(bits & ((1 << width) - 1), "x"))
            bits >>= width
        path = self.root / event / "device/capabilities/key"
        path.parent.mkdir(parents=True)
        path.write_text(" ".join(reversed(words)) or "0")

    def detect(self):
        return module["keyboard_devices"](self.root, "/dev/input")

    def test_arbitrary_keyboards_and_keypad_without_names(self):
        self.device("event0", 30)  # A: built-in, USB, Bluetooth, or virtual
        self.device("event7", 28)  # Enter-only device
        self.device("event8", 79)  # Numeric keypad
        self.assertEqual(self.detect(), ["/dev/input/event0", "/dev/input/event7", "/dev/input/event8"])

    def test_mouse_and_gamepad_buttons_are_not_keyboard_keys(self):
        self.device("event1", 272, 273)
        self.device("event2", 304)
        self.device("event3", 0)  # KEY_RESERVED
        self.assertEqual(self.detect(), [])

    def test_mixed_high_buttons_and_keyboard_keys(self):
        self.device("event4", 30, 272, 767)
        self.assertEqual(self.detect(), ["/dev/input/event4"])

    def test_hotplug_and_unplug(self):
        self.assertEqual(self.detect(), [])
        self.device("event5", 30)
        self.assertEqual(self.detect(), ["/dev/input/event5"])
        (self.root / "event5/device/capabilities/key").unlink()
        self.assertEqual(self.detect(), [])

    def test_missing_and_invalid_capabilities(self):
        self.device("event6", 30)
        (self.root / "event6/device/capabilities/key").write_text("invalid")
        (self.root / "event9").mkdir()
        self.assertEqual(self.detect(), [])

    def test_render_uses_paths_without_name_filter(self):
        with patch.dict(module, pick_target=lambda: ("eDP-1", 1920, 0)):
            module["keyboard_devices"] = lambda: ["/dev/input/event7", "/dev/input/event42"]
            _, config = module["render_config"]()
            self.assertIn("keyboard_device=/dev/input/event7\n", config)
            self.assertIn("keyboard_device=/dev/input/event42\n", config)
            self.assertNotIn("keyboard_name=", config)
            module["keyboard_devices"] = lambda: []
            _, config = module["render_config"]()
            self.assertIn("keyboard_device=/dev/input/bongocat-no-keyboards", config)


if __name__ == "__main__":
    unittest.main()
