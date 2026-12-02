"""bin/skl-reader: detector puro y proceso real leyendo una FIFO que imita /dev/input/eventN.
Lo importante: NUNCA imprime una tecla (solo click / hold / record)."""
import importlib.machinery, importlib.util, json, os, struct, subprocess, tempfile, time, unittest

HERE = os.path.dirname(os.path.abspath(__file__))
PATH = os.path.join(HERE, "..", "bin", "skl-reader")
loader = importlib.machinery.SourceFileLoader("skl_reader", PATH)
spec = importlib.util.spec_from_loader("skl_reader", loader)
rd = importlib.util.module_from_spec(spec)
loader.exec_module(rd)


def ev(code, value, etype=1):
    return struct.pack("llHHi", 0, 0, etype, code, value)


class DetectorTest(unittest.TestCase):
    def test_click_only_from_click_paths(self):
        d = rd.Detector(click=["m"])
        self.assertEqual(d.feed("m", 1, 273, 1, 0), [{"event": "click", "button": "right"}])
        self.assertEqual(d.feed("m", 1, 273, 0, 0), [])
        self.assertEqual(d.feed("k", 1, 273, 1, 0), [])

    def test_hold_fires_once_after_time(self):
        d = rd.Detector(combos=["29+30:5000"], hold=["k"])
        d.feed("k", 1, 29, 1, 0.0); d.feed("k", 1, 30, 1, 0.5)
        self.assertEqual(d.tick(5.0), [])
        self.assertEqual(d.tick(5.6), [{"event": "hold", "combo": "29+30:5000"}])
        self.assertEqual(d.tick(9.0), [])                       # una vez por pulsación
        d.feed("k", 1, 30, 0, 9.1)
        d.feed("k", 1, 30, 1, 9.2)
        self.assertEqual(d.tick(14.3), [{"event": "hold", "combo": "29+30:5000"}])

    def test_release_resets(self):
        d = rd.Detector(combos=["29+30:5000"], hold=["k"])
        d.feed("k", 1, 29, 1, 0); d.feed("k", 1, 30, 1, 0)
        d.feed("k", 1, 30, 0, 3)
        self.assertEqual(d.tick(6), [])

    def test_record_emits_combo_on_release(self):
        d = rd.Detector(record=["k"])
        self.assertEqual(d.feed("k", 1, 29, 1, 0), [])
        self.assertEqual(d.feed("k", 1, 30, 1, 0), [])
        self.assertEqual(d.feed("k", 1, 30, 0, 0), [])
        self.assertEqual(d.feed("k", 1, 29, 0, 0), [{"event": "record", "codes": [29, 30]}])


class ProcessTest(unittest.TestCase):
    def test_never_prints_keys(self):
        tmp = tempfile.mkdtemp(prefix="skl-rd-")
        fifo = os.path.join(tmp, "event99")
        os.mkfifo(fifo)
        p = subprocess.Popen(["python3", "-I", PATH, "--click", fifo, "--combo", "29+30:300", "--hold", fifo],
                             stdout=subprocess.PIPE, text=True)
        w = os.open(fifo, os.O_WRONLY)
        typed = [35, 18, 38, 38, 24, 57, 17, 24, 19, 38, 32]      # «hello world»: nada de esto debe salir
        for c in typed:
            os.write(w, ev(c, 1) + ev(c, 0))
        os.write(w, ev(273, 1) + ev(273, 0) + ev(29, 1) + ev(30, 1))
        time.sleep(0.6)
        os.write(w, ev(30, 0) + ev(29, 0))
        os.close(w)
        out, _ = p.communicate(timeout=5)
        lines = [json.loads(l) for l in out.strip().splitlines()]
        self.assertEqual([l["event"] for l in lines], ["ready", "click", "hold", "gone"])
        for l in lines:
            self.assertEqual(set(l) - {"event", "button", "combo", "opened", "wanted"}, set())
        subprocess.run(["rm", "-rf", tmp])


if __name__ == "__main__":
    unittest.main(verbosity=0)
