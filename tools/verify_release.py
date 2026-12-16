"""Check a stable update against the trust settings of the installed version."""
import argparse
import base64
from pathlib import Path
import plistlib
import re
import subprocess
from xml.etree import ElementTree

SPARKLE = "{http://www.andymatuschak.org/xml-namespaces/sparkle}"
TRUST = ("CFBundleIdentifier", "SUFeedURL", "SUPublicEDKey")
FLAGS = ("SURequireSignedFeed", "SUVerifyUpdateBeforeExtraction")


def require(condition, message):
    if not condition:
        raise ValueError(message)


def version(info):
    text = info["CFBundleShortVersionString"]
    require(re.fullmatch(r"(?:0|[1-9]\d*)(?:\.(?:0|[1-9]\d*)){2}", text), "Invalid stable version")
    return tuple(map(int, text.split(".")))


def check_update(old, new):
    for key in TRUST:
        require(old[key] and old[key] == new[key], f"Unexpected change to {key}")
    for key in FLAGS:
        require(new[key] is True, f"Protection required for {key}")
    require(new["SUAllowsPackageUpdates"] is False, "Package updates must stay disabled")
    require(version(new) > version(old), "Increase the stable release version")
    require(int(new["CFBundleVersion"]) > int(old["CFBundleVersion"]), "Increase the build number")


def check_feed(info, directory, repository, public_key):
    feed = directory / "appcast.xml"
    data = feed.read_bytes()
    trailer = re.search(rb"<!-- sparkle-signatures:\s*edSignature: (\S+)\s+length: (\d+)\s*-->\s*\Z", data)
    require(trailer and int(trailer[2]) == trailer.start(), "Invalid signed feed length")
    xml = ElementTree.fromstring(data[:trailer.start()])
    items = xml.findall("./channel/item")
    require(len(items) == 1, "Expected one stable release")
    item = items[0]
    short = info["CFBundleShortVersionString"]
    for element, expected in [("version", info["CFBundleVersion"]), ("shortVersionString", short)]:
        values = item.findall(SPARKLE + element)
        require(len(values) == 1 and values[0].text == expected, f"Incorrect {element}")
    for identifier in xml.iter(SPARKLE + "bundleIdentifier"):
        require(identifier.text == info["CFBundleIdentifier"], "Mismatched bundle identifier")
    images = list(directory.glob("*.dmg"))
    require(len(images) == 1 and images[0].name == f"MacGenuity-{short}.dmg", "Unexpected release images")
    image = images[0]
    expected_url = f"https://github.com/{repository}/releases/download/v{short}/{image.name}"
    enclosures = item.findall("enclosure")
    require(len(enclosures) == 1, "Expected one enclosure")
    attrs = enclosures[0].attrib
    require(attrs["url"] == expected_url, "Incorrect download URL")
    require(int(attrs["length"]) == image.stat().st_size > 0, "Incorrect download size")
    signatures = (trailer[1].decode("ascii"), attrs[SPARKLE + "edSignature"])
    require(all(len(base64.b64decode(s, validate=True)) == 64 for s in signatures), "Malformed signature")
    subprocess.run(["swift", str(Path(__file__).with_name("VerifySignatures.swift")), public_key,
                    str(feed), str(trailer.start()), signatures[0], str(image), signatures[1]],
                   check=True, timeout=90)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("previous", type=Path)
    parser.add_argument("--current", type=Path, default=Path("MacGenuity/Resources/Info.plist"))
    parser.add_argument("--dist", type=Path)
    parser.add_argument("--repository")
    args = parser.parse_args()
    old, new = (plistlib.loads(p.read_bytes()) for p in (args.previous, args.current))
    check_update(old, new)
    if args.dist:
        require(args.repository, "Missing repository")
        check_feed(new, args.dist, args.repository, old["SUPublicEDKey"])
    else:
        short = new["CFBundleShortVersionString"]
        notes = Path("CHANGELOG.md").read_text().split(f"## [{short}] — ", 1)[1]
        notes = notes.split("\n", 1)[1].split("\n## [", 1)[0].strip()
        require(notes, "Missing release notes")
        Path("release-notes.txt").write_text(notes + "\n")


if __name__ == "__main__":
    main()
