#!/bin/bash
# Run in CI against the mounted Armada root. Reuse Mu's tested FAT layout
# and rescue entry. Only the primary entry and its initramfs change.
set -Eeuo pipefail
trap 'echo "::error file=${BASH_SOURCE[0]},line=$LINENO::exit $? at $LINENO" >&2' ERR
cd "$(dirname "$0")/.."
source kernel-m2381/BUILD.env
root=${1:?mounted root}
uuid=${2:?root UUID}
[[ $uuid =~ ^[a-f0-9]{8}(-[a-f0-9]{4}){3}-[a-f0-9]{12}$ ]]
dir=$PWD/work/$OUR_VER
esp=$dir/$ESP_OUT
temp=$(mktemp -d)
trap 'rm -rf "$temp"' EXIT
gzip -dc "$dir/inputs/$ESP_TEMPLATE" > "$esp"
mcopy -i "$esp" ::/nura/boot.conf "$temp/original"
mcopy -i "$esp" ::/nura/initramfs.img "$temp/upstream"
echo "$INITRD_SHA256  $temp/upstream" | sha256sum -c -
for key in EFI_STUB RD_ZSTD DEVTMPFS BLK_DEV_SD SCSI_UFS_QCOM EXT4_FS SQUASHFS_ZSTD; do
    grep -qx "CONFIG_$key=y" "$root/boot/config"
done
# Retain only the reference ARM64 userspace needed to resolve UUID and
# switch root. Don't run pmOS grow/USB hooks over the Fedora image.
mkdir "$temp/ram"
(
    cd "$temp/ram"
    zstd -dq ../upstream -o ../archive
    cpio -id --quiet --no-absolute-filenames < ../archive \
        usr/bin/busybox usr/bin/blkid usr/bin/switch_root \
        usr/lib/ld-musl-aarch64.so.1 usr/lib/libc.musl-aarch64.so.1 'usr/lib/libblkid.so*' 'usr/lib/libeconf.so*'
    ln -s usr/bin bin
    ln -s usr/lib lib
    mkdir dev sys proc sysroot run
    mknod -m 600 dev/console c 5 1
    install -m755 "$OLDPWD/build_files/init" init
    for f in bin/busybox bin/blkid bin/switch_root lib/ld-musl-aarch64.so.1 lib/libc.musl-aarch64.so.1 lib/libblkid.so.1; do
        test -s "$f"
    done
    # Check the entire dependency chain, not only the three executables.
    for elf in usr/bin/* usr/lib/*; do
        readelf -d "$elf" > ../dynamic
        while read -r needed; do
            test -s "lib/$needed" || { echo "::error::$elf requires $needed"; exit 1; }
        done < <(sed -n 's/.*Shared library: \[\([^]]*\)\].*/\1/p' ../dynamic)
    done
    # Smoke-test the actual ARM64 loader, applets, UUID reader and switch_root.
    qemu-aarch64-static -L . bin/busybox sh -n init
    qemu-aarch64-static -L . bin/busybox --list > ../applets
    for app in cat mount sleep sh; do grep -qx "$app" ../applets; done
    qemu-aarch64-static -L . bin/switch_root --help >/dev/null
    actual=$(qemu-aarch64-static -L . bin/blkid -p -s UUID -o value "$dir/$USERDATA.tmp")
    [[ $actual == "$uuid" ]]
    find . -print0 | LC_ALL=C sort -z | cpio --null --quiet -o -H newc --owner=0:0 | zstd -q -T0 > "$root/boot/initramfs.img"
)
sed -E "s@root=UUID=[a-f0-9-]+@root=UUID=$uuid@;s/^title=pmOS /title=Armada /" "$temp/original" > "$temp/boot.conf"
mcopy -oi "$esp" "$temp/boot.conf" ::/nura/boot.conf
mcopy -oi "$esp" "$root/boot/initramfs.img" ::/nura/initramfs.img
install -m644 "$temp/boot.conf" "$root/boot/boot.conf"
install -m644 "$dir/inputs/$MU" "$dir/$MU"
