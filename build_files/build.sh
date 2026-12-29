#!/bin/bash
# CI entry for the Armada userdata, paired ESP and unchanged Nura Final Mu.
set -Eeuo pipefail
trap 'echo "::error file=${BASH_SOURCE[0]},line=$LINENO::exit $? at $LINENO" >&2' ERR
[[ ${GITHUB_ACTIONS:-} == true ]] || { echo "Cloud build only" >&2; exit 1; }

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=/dev/null
source "${REPO}/kernel-m2381/BUILD.env"

DIR="$REPO/work/$OUR_VER"
SRC_IMG="$REPO/work/armada-m2381/dl/rootfs.img"
SF="$REPO/system_files"
OUT_IMG="$DIR/$USERDATA"
APK="$DIR/inputs/$KERNEL_APK"
ROOT_PW=123456
bash "$REPO/kernel-m2381/fetch.sh" --check
MNT=$(mktemp -d /mnt/armada-m2381.XXXX)
STAGE=$(mktemp -d)
LOOP=""
cleanup() {
    if mountpoint -q "$MNT"; then umount "$MNT" || return 1; fi
    if [[ -n "$LOOP" ]]; then losetup -d "$LOOP"; fi
    rmdir "$MNT"
    rm -rf "$STAGE"
}
trap cleanup EXIT

log() { echo "==> $*"; }

# ---------------------------------------------------------------- 0) 预检
for t in losetup blkid rsync depmod openssl e2fsck resize2fs tune2fs setfattr mcopy cpio zstd; do
    command -v "$t" >/dev/null
done

log "0) 铺工作盘（保留上游原盘不动）"
cp --sparse=always "${SRC_IMG}" "${OUT_IMG}.tmp"
uuid=$(cat /proc/sys/kernel/random/uuid)
tune2fs -U "$uuid" "${OUT_IMG}.tmp"
[[ $(blkid -p -s UUID -o value "${OUT_IMG}.tmp") == "$uuid" ]]
LOOP=$(losetup -fP --show "${OUT_IMG}.tmp")
sleep 1
blkid "${LOOP}" | grep -q 'TYPE="ext4"' || { echo "ERROR: 上盘不是裸 ext4（分区布局变了？）" >&2; exit 1; }
mount "${LOOP}" "${MNT}"

# ---------------------------------------------------------------- 1) 容器根验收
# v1.2 release = container-export（MANIFEST 自述，无 ostree 部署层）：
# usrmerge 软链 + /var 真目录 + /boot 空 + fstab 已写 PARTLABEL=userdata+growfs。
log "1) 容器根验收"
if [ -d "${MNT}/ostree/deploy" ]; then
    echo "ERROR: 该盘含 ostree 部署（非 container-export），脚本按 v1.2 布局写死" >&2
    exit 1
fi
grep -q 'PARTLABEL=userdata' "${MNT}/etc/fstab" || { echo "ERROR: fstab 无 PARTLABEL=userdata 根行" >&2; exit 1; }
test -x "${MNT}/usr/bin/systemctl" || { echo "ERROR: 非 Fedora 容器根？" >&2; exit 1; }
# ostree→sysroot/ostree 悬空软链 + /sysroot/ostree/repo 孤儿仓库（实测 2G，
# 无任何部署引用）：全清，防 ostree 工具链对空仓库做迷惑操作 + 省刷写
rm -f "${MNT}/ostree"
rm -rf "${MNT}/sysroot"
log "  布局 OK（container-export，fstab PARTLABEL=userdata + growfs，sysroot 孤儿仓库已清）"

sed -Ei "s|^PARTLABEL=userdata([[:space:]]+/[[:space:]])|UUID=$uuid\\1|" "$MNT/etc/fstab"
echo "$uuid" > "$MNT/etc/armada-root-uuid"
log "2) Nura Final $KERNEL_RELEASE"
mkdir -p "$MNT/usr/lib/modules"
find "$MNT/usr/lib/modules" -mindepth 1 -maxdepth 1 -exec rm -rf {} +
tar --warning=no-unknown-keyword --no-same-owner -xzf "$APK" -C "$MNT" boot usr/lib/modules
depmod -b "$MNT" "$KERNEL_RELEASE"
"$REPO/build_files/pair-esp.sh" "$MNT" "$uuid"

# ---------------------------------------------------------------- 3) meizu 层注入
log "3) meizu 层注入（system_files/，睡眠 mask 件不在树中）"
# Debian 时代防睡死三件（sm20-nosleep / 两份 sleepmask tmpfiles）绝不在
# system_files 树中——它们 mask 掉 sleep/suspend.target 会废掉 fake-suspend
# （实机事故：电源键睡眠假死，docs/M2381-ARMADA-PORT-20261011.md §4.8）。
# 这里的 basename 排除是纵深防御，防上游/层侧将来污染。
rsync --chown=0:0 -aHA --exclude='sm20-nosleep.conf' \
    --exclude='sm20-sleepmask.conf' --exclude='meizu-sleepmask.conf' \
    "${SF}/etc/" "${MNT}/etc/"
