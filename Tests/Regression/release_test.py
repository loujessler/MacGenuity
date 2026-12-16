"""Exercise update continuity and signatures without access to release secrets."""
import base64
from pathlib import Path
import plistlib
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
import verify_release as release

# This signing key lives only in the test process.
FIXTURE = r"""
import CryptoKit
import Foundation
let key = Curve25519.Signing.PrivateKey()
let image = Data("fixture".utf8)
let signature = try key.signature(for: image).base64EncodedString()
let xml = String(data: FileHandle.standardInput.readDataToEndOfFile(), encoding: .utf8)!
let payload = Data(xml.replacingOccurrences(of: "SIGNATURE", with: signature).utf8)
let feedSignature = try key.signature(for: payload).base64EncodedString()
FileHandle.standardOutput.write(Data((key.publicKey.rawRepresentation.base64EncodedString() + "\n").utf8))
FileHandle.standardOutput.write(payload + Data("<!-- sparkle-signatures:\nedSignature: \(feedSignature)\nlength: \(payload.count)\n-->\n".utf8))
"""


class UpdateTests(unittest.TestCase):
    def setUp(self):
        self.info = plistlib.loads((ROOT / "MacGenuity/Resources/Info.plist").read_bytes())

    def test_continuity(self):
        previous = dict(self.info, CFBundleVersion="1", CFBundleShortVersionString="0.0.1")
        release.check_update(previous, self.info)
        for key in release.TRUST + release.FLAGS + ("CFBundleVersion", "CFBundleShortVersionString",
                                                     "SUAllowsPackageUpdates"):
            bad = dict(self.info)
            bad[key] = "unexpected" if key in release.TRUST else previous[key]
            if isinstance(bad[key], bool):
                bad[key] = not bad[key]
            with self.subTest(key=key), self.assertRaises(ValueError):
                release.check_update(previous, bad)

    def test_signed_feed(self):
        info = self.info
        short = info["CFBundleShortVersionString"]
        build = info["CFBundleVersion"]
        name = f"MacGenuity-{short}.dmg"
        xml = f"""<rss xmlns:sparkle="{release.SPARKLE[1:-1]}"><channel><item>
        <sparkle:version>{build}</sparkle:version><sparkle:shortVersionString>{short}</sparkle:shortVersionString>
        <enclosure url="https://github.com/test/app/releases/download/v{short}/{name}"
        length="7" sparkle:edSignature="SIGNATURE"/></item></channel></rss>"""
        result = subprocess.run(["swift", "-e", FIXTURE], input=xml.encode(), capture_output=True,
                                check=True, timeout=90)
        key, data = result.stdout.split(b"\n", 1)
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            feed, image = root / "appcast.xml", root / name
            image.write_bytes(b"fixture")
            feed.write_bytes(data)
            release.check_feed(info, root, "test/app", key.decode())
            for old, new in [(b'length="7"', b'length="8"'), (b"test/app", b"test/bad"),
                             (f">{build}<".encode(), f">{'0' * len(build)}<".encode()),
                             (b"length: ", b"length: 9")]:
                feed.write_bytes(data.replace(old, new))
                with self.subTest(field=old), self.assertRaises(ValueError):
                    release.check_feed(info, root, "test/app", key.decode())
            feed.write_bytes(data)
            with self.assertRaises(subprocess.CalledProcessError):
                release.check_feed(info, root, "test/app", base64.b64encode(bytes(32)).decode())
            image.write_bytes(b"changed")
            with self.assertRaises(subprocess.CalledProcessError):
                release.check_feed(info, root, "test/app", key.decode())
            image.write_bytes(b"fixture")
            feed.write_bytes(data.replace(b"    ", b"   \t", 1))
            with self.assertRaises(subprocess.CalledProcessError):
                release.check_feed(info, root, "test/app", key.decode())


if __name__ == "__main__":
    unittest.main()
