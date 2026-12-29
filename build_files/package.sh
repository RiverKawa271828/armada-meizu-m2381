#!/bin/bash
set -Eeuo pipefail
trap 'echo "::error file=${BASH_SOURCE[0]},line=$LINENO::exit $? at $LINENO" >&2' ERR
[[ ${GITHUB_ACTIONS:-} == true ]] || exit 1
cd "$(dirname "$0")/.."
source kernel-m2381/BUILD.env
cd "work/$OUR_VER"
mkdir candidate
cp "$MU" candidate/
gzip -n -9 -c "$ESP_OUT" > "candidate/$ESP_OUT.gz"
gzip -dc "candidate/$ESP_OUT.gz" | cmp - "$ESP_OUT"
xz -T0 -6 -c "$USERDATA" | split -b 1900M -d -a 2 - "candidate/$USERDATA.xz."
cat candidate/"$USERDATA".xz.?? | xz -dc | cmp - "$USERDATA"
# Raw digests for decompression and partition readback.
sha256sum "$MU" "$ESP_OUT" "$USERDATA" > candidate/RAW-SHA256SUMS
{
    echo "commit=$GITHUB_SHA"
    echo "run=$GITHUB_RUN_ID.$GITHUB_RUN_ATTEMPT"
    echo "kernel=$KERNEL_RELEASE ($KERNEL_APK_VERSION)"
    echo "uuid=$(blkid -p -s UUID -o value "$USERDATA")"
    stat -c '%n %s' "$MU" "$ESP_OUT" "$USERDATA"
} > candidate/MANIFEST.txt
cd candidate
sha256sum "$MU" "$ESP_OUT.gz" "$USERDATA".xz.?? RAW-SHA256SUMS MANIFEST.txt > SHA256SUMS
sha256sum -c SHA256SUMS
cat MANIFEST.txt SHA256SUMS
