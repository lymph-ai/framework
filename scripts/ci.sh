#!/bin/sh
# Reproducible local/CI gate for the Lymph workspace.
set -eu
root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
cd "$root"

if ! command -v blood >/dev/null 2>&1; then
    echo "blood 0.0.22 is required on PATH (see README.md)" >&2
    exit 1
fi

"$root/scripts/check-deps.sh" "$root"
blood check
blood test
"$root/scripts/check-docs-links.sh" "$root"
