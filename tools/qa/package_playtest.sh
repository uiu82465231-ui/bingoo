#!/usr/bin/env bash
# 4W-06: builds the owner playtest package from an exported Windows exe and verifies what can be verified on Linux.
#   tools/qa/package_playtest.sh <exe> <full-sha> <out-dir>
# Checks: PE header ("MZ"), PE32+ x86-64 when `file` exists, size sanity, data/build_info.json carries the SHA.
# NOT checked here (no Windows / GPU in CI): that the exe starts, renders and plays.
set -euo pipefail
exe="$1"; sha="$2"; out="$3"
short="${sha:0:7}"
[ -f "$exe" ] || { echo "missing $exe" >&2; exit 1; }
[ "$(head -c2 "$exe")" = "MZ" ] || { echo "not a PE file: $exe" >&2; exit 1; }
size=$(stat -c %s "$exe")
[ "$size" -gt 50000000 ] || { echo "exe suspiciously small ($size bytes)" >&2; exit 1; }
grep -q "$sha" data/build_info.json || { echo "build_info.json does not carry $sha" >&2; exit 1; }
command -v file >/dev/null && file "$exe" | grep -q "PE32+ executable.*x86-64" || echo "NOTE: 'file' unavailable or did not confirm PE32+ x86-64"
mkdir -p "$out/STARLiT-$short"
cp "$exe" "$out/STARLiT-$short/STARLiT.exe"
cp data/build_info.json "$out/STARLiT-$short/build-info.json"
cp docs/PLAYTEST-README-4W06.txt "$out/STARLiT-$short/README.txt"
cp docs/OWNER-PLAYTEST-CHECKLIST-4X.md "$out/STARLiT-$short/OWNER-PLAYTEST-CHECKLIST-4X.md"
cp docs/RELEASE-NOTES-V1.md "$out/STARLiT-$short/RELEASE-NOTES-V1.md"
(
  cd "$out/STARLiT-$short"
  sha256sum STARLiT.exe build-info.json README.txt RELEASE-NOTES-V1.md > SHA256SUMS.txt
  sha256sum -c SHA256SUMS.txt
)
(
  cd "$out"
  zip -qr "STARLiT-$short-windows-x64.zip" "STARLiT-$short"
  sha256sum "STARLiT-$short-windows-x64.zip" > SHA256SUMS.txt
  sha256sum -c SHA256SUMS.txt
)
rm -rf "$out/STARLiT-$short"
ls -l "$out"
