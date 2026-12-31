#!/bin/sh
# Check package dependency direction for the Lymph workspace.
# Usage: scripts/check-deps.sh [ROOT]
set -eu

root="${1:-$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)}"

fail=0
note_fail() {
    printf 'dependency check failed: %s\n' "$1" >&2
    fail=1
}

deps_of() {
    # Print Dep names from a package.blood file (one per line).
    sed -n 's/.*Dep[[:space:]]*{[[:space:]]*name:[[:space:]]*"\([^"]*\)".*/\1/p' "$1"
}

check_allowed() {
    file="$1"
    allowed="$2"
    [ -f "$file" ] || return 0
    for dep in $(deps_of "$file"); do
        ok=0
        for a in $allowed; do
            if [ "$dep" = "$a" ]; then ok=1; fi
        done
        if [ "$ok" -ne 1 ]; then
            note_fail "$file depends on forbidden package '$dep' (allowed: $allowed)"
        fi
    done
}

# core must not depend on any package (Blood std only)
if [ -f "$root/core/package.blood" ]; then
    for dep in $(deps_of "$root/core/package.blood"); do
        note_fail "core must not depend on '$dep'"
    done
fi

# providers may depend on core only
for f in "$root"/providers/*/package.blood; do
    [ -f "$f" ] || continue
    check_allowed "$f" "lymph"
done

# tools may depend on core only
check_allowed "$root/tools/package.blood" "lymph"

# mcp may depend on core only
check_allowed "$root/mcp/package.blood" "lymph"

# cli may depend on core only (and never be imported by core)
check_allowed "$root/cli/package.blood" "lymph"

# examples may depend on public library packages only
for f in "$root"/examples/*/package.blood; do
    [ -f "$f" ] || continue
    check_allowed "$f" "lymph lymph.provider.openai_compatible lymph.tools lymph.mcp"
done

if [ "$fail" -ne 0 ]; then
    exit 1
fi
printf 'dependency check passed\n'
