#!/bin/sh
# write-uboot.sh — 写官方 BL2 + FIP（换 OpenWrt 官方 FIT U-Boot）
# 前置：旧系统能 SSH 进；已 scp 好 preloader.bin 和 bl31-uboot.fip
# 注意：写完后旧系统起不来是正常的，设备进入 TFTP 恢复模式。

set -e

OLD_IP="${1:-192.168.1.1}"
BASE=openwrt-24.10.5-mediatek-filogic-qihoo_360t7

echo "== 1. 上传引导文件 =="
scp "$HOME/Downloads/$BASE-preloader.bin" "root@$OLD_IP:/tmp/"
scp "$HOME/Downloads/$BASE-bl31-uboot.fip" "root@$OLD_IP:/tmp/"

echo "== 2. 写 BL2 / FIP =="
ssh "root@$OLD_IP" "
  opkg install kmod-mtd-rw 2>/dev/null || true
  mtd write /tmp/$BASE-preloader.bin BL2 &&
  mtd write /tmp/$BASE-bl31-uboot.fip FIP
"

echo "== 3. 重启 =="
ssh "root@$OLD_IP" reboot

echo "完成。重启后旧系统不会起来，直接做 TFTP 救援（见 tftp-recovery.sh）。"
