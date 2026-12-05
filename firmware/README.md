# 固件说明

固件体积较大，放在 **GitHub Releases**，不进入 git 历史。

## 下载

Release 页面：<https://github.com/zseagate/360t7-bleachwrt-upgrade/releases>

下载后务必校验：

```sh
sha256sum -c SHA256SUMS
```

## 文件清单

| 文件 | 大小 | 用途 |
|---|---|---|
| `bleachwrt-aria.bin` | 48,978,712 B | bleachwrt mini 24.10.5 完整镜像（hanwckf 108M 布局） |
| `openwrt-24.10.5-mediatek-filogic-qihoo_360t7-squashfs-sysupgrade.itb` | 10,432,808 B | OpenWrt 官方 24.10.5，FIT 布局落地 / 回官方 |
| `openwrt-mediatek-filogic-qihoo_360t7-initramfs-recovery.itb` | 8,585,216 B | TFTP 救援用内存系统 |
| `openwrt-24.10.5-mediatek-filogic-qihoo_360t7-preloader.bin` | 226,133 B | 官方 BL2 |
| `openwrt-24.10.5-mediatek-filogic-qihoo_360t7-bl31-uboot.fip` | 1,024,385 B | 官方 FIT U-Boot |
| `360t7-OLD-uboot-fip.bin` | 694,785 B | hanwckf U-Boot（2022.07-rc3 / 20230823），本项目最终使用 |
| `kmod-mtd-rw_6.6.119.2021.02.28~e8776739-r1_aarch64_cortex-a53.ipk` | 2,451 B | 解锁只读 `fip` 分区所需内核模块 |

## 重要约束

- **bleachwrt 只能配 hanwckf 108M U-Boot**；官方 FIT U-Boot 与其布局互不兼容，强刷会无限重启。
- **Factory 校准分区备份、旧系统配置备份不在本仓库**，请自行妥善保存，不要公开。

## 来源

- OpenWrt 官方：<https://downloads.openwrt.org/releases/24.10.5/targets/mediatek/filogic/>
- bleachwrt：bleachwrt 官方发布
- hanwckf U-Boot：hanwckf/bl-mt798x releases
