#!/bin/bash
# Check the final disk, not just the files used to build it.
set -Eeuo pipefail
trap 'echo "::error file=${BASH_SOURCE[0]},line=$LINENO::exit $? at $LINENO" >&2' ERR
cd "$(dirname "$0")/.."
source kernel-m2381/BUILD.env
img=${1:?userdata}
root=${2:?read-only mount}
dir=$(dirname "$img")
esp=$dir/$ESP_OUT
uuid=$(blkid -p -s UUID -o value "$img")
[[ -n $uuid && $(cat "$root/etc/armada-root-uuid") == "$uuid" ]]
awk -v want="UUID=$uuid" '$2=="/" && $1 !~ /^#/ {n++; if($1==want && $3=="ext4" && $4 ~ /x-systemd.growfs/) ok++} END {exit !(n==1 && ok==1)}' "$root/etc/fstab"
echo "$MU_SHA256  $dir/$MU" | sha256sum -c -
echo "$EFI_SHA256  $root/boot/vmlinuz-efi" | sha256sum -c -
echo "$DTB_SHA256  $root/boot/dtbs/qcom/sm8550-meizu-20.dtb" | sha256sum -c -
for pair in EFI/BOOT/BOOTAA64.EFI:vmlinuz-efi nura/sm8550-meizu-20.dtb:dtbs/qcom/sm8550-meizu-20.dtb nura/initramfs.img:initramfs.img nura/boot.conf:boot.conf; do
    mcopy -i "$esp" "::/${pair%:*}" - | cmp - "$root/boot/${pair#*:}"
done
python3 post_process/check-boot.py "$root/boot/boot.conf" "$uuid"
zstdcat "$root/boot/initramfs.img" | cpio -i --quiet --to-stdout init | cmp - build_files/init
for mod in uhid uinput ath12k ath12k_wifi7 i2c_qcom_geni snd_soc_cs35l45_i2c; do
    version=$(modinfo -b "$root" -k "$KERNEL_RELEASE" -F vermagic "$mod")
    [[ ${version%% *} == "$KERNEL_RELEASE" ]]
done
for role in spk rcv; do
    for ext in wmfw bin; do
        test -s "$root/usr/lib/firmware/cirrus/cs35l45-$role-dsp1-spk-prot.$ext"
    done
done
cmp system_files/usr/lib/firmware/qcom/sm8550/MEIZU20-tplg.bin "$root/usr/lib/firmware/qcom/sm8550/MEIZU20-tplg.bin"
for app in aplay amixer; do test -x "$root/usr/bin/$app"; done
test "$(getfattr --only-values -n user.component "$root/usr/share/fex-emu/RootFS/ArmadaMesa.sqsh")" = fex-mesa
test -L "$root/etc/systemd/system/multi-user.target.wants/meizu-audio-route.service"
test "$(readlink "$root/etc/systemd/system/meizu-audio.service")" = /dev/null
echo "Verified Armada $OUR_VER / $KERNEL_RELEASE / $uuid"
