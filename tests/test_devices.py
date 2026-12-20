"""bin/skl-devices: filas desde la captura real de este equipo (tests/fixtures, 2026-11-28)."""
import importlib.machinery, importlib.util, json, os, unittest

HERE = os.path.dirname(os.path.abspath(__file__))
loader = importlib.machinery.SourceFileLoader("skl_devices", os.path.join(HERE, "..", "bin", "skl-devices"))
spec = importlib.util.spec_from_loader("skl_devices", loader)
dev = importlib.util.module_from_spec(spec)
loader.exec_module(dev)

HYPR = json.load(open(os.path.join(HERE, "fixtures", "hypr-devices.json")))
UDEV = json.load(open(os.path.join(HERE, "fixtures", "udev-nodes.json")))


def run():
    return dev.classify(HYPR, UDEV, can_read=lambda p: True)


class Rows(unittest.TestCase):
    def test_compx_is_one_keyboard_row_with_its_interfaces(self):
        r = {x["key"]: x for x in run()["rows"]}
        kb = r["25a7:fa61:compx-2.4g-receiver"]
        self.assertEqual(kb["kind"], "keyboard")
        self.assertIn("compx-2.4g-receiver-1", kb["hyprNames"])
        self.assertIn("compx-2.4g-receiver-consumer-control", kb["hyprNames"])
        self.assertNotIn("compx-2.4g-receiver-mouse", kb["hyprNames"])

    def test_compx_mouse_is_its_own_row(self):
        r = {x["key"]: x for x in run()["rows"]}
        m = r["25a7:fa61:compx-2.4g-receiver-mouse"]
        self.assertEqual(m["kind"], "mouse")
        self.assertEqual(sorted(m["hyprNames"]), sorted(["compx-2.4g-receiver-mouse", "compx-2.4g-receiver-mouse-1",
                                                         "compx-2.4g-receiver-consumer-control-1", "compx-2.4g-receiver-consumer-control-3"]))

    def test_pointer_part_of_a_keyboard_receiver_is_marked(self):
        r = {x["key"]: x for x in run()["rows"]}
        self.assertEqual(r["25a7:fa61:compx-2.4g-receiver-mouse"]["pairName"], "Compx 2.4G Receiver")
        self.assertNotIn("pairName", r["25a7:fa61:compx-2.4g-receiver"])

    def test_kit_receiver_named_mouse_is_split_into_keyboard_and_pointer(self):
        # «2.4G Mouse» (1ea7:0169) es el receptor de un kit: por event14 entra el teclado de Lenin.
        r = {x["key"]: x for x in run()["rows"]}
        kb = r["1ea7:0169:2.4g-mouse"]
        self.assertEqual(kb["kind"], "keyboard")
        self.assertIn("2.4g-mouse", kb["hyprNames"])
        self.assertIn("/dev/input/event14", kb["eventPaths"])
        ms = r["1ea7:0169:2.4g-mouse:pointer"]
        self.assertEqual(ms["kind"], "mouse")
        self.assertEqual(sorted(ms["hyprNames"]), ["2.4g-mouse-1", "2.4g-mouse-keyboard-1"])
        self.assertEqual(ms["pairName"], "2.4G Mouse")
        self.assertNotIn("2.4g-mouse", ms["hyprNames"])

    def test_exactly_four_rows_without_test_mode(self):
        self.assertEqual(len(run()["rows"]), 4)

    def test_never_lockable(self):
        why = {o["hyprName"]: o["why"] for o in run()["others"]}
        self.assertEqual(why["power-button"], "system")
        self.assertEqual(why["eee-pc-wmi-hotkeys"], "system")
        self.assertEqual(why["hl-virtual-keyboard-fcitx5"], "virtual")
        self.assertEqual(why["ydotoold-virtual-device"], "virtual")
        self.assertEqual(why["elgato-stream-deck-mk.2"], "no-keyboard")
        self.assertEqual(why["logitech-g535-wireless-gaming-headset-consumer-control"], "no-keyboard")

    def test_mouse_gestures_virtual_is_a_relay_never_a_row(self):
        hypr = {"keyboards": [], "mice": [{"name": "super-mouse-gestures-virtual-mouse"}]}
        nodes = [{"event": "event30", "name": "Super Mouse Gestures virtual mouse", "props": {"ID_INPUT_MOUSE": "1"}}]
        res = dev.classify(hypr, nodes, can_read=lambda p: True)
        self.assertEqual(res["rows"], [])
        self.assertEqual(res["others"][0]["why"], "virtual")
        self.assertEqual(res["relays"], [{"name": "Super Mouse Gestures virtual mouse",
                                          "eventPaths": ["/dev/input/event30"], "readable": True}])
        self.assertEqual(run()["relays"], [])

    def test_readable_needs_every_node(self):
        res = dev.classify(HYPR, UDEV, can_read=lambda p: p != "/dev/input/event9")
        r = {x["key"]: x for x in res["rows"]}
        self.assertFalse(r["25a7:fa61:compx-2.4g-receiver"]["readable"])
        self.assertTrue(r["1ea7:0169:2.4g-mouse:pointer"]["readable"])


if __name__ == "__main__":
    unittest.main(verbosity=0)
