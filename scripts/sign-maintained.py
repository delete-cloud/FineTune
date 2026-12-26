"""Sign a single full update using a Sparkle 2 Ed25519 seed."""

import base64
import datetime
import email.utils
import os
from pathlib import Path
import plistlib
import re
import xml.etree.ElementTree as ET
import zipfile
from cryptography.hazmat.primitives.asymmetric.ed25519 import (
    Ed25519PrivateKey,
    Ed25519PublicKey,
)

public = "tPCUvRtozzPLgw3yLRfLPZ7U6e1cpnucrlq+aQCcsgQ="
bundle = "com.finetuneapp.FineTune"
feed = "https://raw.githubusercontent.com/delete-cloud/FineTune/maintained/updates/appcast.xml"
repo = "https://github.com/delete-cloud/FineTune"
build, version = os.environ["BUILD"], os.environ["VERSION"]
tag = f"v{version}-fork.{build}"
assert re.fullmatch(r"v[0-9]+\.[0-9]+\.[0-9]+-fork\.[1-9][0-9]{0,8}", tag)
archive = Path("dist") / f"FineTune-{build}.zip"
with zipfile.ZipFile(archive) as z:
    assert z.namelist().count("FineTune.app/Contents/Info.plist") == 1
    info = plistlib.loads(z.read("FineTune.app/Contents/Info.plist"))
    with z.open("FineTune.app/Contents/MacOS/FineTune") as f:
        assert f.read(8) == bytes.fromhex("cffaedfe0c000001")
assert (
    info["CFBundleVersion"] == build and info["CFBundleShortVersionString"] == version
)
assert info["CFBundleIdentifier"] == bundle
assert info["SUFeedURL"] == feed and info["SUPublicEDKey"] == public
for field in (
    "SURequireSignedFeed",
    "SURequireFeedBundleIdentifier",
    "SUVerifyUpdateBeforeExtraction",
):
    assert info[field] is True, field
key = Ed25519PrivateKey.from_private_bytes(
    base64.b64decode(os.environ.pop("SIGNING_KEY").strip(), validate=True)
)
verifier = Ed25519PublicKey.from_public_bytes(base64.b64decode(public))


def sign(data):
    sig = key.sign(data)
    verifier.verify(sig, data)
    return base64.b64encode(sig).decode("ascii")


ns = "http://www.andymatuschak.org/xml-namespaces/sparkle"
ET.register_namespace("sparkle", ns)
sparkle = "{" + ns + "}"
rss = ET.Element("rss", version="2.0")
channel = ET.SubElement(rss, "channel")
ET.SubElement(channel, "title").text = "FineTune"
ET.SubElement(channel, sparkle + "bundleIdentifier").text = bundle
item = ET.SubElement(channel, "item")
ET.SubElement(item, "title").text = f"{version} ({build})"
ET.SubElement(item, "pubDate").text = email.utils.format_datetime(
    datetime.datetime.now(datetime.timezone.utc)
)
ET.SubElement(item, sparkle + "version").text = build
ET.SubElement(item, sparkle + "shortVersionString").text = version
ET.SubElement(item, sparkle + "minimumSystemVersion").text = info[
    "LSMinimumSystemVersion"
]
ET.SubElement(item, sparkle + "hardwareRequirements").text = "arm64"
data = archive.read_bytes()
ET.SubElement(
    item,
    "enclosure",
    {sparkle + "edSignature": sign(data)},
    url=f"{repo}/releases/download/{tag}/{archive.name}",
    length=str(len(data)),
    type="application/octet-stream",
)
ET.indent(rss)
body = ET.tostring(rss, encoding="utf-8", xml_declaration=True)
footer = (
    f"<!-- sparkle-signatures:\nedSignature: {sign(body)}\nlength: {len(body)}\n-->\n"
)
Path("dist/appcast.xml").write_bytes(body + footer.encode("ascii"))
