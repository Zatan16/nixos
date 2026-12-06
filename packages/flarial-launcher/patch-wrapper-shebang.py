#!/usr/bin/env python3
"""Make the launcher's embedded launch-wrapper script runnable on NixOS.

Flarial.Launcher is a single-file .NET bundle that embeds launch-wrapper.sh as
an uncompressed resource. At launch it writes that script to
$XDG_DATA_HOME/Flarial/Linux/run/launch-wrapper.sh and xodus-cli execs it
directly, so the script's shebang decides whether the kernel can start it.

Upstream hard-codes #!/bin/bash, but NixOS only provides /bin/sh (which is
bash). Rewrite the shebang to #!/bin/sh and use the freed bytes for a comment
line, keeping the resource exactly the same length:

    #!/bin/bash\n  (13 bytes)  ->  #!/bin/sh\n#\n  (13 bytes)

The wrapper uses bash-only syntax (arrays, [[ ]], ${x,,}), which NixOS's
/bin/sh (bash) supports.
"""
import sys

OLD = b"#!/bin/bash\n"
NEW = b"#!/bin/sh\n#\n"

path = sys.argv[1]
with open(path, "rb") as f:
    data = f.read()

count = data.count(OLD)
if count != 1:
    sys.exit(f"{path}: expected exactly one {OLD!r}, found {count}")

with open(path, "wb") as f:
    f.write(data.replace(OLD, NEW))
