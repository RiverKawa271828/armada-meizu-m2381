#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
source kernel-m2381/BUILD.env
mkdir -p "work/$OUR_VER/inputs"
cd "work/$OUR_VER/inputs"
url="https://github.com/RiverKawa271828/nura-meizu-m2381/releases/download/$KERNEL_APK_VERSION"
for key in MU KERNEL_APK FIRMWARE ESP_TEMPLATE; do
    file=${!key}
    hash=${key}_SHA256
    if [[ ${1:-} != --check ]]; then
        curl -fLsS --retry 4 -o "$file.part" "$url/$file"
        echo "${!hash}  $file.part" | sha256sum -c -
        mv "$file.part" "$file"
    fi
    echo "${!hash}  $file" | sha256sum -c -
done
