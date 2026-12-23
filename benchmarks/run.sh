#!/bin/sh
# Optional development benchmark only.
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd -P)
exec python3 "$ROOT/run.py" "$@"
