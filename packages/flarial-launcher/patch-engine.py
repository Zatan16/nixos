#!/usr/bin/env python3
"""Apply the two xgameruntime fixes Flarial needs to a GDK-Proton engine DLL.

1. Certificate crash (all known engines). Flarial patches
   `httpclient_ObtainSecurityInformationForUrl` so a failed server-certificate
   query returns an error instead of dereferencing NULL (Servers tab crash).
   See docs/xgameruntime-cert-patch.md upstream. native18/20 have the jump at
   0xEB72; native21/22 rebuilt the function 0x40 bytes lower, at 0xEB32.

2. Gaming Services version check (native18/20 only). `GDKC_InitAPI` refuses a
   title that asks for Gaming Services newer than the 6247 the runtime
   reports, so Minecraft 1.26.65+ exits with code 0 before its window opens.
   BedrockOnLinux 0012 / engine native21 turn the refusal into a warning; for
   native20 the same effect is one branch: at file offset 0x38B7
   `jbe continue` becomes `jmp continue`, skipping the GS comparison.

The script is idempotent and refuses an unknown build unless the expected
bytes are at the native20 Gaming Services branch.

Usage: patch-engine.py <path-to-xgameruntime.dll>
Exit: 0 patched or already patched, 2 unknown build.
"""

import hashlib
import os
import sys

CERT_ORIG = bytes.fromhex("0f84bbf6ffff")
CERT_PATCH = bytes.fromhex("0f841cfdffff")
GS_ORIG = bytes.fromhex("76ca")  # jbe
GS_PATCH = bytes.fromhex("ebca")  # jmp

# name, original SHA-256, certificate-patch offset, Gaming Services patch offset
BUILDS = [
    (
        "native18/native20",
        "f1d5569ce40ab9b973336a5f3cf2e65b367dc535029d243e3850748b16ceb47e",
        0xEB72,
        0x38B7,
    ),
    (
        "native21/native22",
        "c10640da818033598d67a5548b124ee810da153c716614f41cd43c10c0c9c344",
        0xEB32,
        None,  # upstream 0012 already continues
    ),
]


def site(data: bytearray, offset: int, length: int) -> bytes:
    return bytes(data[offset : offset + length])


def main(path: str) -> int:
    with open(path, "rb") as f:
        data = bytearray(f.read())

    original_sha = hashlib.sha256(data).hexdigest()
    build = None
    for name, sha, cert_offset, gs_offset in BUILDS:
        if site(data, cert_offset, len(CERT_ORIG)) in (CERT_ORIG, CERT_PATCH):
            build = (name, sha, cert_offset, gs_offset)
            break

    if build is None:
        # A build we do not know, but with the native20 GS branch present:
        # patch that branch and leave the certificate patch to the launcher.
        if site(data, 0x38B7, len(GS_ORIG)) == GS_ORIG:
            data[0x38B7 : 0x38B7 + len(GS_PATCH)] = GS_PATCH
            _write(path, data)
            print("applied unknown build: Gaming Services branch only")
            return 0
        print(f"unknown xgameruntime build {original_sha}", file=sys.stderr)
        return 2

    name, _sha, cert_offset, gs_offset = build
    changed = False

    if site(data, cert_offset, len(CERT_ORIG)) == CERT_ORIG:
        data[cert_offset : cert_offset + len(CERT_PATCH)] = CERT_PATCH
        changed = True
        cert = "applied"
    else:
        cert = "already"

    if gs_offset is None:
        gs = "not needed"
    elif site(data, gs_offset, len(GS_ORIG)) == GS_ORIG:
        data[gs_offset : gs_offset + len(GS_PATCH)] = GS_PATCH
        changed = True
        gs = "applied"
    elif site(data, gs_offset, len(GS_PATCH)) == GS_PATCH:
        gs = "already"
    else:
        print(f"{name}: unexpected bytes at 0x{gs_offset:x}", file=sys.stderr)
        return 2

    if changed:
        _write(path, data)
    print(f"{name}: certificate {cert}, Gaming Services {gs}")
    return 0


def _write(path: str, data: bytearray) -> None:
    tmp = path + ".tmp"
    with open(tmp, "wb") as f:
        f.write(data)
    os.replace(tmp, path)


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit("usage: patch-engine.py <xgameruntime.dll>")
    sys.exit(main(sys.argv[1]))
