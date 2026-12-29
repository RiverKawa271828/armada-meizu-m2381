# Armada r86 · Nura Final 适配候选

本轮以 [Nura Final r206](https://github.com/RiverKawa271828/nura-meizu-m2381/releases/tag/r206) 的公开 CI 资产为准。开发机上的实验 Mu、v151 和旧 r85 的 v71 均不参与构建。**云端构建通过，尚待实机验收。**

[Actions #15](https://github.com/RiverKawa271828/armada-meizu-m2381/actions/runs/52555669806) 使用提交 `857bd4a`，11 个步骤全部成功。登录 GitHub 后可[下载候选包](https://github.com/RiverKawa271828/armada-meizu-m2381/actions/runs/52555669806/artifacts/18161242468)（4.93 GB，保留 30 天）。过期后重新构建会分配新的 UUID，需重新取得整套文件。

GitHub 报告的 ZIP SHA-256 为 `01f15e1ea5a50d0621347514c955c9cb66357d35ba25f6071df49ce8730e36b9`。解包后用 SHA256SUMS 检查传输件，用 RAW-SHA256SUMS 检查三份裸镜像。

## 构建与配对

1. 对 Mu、v152 模板、内核 APK 和固件压缩包逐份检查固定 SHA-256。底包仍为 armada-sheng v1.2，八片和合并后的 ext4 均校验。
2. 为 userdata 分配新 UUID，保留 fstab 的 growfs。内核、模块、DTB 来自同一 APK。解包固件时保留 Fedora 的 /lib 软链。
3. 从 v152 取 ARM64 BusyBox、blkid、switch_root 和动态库，配本仓的 [init](../build_files/init)。QEMU 在云端检查动态加载和 UUID 识别。主项按 UUID 只读挂载 UFS 根，检查根标记后交给 systemd。原 Mu 救援入口仍走内置命令行和救援树，**救援启动不算主项验收通过**。
4. 只读挂载收缩后的根，逐字节比较 EFI、DTB、initramfs 和菜单，检查模块 vermagic、音频固件、FEX 属性及会话服务。压缩后解压回比，输出传输和裸镜像两份 SHA-256 清单。

## 实机验收范围

按[三件套指南](flashing-meizu-m2381.md)检查启动、读回、三次重启、触控、Wi-Fi、USB、蓝牙手柄、游戏输入、QAM、桌面往返和电源键。扬声器须先通过两个 DSP 的状态和 CAL_R_SELECTED 核验，失败保持静音。校准常量沿用 r124 参考设备值，尚未确认个体差异。测试机右扬声器有历史损伤，音质需另行复核。

Nura 的真挂睡、视频硬解、蜂窝、传感器和相机结果不能直接视为 Armada 已通过。本轮保留 fake-suspend，不切换官方 OCI 底包，不采用三系统分区或二进制路径补丁。
