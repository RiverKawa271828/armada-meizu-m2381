#!/bin/bash
# One verified part at a time. Keep enough space for the adapted disk.
set -euo pipefail
[[ ${GITHUB_ACTIONS:-} == true ]] || exit 1
cd "$(dirname "$0")/.."
dest=work/armada-m2381/dl
mkdir -p "$dest"
url=https://github.com/code002-2/armada-sheng/releases/download/sheng-flashable
: > "$dest/rootfs.tmp"
while read -r hash part; do
    curl -fsSL --retry 4 --speed-limit 10240 --speed-time 120 -o "$dest/part" "$url/$part"
    echo "$hash  $dest/part" | sha256sum -c -
    cat "$dest/part" >> "$dest/rootfs.tmp"
    unlink "$dest/part"
done < build_files/base-parts.sha256
echo "719477ffac6def4f856b2f89010102c82a6b225f9ce9199b58d26397be080d52  $dest/rootfs.tmp" | sha256sum -c -
mv "$dest/rootfs.tmp" "$dest/rootfs.img"
