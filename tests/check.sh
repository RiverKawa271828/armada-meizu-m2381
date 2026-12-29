#!/bin/bash
# No loop mounts, image creation, device access or network.
set -euo pipefail
cd "$(dirname "$0")/.."
for f in build_files/*.sh kernel-m2381/{BUILD.env,fetch.sh} post_process/*.sh system_files/usr/lib/meizu20/*.sh tests/*.sh; do
    bash -n "$f"
done
dash -n build_files/init
source kernel-m2381/BUILD.env
for hash in "$KERNEL_APK_SHA256" "$FIRMWARE_SHA256" "$MU_SHA256" "$ESP_TEMPLATE_SHA256" "$EFI_SHA256" "$DTB_SHA256" "$INITRD_SHA256"; do
    [[ $hash =~ ^[0-9a-f]{64}$ ]]
done
python3 -B tests/test-r86.py
