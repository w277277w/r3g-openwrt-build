#!/usr/bin/env bash
# Compare the packages baked into the produced image (the .manifest file)
# with the package list extracted from the original firmware.
#
# Usage: scripts/verify-manifest.sh <manifest> <expected-packages.txt>
set -uo pipefail

MANIFEST="${1:?manifest path}"
EXPECTED="${2:?expected package list}"

awk 'NF { print $1 }' "$MANIFEST" | sort -u > /tmp/built.txt
sort -u "$EXPECTED" > /tmp/expected.txt

echo "== built: $(wc -l < /tmp/built.txt) packages, expected: $(wc -l < /tmp/expected.txt) packages =="

MISSING="$(comm -23 /tmp/expected.txt /tmp/built.txt)"
EXTRA="$(comm -13 /tmp/expected.txt /tmp/built.txt)"

if [ -n "$MISSING" ]; then
	echo
	echo "!! In the original firmware but NOT in this build:"
	echo "$MISSING" | sed 's/^/   - /'
fi

if [ -n "$EXTRA" ]; then
	echo
	echo "++ In this build but NOT in the original firmware:"
	echo "$EXTRA" | sed 's/^/   + /'
fi

if [ -n "$MISSING" ] && [ -n "${STRICT:-1}" ]; then
	echo
	echo "Package set does not fully match. Adjust configs/r3g.seed and rebuild."
	exit 1
fi

echo
echo "Package set check completed."
