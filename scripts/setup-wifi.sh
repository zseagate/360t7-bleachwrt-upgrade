#!/bin/sh
# setup-wifi.sh — 最终 LAN / WiFi 配置
# 在 bleachwrt 上执行。WiFi 密码请替换成你自己的。

set -e

echo "== 1. LAN =="
uci set network.lan.ipaddr='192.168.9.1'
uci set network.lan.netmask='255.255.255.0'
uci set dhcp.lan.start='100'
uci set dhcp.lan.limit='150'
uci commit network
/etc/init.d/network restart

echo "== 2. 主机名 =="
uci set system.@system[0].hostname='360t7'
uci commit system

echo "== 3. WiFi =="
# 2.4G
uci set wireless.radio0.channel='1'
uci set wireless.radio0.htmode='HE20'
uci set wireless.radio0.txpower='27'
uci set wireless.radio0.disabled='0'
# 5G
uci set wireless.radio1.channel='149'
uci set wireless.radio1.htmode='HE80'
uci set wireless.radio1.txpower='29'
uci set wireless.radio1.disabled='0'

uci add wireless wifi-iface
uci set wireless.@wifi-iface[-1].device='radio0'
uci set wireless.@wifi-iface[-1].network='lan'
uci set wireless.@wifi-iface[-1].mode='ap'
uci set wireless.@wifi-iface[-1].ssid='greenzx_2.4G'
uci set wireless.@wifi-iface[-1].encryption='psk-mixed'
uci set wireless.@wifi-iface[-1].key='YOUR_WIFI_PASSWORD'

uci add wireless wifi-iface
uci set wireless.@wifi-iface[-1].device='radio1'
uci set wireless.@wifi-iface[-1].network='lan'
uci set wireless.@wifi-iface[-1].mode='ap'
uci set wireless.@wifi-iface[-1].ssid='greenzx_5G'
uci set wireless.@wifi-iface[-1].encryption='psk-mixed'
uci set wireless.@wifi-iface[-1].key='YOUR_WIFI_PASSWORD'

# 漫游
uci set wireless.@wifi-iface[0].ieee80211r='1'
uci set wireless.@wifi-iface[0].mobility_domain='4f57'
uci set wireless.@wifi-iface[0].ieee80211k='1'
uci set wireless.@wifi-iface[0].ieee80211v='1'
uci set wireless.@wifi-iface[1].ieee80211r='1'
uci set wireless.@wifi-iface[1].mobility_domain='4f57'
uci set wireless.@wifi-iface[1].ieee80211k='1'
uci set wireless.@wifi-iface[1].ieee80211v='1'
uci commit wireless
wifi reload

echo "== 4. WAN（DHCP）="
uci set network.wan.proto='dhcp'
uci commit network
ifup wan

echo "完成。双频 AP 已生效。"