rsync --chown=0:0 -aHA --exclude='modules' --exclude='firmware' \
    "${SF}/usr/" "${MNT}/usr/"
# r5 and the device r124 topology are the only board overlays.
tar --no-same-owner -xzf "$DIR/inputs/$FIRMWARE" -C "$STAGE" lib/firmware
rsync --chown=0:0 -aH "$STAGE/lib/firmware/" "$MNT/usr/lib/firmware/"
rsync --chown=0:0 -aH "$SF/usr/lib/firmware/" "$MNT/usr/lib/firmware/"

# ---------------------------------------------------------------- 4) enable 集 + 调试件
# 持久 journal（v4 热修实锤：boot#1 早期死亡无从取证——volatile journal 随断电
# 蒸发；journald Storage=auto 见目录即持久）。目录属 root 0755，tmpfiles 惯例。
mkdir -p "${MNT}/var/log/journal"
chmod 0755 "${MNT}/var/log/journal"
# 时区：默认不动（保持上游 UTC）。需要本地时区者构建时传 ROOT_TZ=Asia/Shanghai，
# 或刷后在系统里 timedatectl set-timezone <tz>——发布镜像不预设任何时区。
[ -n "${ROOT_TZ:-}" ] && ln -sf "/usr/share/zoneinfo/${ROOT_TZ}" "${MNT}/etc/localtime" && log "  时区 → ${ROOT_TZ}"

log "4) enable：meizu 编排链 + 调试件（软链进 multi-user.target.wants，按落点选目标）"
for u in m2381-ncm-gadget m2381-usb0-ip gpu-idle-damp meizu-audio-wireplumber-kick \
         meizu-pas meizu-touch meizu-amps meizu-noswr meizu-sndcard-bind \
         meizu-audio-route meizu-bind-nfc-haptics meizu-memsleep qbootctl-meizu; do
    TGT=""
    for base in /etc/systemd/system /usr/lib/systemd/system /lib/systemd/system; do
        [ -f "${MNT}${base}/${u}.service" ] && { TGT="${base}/${u}.service"; break; }
    done
    if [ -n "${TGT}" ]; then
        ln -sfn "${TGT}" "${MNT}/etc/systemd/system/multi-user.target.wants/${u}.service"
        log "  + enable ${u}"
    else
        echo "missing unit $u" >&2; exit 1
    fi
done
# RTC：r81+ 内核 HCTOSYS/SYSTOHC 已钉 rtc1（pm8xxx 走电正主），用户态持久化三件
# （sm20-rtc1-restore/save.timer/time-wait cap）自 r81 起撤出——勿再回加，r80 及
# 以前的老腿才需要（nura 2026-10-11 回信第三节）。
for u in sshd inputplumber; do
    test -f "$MNT/usr/lib/systemd/system/$u.service"
    ln -sfn "/usr/lib/systemd/system/$u.service" "$MNT/etc/systemd/system/multi-user.target.wants/$u.service"
done
ln -sfn /usr/lib/systemd/system/sddm.service "$MNT/etc/systemd/system/display-manager.service"
# Fedora sshd-keygen@ creates a unique host key on first boot.
test -f "$MNT/usr/lib/systemd/system/sshd-keygen@.service"
find "$MNT/etc/ssh" -maxdepth 1 -name 'ssh_host_*_key*' -delete
PW_HASH=$(openssl passwd -6 "$ROOT_PW")
sed -i "s|^root:[^:]*:|root:$PW_HASH:|" "$MNT/etc/shadow"
# root 密码 SSH：上游 Fedora 底盘无生效 PermitRootLogin = 默认 prohibit-password，
# 密码登录在策略层被拒（r84 云端盘首发实锤：shadow 哈希与 crypt(123456) 对拍一致仍必拒，
# 本地时代 authorized_keys 兜底从未真测密码路径）——drop-in 显式放行；
# 30- 前缀先于 40/50 redhat 件被读到（sshd 配置首见为准）
install -d -m0755 "${MNT}/etc/ssh/sshd_config.d"
printf 'PermitRootLogin yes\nPasswordAuthentication yes\n' \
    | tee "${MNT}/etc/ssh/sshd_config.d/30-m2381-root-pw.conf" >/dev/null
echo meizu20 | tee "${MNT}/etc/hostname" >/dev/null

# ---------------------------------------------------------------- 5) 手术
log "5) 手术：boot_b 重写件 / bootupd / RNDIS / sheng 专件 / Decky"
for u in armada-bootimg-sync armada-esp-rename armada-boot-hotkeys \
         armada-usbgadget xiaomi-sheng-thp armada-update-reserve bootloader-update \
         bootc-generic-growpart; do
    rm -f "${MNT}/etc/systemd/system/multi-user.target.wants/${u}.service" 2>/dev/null || true
done
for unit in armada-usbgadget.service ostree-remount.service ostree-finalize-staged.service \
            armada-bootimg-sync.service armada-esp-rename.service armada-boot-hotkeys.service \
            bootc-fetch-apply-updates.service bootc-fetch-apply-updates.timer meizu-audio.service; do
    ln -sfn /dev/null "$MNT/etc/systemd/system/$unit"
