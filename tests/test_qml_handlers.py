"""Un manejador repetido en la raíz de un QML («Property value set multiple times») tumba el
servicio entero al cargar, y qmlformat no lo ve. Aquí se busca antes de recargar."""
import glob, os, re, unittest

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")


class Handlers(unittest.TestCase):
    def test_no_duplicate_root_handlers(self):
        for path in glob.glob(os.path.join(ROOT, "*.qml")):
            seen = {}
            with open(path) as f:
                for n, line in enumerate(f, 1):
                    m = re.match(r"^  (on[A-Z]\w*)\s*:", line)
                    if m:
                        self.assertNotIn(m.group(1), seen, "%s:%d repite %s (ya en la línea %s)" % (os.path.basename(path), n, m.group(1), seen.get(m.group(1))))
                        seen[m.group(1)] = n


if __name__ == "__main__":
    unittest.main(verbosity=0)
