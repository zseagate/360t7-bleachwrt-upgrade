# 360T7 升级 bleachwrt 24.10 全记录

把一台吃灰的 **360T7** 从 ImmortalWrt 18.06 升级到 **bleachwrt mini 24.10.5**（内核 6.18.66）的完整过程：备份、换 U-Boot、TFTP 救援、刷机翻车、写回 hanwckf U-Boot、最终配置，以及一路上踩过的坑。

> 本文档和脚本只记录方法与结果。**Factory 校准分区、旧配置备份、WiFi / root 密码、订阅链接均不在本仓库内。**


## 一句话结论

**bleachwrt 必须配 hanwckf 的 108M U-Boot，不能配 OpenWrt 官方 FIT U-Boot。**

两者的 flash 布局互不兼容：

| 固件 | 需要的 U-Boot | 镜像格式 |
|---|---|---|
| OpenWrt / ImmortalWrt 官方 `qihoo_360t7` | OpenWrt 官方 U-Boot（FIT 布局） | `sysupgrade.itb` |
| **bleachwrt mini** | **hanwckf bl-mt798x 108M 布局** | `sysupgrade.bin`（tar：`kernel` + `root`） |

用 `sysupgrade -F` 把 bleachwrt 强刷进 FIT 布局，写入会“成功”，但 U-Boot 找不到可启动镜像，结果是 **无限重启：能 ping 通、22/80 全关、MAC 每轮都变**。这不是砖，换回正确的 U-Boot 就能救。

## 最终状态

| 项目 | 配置 |
|---|---|
| 固件 | bleachwrt mini 24.10.5 |
| 内核 | 6.18.66 |
| U-Boot | hanwckf 2022.07-rc3（20230823） |
| LAN | `192.168.9.1/24`，DHCP `100–249` |
| WAN | DHCP（光猫拨号，取得 `192.168.1.3`） |
| 2.4G | `greenzx_2.4G`，ch1 / HE20 / 27 dBm |
| 5G | `greenzx_5G`，ch149 / HE80 / 29 dBm |
| 漫游 | 11r + 11k + 11v |
| 代理 | mihomo 全套（内核 + TUN + 面板 + 去广告 + 国内直连） |
| Overlay | 46.2 MB 可写 |


## 仓库结构

```
.
├── README.md                 # 本文件
├── docs/
│   └── upgrade-log.md        # 完整升级复盘（含 6 个坑）
├── scripts/
│   ├── backup.sh             # 旧系统上备份 Factory 与配置
│   ├── write-uboot.sh        # 写 BL2 / FIP
│   ├── tftp-recovery.sh      # Linux 主机搭 TFTP 救援
│   ├── flash-bleachwrt.sh    # 从 hanwckf U-Boot 网页刷机
│   └── setup-wifi.sh         # 最终 LAN / WiFi 配置
└── firmware/
    ├── README.md             # 固件说明与下载方式
    └── SHA256SUMS            # 校验和
```

> 公众号文章（Markdown + 内联样式 HTML + 配图）不放在本仓库，另行发布。

## 固件下载

固件体积较大，放在 **GitHub Releases**，不进入 git 历史：

- Release 页面：<https://github.com/zseagate/360t7-bleachwrt-upgrade/releases/tag/firmware-2026-12-06>
- 校验和见 [`firmware/SHA256SUMS`](firmware/SHA256SUMS)

包含：

| 文件 | 用途 |
|---|---|
| `bleachwrt-aria.bin` | bleachwrt mini 24.10.5 完整镜像（hanwckf 108M 布局） |
| `openwrt-...-sysupgrade.itb` | OpenWrt 官方 24.10.5，用于 FIT 布局落地 / 回官方 |
| `openwrt-...-initramfs-recovery.itb` | TFTP 救援用的内存系统 |
| `openwrt-...-preloader.bin` | 官方 BL2 |
| `openwrt-...-bl31-uboot.fip` | 官方 FIT U-Boot |
| `360t7-OLD-uboot-fip.bin` | hanwckf U-Boot（本项目最终使用） |
| `kmod-mtd-rw_*.ipk` | 解锁只读 `fip` 分区所需内核模块 |

> 下载后务必核对 `sha256sum`。刷机前先读 [`docs/upgrade-log.md`](docs/upgrade-log.md)。

## 快速路线

1. **备份**：Factory 分区 + `/etc/config`（`scripts/backup.sh`）。
2. **换 U-Boot**：写官方 BL2 + FIP，或直接写 hanwckf FIP（二选一，取决于你要刷哪个固件）。
3. **TFTP 启动**：`192.168.1.254` 上跑 `tftpd-hpa`，让设备拉 `initramfs-recovery.itb`。
4. **落地系统**：官方 `sysupgrade.itb` 或直接进 hanwckf U-Boot 网页刷 bleachwrt。
5. **恢复配置**：LAN、WiFi、代理。

完整命令与失败处置见 [`docs/upgrade-log.md`](docs/upgrade-log.md)。

## 敏感信息

本仓库**不包含**：

- Factory 校准分区备份（`360t7-factory.bin`）
- 旧系统配置备份（`360t7-18.06-config.tgz`）
- 真实 WiFi 密码、root 密码
- 代理订阅链接、面板密钥

文章与脚本中的密码一律为占位符，请替换成你自己的。

## 免责声明

刷机有风险。确认你使用的是 **360T7**、能接受设备暂时不可用，并已备份 Factory 分区。因操作不当导致的损坏，作者不承担责任。

## License

脚本与文档以 MIT 协议发布；固件版权归各自上游项目所有。
