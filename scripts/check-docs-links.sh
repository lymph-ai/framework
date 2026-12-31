#!/bin/sh
# Verify that relative Markdown links in README.md and docs/*.md resolve
# to existing local files. Usage: scripts/check-docs-links.sh [ROOT]
set -eu

root="${1:-$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)}"

fail=0
for f in "$root/README.md" "$root"/docs/*.md; do
    [ -f "$f" ] || continue
    links=$(grep -oE '\]\([^)]*\)' "$f" | sed 's/^](//; s/)$//' || true)
    for link in $links; do
        case "$link" in
            http://*|https://*|mailto:*|'#'*) continue ;;
        esac
        target=$(printf '%s' "$link" | cut -d'#' -f1)
        [ -z "$target" ] && continue
        dir=$(CDPATH= cd -- "$(dirname -- "$f")" && pwd)
        if [ ! -e "$dir/$target" ]; then
            printf 'broken docs link in %s: %s\n' "$f" "$link" >&2
            fail=1
        fi
    done
done

if [ "$fail" -ne 0 ]; then
    exit 1
fi
printf 'docs links ok\n'
