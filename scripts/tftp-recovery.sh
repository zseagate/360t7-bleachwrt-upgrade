#!/bin/sh
# tftp-recovery.sh — Linux 主机搭 TFTP 救援环境
# 前置：路由器已换新 U-Boot（官方 FIT），设备每 5 秒向 192.168.1.254
# 请求 openwrt-mediatek-filogic-qihoo_360t7-initramfs-recovery.itb
# 本脚本负责：网卡静态地址、tftpd-hpa 配置、防火墙放行、守护地址。

set -e

IFACE="${1:-eth0}"          # 直连路由器 LAN 口的网卡
DIR="${2:-$HOME/Downloads/tftp}"

echo "== 1. 静态地址（写进 NetworkManager，防止被抹掉）="
nmcli con show --active | awk 'NR>1{print $1}' | head -1 > /tmp/nm_con.txt
CON=$(cat /tmp/nm_con.txt)
echo "   使用连接：$CON"
nmcli con mod "$CON" +ipv4.addresses 192.168.1.254/24
nmcli con up "$CON"

echo "== 2. TFTP 目录与文件名（必须无版本号）="
mkdir -p "$DIR"
cp "$HOME/Downloads"/openwrt-24.10.5-*-initramfs-recovery.itb \
   "$DIR/openwrt-mediatek-filogic-qihoo_360t7-initramfs-recovery.itb" 2>/dev/null || true
ls -l "$DIR"

echo "== 3. 安装并配置 tftpd-hpa =="
sudo apt install -y tftpd-hpa
sudo sed -i \
  "s|^TFTP_DIRECTORY=.*|TFTP_DIRECTORY=\"$DIR\"|; s|^TFTP_ADDRESS=.*|TFTP_ADDRESS=\"192.168.1.254:69\"|" \
  /etc/default/tftpd-hpa
sudo systemctl restart tftpd-hpa

echo "== 4. 防火墙放行 UDP/69 =="
sudo ufw allow from 192.168.1.0/24 to any port 69 proto udp

echo "== 5. 地址守护（防止 NM 再抹掉）="
cat > /tmp/ip-keep.sh <<'EOF'
#!/bin/sh
while :; do
  ip addr add 192.168.1.254/24 dev "$IFACE" 2>/dev/null || true
  sleep 2
done
EOF
chmod +x /tmp/ip-keep.sh
nohup /tmp/ip-keep.sh >/dev/null 2>&1 &

echo "== 6. 验证 =="
ss -uln | grep :69
sudo journalctl -u tftpd-hpa -f --no-pager | grep RRQ &

echo "就绪。上电路由器，看到 RRQ 即开始下载。"
