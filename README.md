<h1 align="center">Armada (meizu-m2381)</h1>

<p align="center"><strong>面向魅族 20 的 SteamOS 类 Linux 系统</strong></p>

<p align="center">
  在魅族 20(<code>m2381</code>,SM8550)上运行
  <a href="https://github.com/armada-os/armada">Armada</a>——Steam、FEX、Proton 与
  Game Mode,直接刷入设备内部存储,<strong>不含 bootc/OSTree/OTA</strong>。
</p>

<p align="center">
  <a href="LICENSE.md"><img alt="GPL-2.0-or-later license" src="https://img.shields.io/badge/license-GPL--2.0--or--later-18181a?style=flat"></a>
  <a href="https://github.com/code002-2/armada-sheng"><img alt="upstream" src="https://img.shields.io/badge/fork%20of-armada--sheng-18181a?style=flat"></a>
</p>

> [!WARNING]
> **本项目为试验项目,仅供娱乐。** 安装需要**已解锁的 bootloader**,并会刷写设备分区——
> 可能导致设备变砖、分区损坏或数据丢失,**请先备份数据**。移植者只在魅族 20
> (m2381)一台设备上验证过,不承诺任何设备上的可用性与安全性。

## r86 候选版

**尚未通过 Armada 实机验收。** 本轮保留 armada-sheng v1.2、Steam 游戏模式、FEX、InputPlumber 和单分区 ext4，迁移到 [Nura Final r206](https://github.com/RiverKawa271828/nura-meizu-m2381/releases/tag/r206) 的 Linux 7.4.0、固件 r5 和 device r124 的部分设备配置。

| 分区 | 同一次 Actions 构建的文件 | 用途 |
|---|---|---|
| `boot_b` | `mu-r200-1ad82a74.img` | 原样复用发布版 Mu 和内置救援树 |
| `recovery_a` | `esp-recovery-armada-r86.img.gz` 解压 | 外置设备树、内核、Armada initramfs 和本次根 UUID |
| `userdata` | `meizu-meizu20-armada-r86.img.xz.??` 合并解压 | Armada、对应内核模块和设备适配层 |

**不要直接刷 Nura 的 v152，也不要混用两次构建的 ESP 和 userdata。** 每次构建的 UUID 都不同。刷写 userdata 会清空原系统及用户数据。完整步骤见[刷写与验收](docs/flashing-meizu-m2381.md)。

### 设备适配

- 扬声器走双 CS35L45 的 CSPL 保护路径。校准失败关闭输出。旧版有直驱风险，请勿沿用其路由或 UCM。候选版的实机校准、双麦切换和音质仍待验证。
- 保留 NCM 调试、触控定向绑定、qbootctl、GPU 空闲限频和 fake-suspend。本轮未启用蜂窝网络、相机、真挂睡或三系统布局。
- 仅用于受信任的测试网络。NCM 地址为 `172.16.42.1`，SSH 初始账号为 `root`，密码为 `123456`。首次连接后立即改密。

### 仅云端构建

在 GitHub Actions 的 **Armada candidate** 工作流选择目标分支运行。候选开发分支上的管线或适配层变更也会触发构建。工作流只读仓库，留存 30 天的 Actions Artifact，不创建标签或 Release。公开仓库的候选产物也可能被其他已登录用户下载。

本机可运行 `bash tests/check.sh` 做静态和模拟检查。输入哈希见 [BUILD.env](kernel-m2381/BUILD.env)，启动设计和待验项见 [r86 说明](docs/RELEASE-NOTES-r86.md)。[历史资料](docs/README.md) 中 r84/r85 的刷写方式仅供考据。

## 致谢

- [Armada](https://github.com/armada-os/armada) 与
  [armada-sheng](https://github.com/code002-2/armada-sheng) —— 底盘与构建流形态
- [Nura meizu-m2381](https://github.com/RiverKawa271828/nura-meizu-m2381) 提供 Mu、内核、设备树、固件和设备包。感谢 [shum-elli](https://github.com/shum-elli/meizu20-linux) 的 Armada 实机适配记录和 UCM 兼容性线索。
- [postmarketOS](https://postmarketos.org/) pmaports —— meizu20 设备包原型
- ROCKNIX / [Bazzite](https://bazzite.gg/) —— 上游设备适配与镜像工具源头

## 许可

本仓原创内容以 **GPL-2.0-or-later** 提供,成分溯源见
[LICENSE.md](LICENSE.md)。镜像内 Steam 客户端为 Valve 专有软件,按上游 Armada
同款口径分发。
