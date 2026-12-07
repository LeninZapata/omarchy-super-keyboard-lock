"""bin/skl-lock con un hyprctl FALSO (nunca toca Hyprland): estado, encendido y órdenes colgadas."""
import json, os, re, stat, subprocess, tempfile, unittest

HERE = os.path.dirname(os.path.abspath(__file__))
LOCK = os.path.join(HERE, "..", "bin", "skl-lock")

FAKE = r'''#!/usr/bin/env python3
import os, re, sys, time
log = os.environ["FAKE_LOG"]
open(log, "a").write(" ".join(sys.argv[1:]) + "\n")
code = sys.argv[2] if len(sys.argv) > 2 else ""
if os.environ.get("FAKE_HANG") and "enabled = false" in code:
    time.sleep(10)
for env, flag in (("FAKE_FAIL_OFF", "enabled = false"), ("FAKE_FAIL_ON", "enabled = true")):
    for n in filter(None, os.environ.get(env, "").split(",")):
        if flag in code and "[[%s]]" % n in code:
            print("error"); sys.exit(0)
if "is_key_down" in code:
    m = re.search(r"io.open\(\[=*\[(.*?)\]=*\]", code)
    open(m.group(1), "w").write("ok:" + os.environ.get("FAKE_KEYS", ""))
print("ok")
'''


class SklLock(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.mkdtemp(prefix="skl-test-")
        os.makedirs(os.path.join(self.tmp, "bin"))
        fake = os.path.join(self.tmp, "bin", "hyprctl")
        with open(fake, "w") as f:
            f.write(FAKE)
        os.chmod(fake, 0o755)
        self.log = os.path.join(self.tmp, "calls.log")
        self.env = dict(os.environ, PATH=os.path.join(self.tmp, "bin") + ":" + os.environ["PATH"],
                        XDG_RUNTIME_DIR=os.path.join(self.tmp, "run"), FAKE_LOG=self.log, SKL_KEY_TIMEOUT="0.5")
        os.makedirs(self.env["XDG_RUNTIME_DIR"])

    def tearDown(self):
        subprocess.run(["rm", "-rf", self.tmp])

    def run_lock(self, *args, **env):
        e = dict(self.env, **env)
        r = subprocess.run(["python3", "-I", LOCK] + list(args), capture_output=True, text=True, env=e, timeout=30)
        return json.loads(r.stdout.strip().splitlines()[-1])

    def calls(self):
        if not os.path.exists(self.log):
            return ""
        with open(self.log) as f:
            return f.read()

    def state_path(self):
        return os.path.join(self.env["XDG_RUNTIME_DIR"], "super-keyboard-lock", "state.json")

    def test_off_then_on(self):
        r = self.run_lock("off", "k1", "manual", "-", "dev-a", "dev-b")
        self.assertTrue(r["ok"])
        self.assertIn("dev-a", r["data"]["state"]["locks"]["k1"]["hyprNames"])
        self.assertIn("name = [[dev-b]], enabled = false", self.calls())
        self.assertEqual(stat.S_IMODE(os.stat(self.state_path()).st_mode), 0o600)
        self.assertEqual(stat.S_IMODE(os.stat(os.path.dirname(self.state_path())).st_mode), 0o700)
        r = self.run_lock("on", "k1")
        self.assertTrue(r["ok"])
        self.assertEqual(r["data"]["state"]["locks"], {})
        self.assertIn("name = [[dev-a]], enabled = true", self.calls())
        self.assertFalse(os.path.exists(self.state_path()))

    def test_waits_for_keys_then_locks_anyway(self):
        r = self.run_lock("off", "k1", "idle", "-", "dev-a", FAKE_KEYS="30")
        self.assertTrue(r["ok"])
        self.assertTrue(r["data"]["keysTimeout"])
        self.assertGreater(self.calls().count("is_key_down"), 1)

    def test_hung_hyprctl_is_killed_and_device_reenabled(self):
        r = self.run_lock("off", "k1", "manual", "-", "dev-a", FAKE_HANG="1")
        self.assertFalse(r["ok"])
        self.assertEqual(r["error"], "lock.failed")
        self.assertNotIn("k1", r["data"]["state"]["locks"])
        self.assertIn("name = [[dev-a]], enabled = true", self.calls())

    def test_failed_lock_keeps_record_of_what_stays_off(self):
        # Reparo del marketplace (#16601): si el encendido de vuelta falla, el registro se queda.
        r = self.run_lock("off", "k1", "manual", "-", "dev-a", "dev-b", FAKE_FAIL_OFF="dev-b", FAKE_FAIL_ON="dev-a")
        self.assertFalse(r["ok"])
        self.assertEqual(r["data"]["stuck"], ["dev-a"])
        self.assertEqual(r["data"]["state"]["locks"]["k1"]["hyprNames"], ["dev-a"])
        self.assertTrue(os.path.exists(self.state_path()))   # el vigía sigue vivo
        r = self.run_lock("on-all")
        self.assertTrue(r["ok"])
        self.assertFalse(os.path.exists(self.state_path()))

    def test_failed_lock_with_full_rollback_drops_record(self):
        r = self.run_lock("off", "k1", "manual", "-", "dev-a", "dev-b", FAKE_FAIL_OFF="dev-b")
        self.assertFalse(r["ok"])
        self.assertEqual(r["data"]["stuck"], [])
        self.assertNotIn("k1", r["data"]["state"]["locks"])
        self.assertFalse(os.path.exists(self.state_path()))

    def test_failed_relock_keeps_previous_lock(self):
        self.run_lock("off", "k1", "manual", "-", "dev-a")
        r = self.run_lock("off", "k1", "idle", "-", "dev-b", FAKE_FAIL_OFF="dev-b")
        self.assertFalse(r["ok"])
        lock = r["data"]["state"]["locks"]["k1"]
        self.assertEqual(lock["hyprNames"], ["dev-a"])
        self.assertEqual(lock["reason"], "manual")

    def test_on_all_and_reapply(self):
        self.run_lock("off", "k1", "manual", "-", "dev-a")
        self.run_lock("off", "k2", "app", "2026-11-28T23:00:00-05:00", "dev-b")
        open(self.log, "w").close()
        r = self.run_lock("reapply")
        self.assertTrue(r["ok"])
        self.assertEqual(self.calls().count("enabled = false"), 2)
        r = self.run_lock("on-all")
        self.assertTrue(r["ok"])
        self.assertEqual(r["data"]["state"]["locks"], {})
        self.assertEqual(self.calls().count("enabled = true"), 2)

    def test_bad_reason_rejected(self):
        self.assertEqual(self.run_lock("off", "k1", "whatever", "-", "dev-a")["error"], "reason")


if __name__ == "__main__":
    unittest.main(verbosity=0)
