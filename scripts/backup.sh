#!/bin/sh
# backup.sh — 旧系统上备份 Factory 分区与配置
# 用法：在旧系统（ImmortalWrt 18.06）上执行，或从本机通过 SSH 执行
# 产物：360t7-factory.bin（Factory 校准）、360t7-18.06-config.tgz（/etc/config）
# 这两个文件是回退底线，不要上传到任何公开仓库。

set -e

OLD_IP="${1:-192.168.1.1}"
OUT="${2:-$HOME/Downloads}"
mkdir -p "$OUT"

echo "== 1. 确认 Factory 分区编号 =="
FACTORY_MTD=$(ssh "root@$OLD_IP" 'grep -i factory /proc/mtd' | awk -F: '{print $1}')
echo "   Factory -> $FACTORY_MTD"

echo "== 2. 导出旧配置 =="
ssh "root@$OLD_IP" 'tar czf - /etc/config 2>/dev/null' > "$OUT/360t7-18.06-config.tgz"
ls -l "$OUT/360t7-18.06-config.tgz"

echo "== 3. 备份 Factory 分区 =="
ssh "root@$OLD_IP" "dd if=$FACTORY_MTD of=/tmp/factory.bin && cat /tmp/factory.bin" \
  > "$OUT/360t7-factory.bin"
ls -l "$OUT/360t7-factory.bin"

echo "== 4. 校验 =="
SZ=$(stat -c%s "$OUT/360t7-factory.bin" 2>/dev/null || stat -f%z "$OUT/360t7-factory.bin")
if [ "$SZ" -ne 2097152 ]; then
  echo "   警告：Factory 大小 $SZ 不是预期的 2097152，请人工核对！"
else
  echo "   Factory 大小正确（0x200000）"
fi

echo "完成。备份文件只存在本机，敏感数据不要公开。"
