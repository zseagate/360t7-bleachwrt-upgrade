#!/bin/sh
# flash-bleachwrt.sh — 从 hanwckf U-Boot 网页刷 bleachwrt
# 前置：fip 已写回 hanwckf U-Boot；电脑 IP 在 192.168.1.x；
# 路由器处于 hanwckf U-Boot 网页模式（断电→按住 RESET→上电 8 秒松开）。

set -e

FW="${1:-$HOME/Downloads/bleachwrt-aria.bin}"

echo "== 1. 上传固件 =="
curl -F "firmware=@$FW" http://192.168.1.1/upload

echo "== 2. 触发写入（这一步才真正写 flash）="
curl -s http://192.168.1.1/flashing.html >/dev/null

echo "== 3. 等待 1~3 分钟自动重启 =="
sleep 90

echo "== 4. 验证 =="
ping -c3 192.168.9.1
