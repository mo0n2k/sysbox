#!/usr/bin/env python3
"""Updates a test copy of sysbox from a local server, and checks that bad updates are refused.

The copy has its own bundle ID and a throwaway key, so it can't touch the real app. It leaves
its settings and an empty cache folder in ~/Library, named after that ID.
Run: scripts/test-update.py [--build] [case ...]
"""
import functools, http.server, os, pathlib, plistlib, shutil, subprocess, sys, tempfile, threading, time

repo = pathlib.Path(__file__).resolve().parent.parent
build = pathlib.Path(os.environ.get("SYSBOX_BUILD_DIR", repo / ".build")) / "update-test"
PORT, ID = 28765, "io.github.mo0n2k.sysbox.updatetest"
KEYS = """
import CryptoKit
import Foundation
let key = Curve25519.Signing.PrivateKey(), path = CommandLine.arguments[1]
try key.rawRepresentation.base64EncodedString().write(toFile: path + ".key", atomically: true, encoding: .utf8)
try key.publicKey.rawRepresentation.base64EncodedString().write(toFile: path + ".pub", atomically: true, encoding: .utf8)
"""


def prepare():
    """Builds 1.0.0 (installed) and 1.1.0 (offered)."""
    build.mkdir(parents=True, exist_ok=True)
    (build / "keys.swift").write_text(KEYS)
    for name in ("good", "other"):
        subprocess.run(["swift", build / "keys.swift", build / name], check=True)
    changes = repo / "CHANGELOG.md"
    before = changes.read_text()
    env = os.environ | {
        "SYSBOX_BUILD_DIR": str(build), "SYSBOX_BUNDLE_ID": ID, "SYSBOX_FEED": f"http://localhost:{PORT}/appcast.xml",
        "SYSBOX_PUBLIC_KEY": (build / "good.pub").read_text(), "SYSBOX_SITE": f"http://localhost:{PORT}",
        "SYSBOX_KEY_FILE": str(build / "good.key"),
    }
    try:
        changes.write_text("## 1.1.0\n\nTest\n\n## 1.0.0\n\nTest\n")
        for version in ("1.1.0", "1.0.0"):
            subprocess.run([repo / "scripts/release.sh"], env=env | {"SYSBOX_VERSION": version}, check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            if version == "1.1.0":
                shutil.copy(build / "dist/appcast.xml", build / "new.xml")
            else:
                shutil.copy(build / "dist/appcast.xml", build / "old.xml")
    finally:
        changes.write_text(before)
    app = build / "installed.app"
    shutil.rmtree(app, ignore_errors=True)
    shutil.copytree(build / "sysbox.app", app, symlinks=True)
    info = app / "Contents/Info.plist"
    values = plistlib.loads(info.read_bytes())
    # Installs without a click, and may use the local server.
    values |= {"SUAllowsAutomaticUpdates": True, "SUAutomaticallyUpdate": True, "NSAppTransportSecurity": {"NSAllowsLocalNetworking": True}}
    info.write_bytes(plistlib.dumps(values))
    subprocess.run(["codesign", "--force", "--sign", "-", app], check=True, stderr=subprocess.DEVNULL)


def sign(path, key, feed=False):
    tool = build / "artifacts/sparkle/Sparkle/bin/sign_update"
    return subprocess.run([tool, "--ed-key-file", build / f"{key}.key", *([] if feed else ["-p"]), path], check=True, capture_output=True, text=True).stdout.strip()


def feed_text(name):
    return (build / name).read_text().split("<!-- sparkle-signatures")[0]


class Server(http.server.SimpleHTTPRequestHandler):
    cut = False
    seen = []

    def log_message(self, *_):
        pass

    def do_GET(self):
        Server.seen.append(self.path)
        path = pathlib.Path(self.translate_path(self.path))
        if not path.is_file():
            return self.send_error(404)
        data = path.read_bytes()
        self.send_response(200)
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data[: len(data) // 2] if Server.cut and path.suffix == ".zip" else data)
        self.close_connection = True


def run(case):
    site, home, apps = (pathlib.Path(tempfile.mkdtemp(dir=build)) for _ in range(3))
    app = apps / "sysbox.app"
    shutil.copytree(build / "installed.app", app, symlinks=True)
    new, zip_name = feed_text("new.xml"), "sysbox-1.1.0.zip"
    zipped = site / zip_name
    shutil.copy(build / "dist" / zip_name, zipped)
    feed_key, cut = "good", False
    if case == "tampered":
        data = bytearray(zipped.read_bytes())
        data[len(data) // 2] ^= 1  # One bit.
        zipped.write_bytes(data)
    elif case == "wrong signature":
        good = new.split('edSignature="')[1].split('"')[0]
        new = new.replace(good, sign(zipped, "other"))
    elif case == "wrong feed key":
        feed_key = "other"
    elif case == "unsigned feed":
        feed_key = None
    elif case == "interrupted":
        cut = True
    elif case == "downgrade":
        new = feed_text("old.xml").replace("1.0.0", "0.9.0")
    feed = site / "appcast.xml"
    feed.write_text(new)
    if feed_key:
        sign(feed, feed_key, feed=True)

    (home / "Library/Caches").mkdir(parents=True)
    env = os.environ | {"CFFIXED_USER_HOME": str(home)}  # Keeps the downloads in the build folder.
    # Without modules there is no panel on the desktop.
    settings = {f"module.{name}.enabled": False for name in "cpu gpu ram temperature battery network storage power system processes".split()}
    settings |= {"panel.locked": True, "refresh.seconds": 5}
    for key, value in settings.items():
        subprocess.run(["defaults", "write", ID, key, "-bool" if isinstance(value, bool) else "-int", str(value)], check=True)
    # As if it had never looked for updates.
    for key in ("SULastCheckTime", "SUHasLaunchedBefore"):
        subprocess.run(["defaults", "delete", ID, key], stderr=subprocess.DEVNULL)

    Server.cut, Server.seen = cut, []
    server = http.server.ThreadingHTTPServer(("localhost", PORT), functools.partial(Server, directory=str(site)))
    threading.Thread(target=server.serve_forever, daemon=True).start()
    process = subprocess.Popen([app / "Contents/MacOS/sysbox"], env=env, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    time.sleep(14 if case == "good" else 10)
    alive = process.poll() is None
    process.terminate()
    process.wait()

    def version():
        try:
            return plistlib.loads((app / "Contents/Info.plist").read_bytes())["CFBundleShortVersionString"]
        except FileNotFoundError:
            return "missing"

    for _ in range(20 if case == "good" else 5):
        time.sleep(1)
        if version() == "1.1.0":
            break
    server.shutdown()
    server.server_close()
    intact = subprocess.run(["codesign", "--verify", "--deep", "--strict", app], capture_output=True).returncode == 0
    kept = subprocess.run(["defaults", "read", ID, "refresh.seconds"], capture_output=True, text=True).stdout.strip() == "5"
    asked = any(path.endswith(".zip") for path in Server.seen)
    ok = alive and intact and kept and version() == ("1.1.0" if case == "good" else "1.0.0") and bool(Server.seen)
    print(f"{'ok  ' if ok else 'FAIL'} {case}: version {version()}, app intact {intact}, settings kept {kept}, update downloaded {asked}", flush=True)
    return ok


cases = ["good", "tampered", "wrong signature", "wrong feed key", "unsigned feed", "interrupted", "downgrade"]
if not (build / "installed.app").exists() or "--build" in sys.argv:
    prepare()
chosen = [case for case in cases if case in sys.argv[1:]] or cases
results = [run(case) for case in chosen]
sys.exit(0 if all(results) else 1)
