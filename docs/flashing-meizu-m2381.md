# 魅族 20 · r86 候选三件套验收

仅适用于已解锁的标准 m2381，Flyme 12.6.0.0A 基线，活动槽 b，原始单 userdata 布局。**刷写清空 userdata，也会覆盖 boot_b 和 recovery_a。** 先备份数据、在用启动件和同轮可恢复根镜像。不要在三系统或分区布局不明的机器上执行。以下步骤仅供本人在场、有验收窗口时使用。

## 1. 校验一个完整的 Actions Artifact

解开 Artifact 到空目录，在该目录执行。核对 MANIFEST.txt 中的提交、运行编号和 UUID，校验任一步失败都应停止。

```bash
set -euo pipefail
sha256sum -c SHA256SUMS
cat MANIFEST.txt
gzip -dk esp-recovery-armada-r86.img.gz
cat meizu-meizu20-armada-r86.img.xz.?? | xz -dc > meizu-meizu20-armada-r86.img
sha256sum -c RAW-SHA256SUMS
```

## 2. 在场逐项刷写

保持插线，确认没有另一条线占用 fastboot。下列命令中的脚本路径指向本仓。先检查序列号、槽位和布局，只连接一台目标设备。任一异常立即停手。

```bash
fastboot devices
fastboot getvar current-slot
fastboot getvar partition-size:recovery_a
fastboot getvar partition-size:userdata
```

确认槽位为 b 后，在产物目录将 REPO 指到本仓绝对路径。逐条检查 OKAY。已通过读回确认 Mu 完全一致时可跳过第一条。不要拿 Nura 的 ESP 替代 Armada ESP。

```bash
"$REPO/post_process/flash-meizu.sh" boot_b=mu-r200-1ad82a74.img
"$REPO/post_process/flash-meizu.sh" recovery_a=esp-recovery-armada-r86.img
"$REPO/post_process/flash-meizu.sh" userdata=meizu-meizu20-armada-r86.img
fastboot reboot
```

大镜像写完后如 ABL 暂无响应，保持供电等待，勿强启。出现异常先保留日志，不要连续覆盖分区。

## 3. 首启和读回

在设备 root shell 执行。Mu 只读镜像长度，ESP 读整个 100 MiB 分区。与 RAW-SHA256SUMS 完整对比。userdata 首启会扩容，改查 UUID。

```bash
head -c 1105920 /dev/disk/by-partlabel/boot_b | sha256sum
sha256sum /dev/disk/by-partlabel/recovery_a
findmnt -nro UUID /
cat /proc/cmdline
uname -a
passwd
```

应为 7.4.0，主项有 `nura.entry=0`，根 UUID 同时匹配 MANIFEST.txt 和内核参数。宿主运行 `post_process/post-flash-health.sh`，默认 SSH 到 root@172.16.42.1。检查槽 b 的 Successful 为 1、重试计数稳定、EXT4 无错误、服务无失败。每次重启后复查，共三次。

**音频先查保护，后试听。** 确认 `journalctl -b -u meizu-audio-route` 有双路 CSPL 成功记录，健康检查通过，再从低音量开始。任何失败都保留静音和日志，禁止恢复旧直驱。检查双麦、触控、Wi-Fi、手柄进游戏、QAM、桌面往返和电源键假睡眠。

## 4. 回退

恢复已备份且同轮配对的三件套。回 Nura 时使用其[完整安装指南](https://github.com/RiverKawa271828/nura-meizu-m2381/blob/main/docs/FLASHING.md)和匹配的根镜像。恢复 userdata 会再次清空数据。无法进入 fastboot 时停止写入。
