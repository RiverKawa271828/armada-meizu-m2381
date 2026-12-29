# m2381 设备覆盖层

r86 使用 Nura Final 的 pmaports 提交 `cf83e499ff71db97af49b727ceb08e9f4961df4f` 中 `device/downstream/device-meizu-meizu20` 的触控、功放、声卡绑定、拓扑、UCM 和相关配置。仓内保存所需文件，云构建不依赖相邻工作区。

- 保留 GENI 黑名单和串行绑定，避免 880000.i2c。Armada 仍仅启动 ADSP/CDSP，未迁入基带服务。
- CSPL 由 `meizu-audio-route.sh` 管理。使用设备包的 DSP 路由和校准值，改用 ALSA 静音流，避免依赖 Nura 的 PulseAudio 用户。UCM 不再控制功放开关。旧 WCD 音频单元被屏蔽。
- 设备配置仍使用横屏旋转、fake-suspend 和 gpu-idle-damp。NCM、qbootctl 和 SSH 由原 Armada 适配层提供。
- 固件仅从校验过的 r206 发布包解出，另加本目录的 r124 拓扑。不要叠加旧 work/layer。

详见 [r86 说明](../docs/RELEASE-NOTES-r86.md)。
