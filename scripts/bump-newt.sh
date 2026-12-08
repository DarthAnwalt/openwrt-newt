#!/usr/bin/env bash
# SPDX-License-Identifier: MIT

set -euo pipefail

cd "$(dirname "$0")/.."
version=${1:?Usage: bash scripts/bump-newt.sh UPSTREAM_VERSION}
if [[ ! "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
	echo "Expected a stable upstream tag such as 1.22.1." >&2
	exit 2
fi

source versions.env
if [[ "$version" == "$NEWT_VERSION" ]]; then
	echo "Already tracking Newt $version."
	exit 0
fi
if [[ "$(printf '%s\n' "$NEWT_VERSION" "$version" | sort -V | tail -n 1)" != "$version" ]]; then
	echo "Refusing to downgrade Newt from $NEWT_VERSION to $version." >&2
	exit 2
fi

archive="$(mktemp)"
trap 'rm -f "$archive"' EXIT
curl --fail --location --retry 3 --output "$archive" \
	"https://codeload.github.com/fosrl/newt/tar.gz/refs/tags/$version"
sha256="$(shasum -a 256 "$archive" | cut -d ' ' -f 1)"

# Check all old values before writing any file. Keep the two APK versions
# synchronized and reset the packaging release whenever upstream changes.
python3 - "$NEWT_VERSION" "$NEWT_RELEASE" "$NEWT_SOURCE_SHA256" "$version" "$sha256" <<'PY'
from pathlib import Path
import re
import sys

old_version, old_release, old_sha256, version, sha256 = sys.argv[1:]
if not re.fullmatch(r"[a-f0-9]{64}", sha256):
    sys.exit("Invalid source SHA-256.")

package_version = {
    f"PKG_VERSION:={old_version}": f"PKG_VERSION:={version}",
    f"PKG_RELEASE:={old_release}": "PKG_RELEASE:=1",
}
changes = {
    "versions.env": {
        f"NEWT_VERSION={old_version}": f"NEWT_VERSION={version}",
        f"NEWT_RELEASE={old_release}": "NEWT_RELEASE=1",
        f"NEWT_SOURCE_SHA256={old_sha256}": f"NEWT_SOURCE_SHA256={sha256}",
    },
    "package/pangolin-newt/Makefile": {
        **package_version,
        f"PKG_HASH:={old_sha256}": f"PKG_HASH:={sha256}",
    },
    "luci-app-pangolin-newt/Makefile": package_version,
}
updated = {}
for filename, replacements in changes.items():
    path = Path(filename)
    lines = path.read_text().splitlines()
    for old in replacements:
        if lines.count(old) != 1:
            sys.exit(f"{path}: expected exactly one matching line for {old}")
    updated[path] = "\n".join(replacements.get(line, line) for line in lines) + "\n"

for path, content in updated.items():
    path.write_text(content)
PY

printf 'Prepared Newt %s-r1 with source SHA-256 %s\n' "$version" "$sha256"