done
# bootc-generic-growpart：static unit 被非 wants 路径拉起（10-armada-bare-metal
# drop-in），摘 wants 不够——真 mask（r84 首启 --failed=1 实锤；growfs 由 fstab
# x-systemd.growfs 负责）。
ln -sf /dev/null "${MNT}/etc/systemd/system/bootc-generic-growpart.service"
# sddm 会话归位：底盘 zz-steamos-autologin 钉 armada-plasma（zz- 字母序压过
# armada.conf 的 gamescope 会话）→ 首启进 Plasma llvmpipe crash 黑屏（r84 首启
# 实锤）。删 zz 件 = gamescope-session-steam 接管（armada.conf 自带 Relogin）。
rm -f "${MNT}/etc/sddm.conf.d/zz-steamos-autologin.conf"
# armada-controller-type：走 InputPlumber CompositeDevice D-Bus——m2381 无内置手柄
# ⇒ 开机必无 CompositeDevice，apply 必炸（首启实锤）。默认目标本来就是
# deck-uhid（defaults.conf 首位），接手柄后手动 `controller-type apply` 即可。
ln -sf /dev/null "${MNT}/etc/systemd/system/armada-controller-type.service"
# plugin_loader（Decky）：首启 exit-code 连炸（首启实锤）；要插件时在设备上 unmask。
ln -sf /dev/null "${MNT}/etc/systemd/system/plugin_loader.service"
rm -f "${MNT}/etc/systemd/system/multi-user.target.wants/plugin_loader.service" 2>/dev/null || true

# os-release 归位：52-configure-os-release 的产物在容器导出路径上丢了（实测
# /usr/lib/os-release 还是 Fedora 44 内容）。按上游脚本同款格式重写。
ARMADA_VER=$(cat "${MNT}/usr/lib/armada/version" 2>/dev/null || echo unknown)
if command -v setfattr >/dev/null; then
    tee "${MNT}/usr/lib/os-release" >/dev/null <<EOF
NAME="Armada"
VERSION="${ARMADA_VER}"
ID=armada
ID_LIKE="fedora"
VERSION_ID="44"
BUILD_ID="${ARMADA_VER}"
PRETTY_NAME="Armada ${ARMADA_VER}"
DEFAULT_HOSTNAME=armada
IMAGE_ID=armada
IMAGE_VERSION="${ARMADA_VER}"
HOME_URL="https://armadaos.dev/"
DOCUMENTATION_URL="https://armadaos.dev/"
SUPPORT_URL="https://armadaos.dev/troubleshooting/frequently-asked-questions/"
BUG_REPORT_URL="https://github.com/armada-os/armada/issues"
EOF
    log "  os-release → Armada ${ARMADA_VER}（/etc 软链同源）"
fi

# FEX x86 腿：上游两个 zstd sqsh **保持原样直挂**——r81 内核已带
# CONFIG_SQUASHFS_ZSTD/XZ=y（2026-10-11 点火 PASS：#82 实机 loop 挂 zstd 原件成功）。
# 旧 r80 及以前腿无 zstd 支持，需要 gzip 重压——那种组合已废弃，勿回退。
# 唯一要守护的是 Mesa 件本体的 user.component=fex-mesa xattr（FEX 分类组件用）。
FEX_ROOT="${MNT}/usr/share/fex-emu/RootFS"
if command -v setfattr >/dev/null; then
    setfattr -n user.component -v fex-mesa "${FEX_ROOT}/ArmadaMesa.sqsh" 2>/dev/null \
        && log "  FEX Mesa user.component xattr 已复打" || log "  WARN: Mesa xattr 复打失败"
else
    log "  WARN: 宿主无 setfattr，FEX Mesa xattr 未复核"
fi
for name in ArchLinux ArmadaMesa; do
    [ -f "${FEX_ROOT}/${name}.sqsh" ] && log "  FEX ${name}.sqsh 保持 zstd 原件（r81 直挂）"
done

# ---------------------------------------------------------------- 6) fstab 复核
log "6) fstab 复核"
cat "${MNT}/etc/fstab"
grep -q "x-systemd.growfs" "${MNT}/etc/fstab" || { echo "ERROR: fstab 无 growfs" >&2; exit 1; }

# ---------------------------------------------------------------- 7) 卸载 + 收缩 + 点验
log "7) 卸载"
sync
umount "${MNT}"
losetup -d "${LOOP}"; LOOP=""

"${REPO}/post_process/finalize-m2381-image.sh" "${OUT_IMG}.tmp"
mv "${OUT_IMG}.tmp" "${OUT_IMG}"
"${REPO}/post_process/verify-m2381-image.sh" "${OUT_IMG}" || {
    echo "FATAL: 复核有败项，产物保留为 ${OUT_IMG}.reject" >&2
    mv "${OUT_IMG}" "${OUT_IMG}.reject"
    exit 1
}

e2fsck -fn "$OUT_IMG"
log "DONE: $DIR/$MU $DIR/$ESP_OUT $OUT_IMG"
