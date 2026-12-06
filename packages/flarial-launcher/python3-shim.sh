#!/bin/sh
# The whole launcher, umu and the injector run inside one steam-run (FHS)
# namespace (see engine-patch.sh), so python3 here is just the packaged Nix
# Python. The shim still exists because the launcher calls `python3` by name
# from its own PATH.
exec "@PYTHON3@" "$@"
