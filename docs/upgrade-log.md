# 360T7 升级复盘：从 ImmortalWrt 18.06 到 bleachwrt 24.10.5

> 时间：2026-12-05 ～ 2026-12-06
> 设备：360T7（MT7981，128MB NAND / 256MB RAM）
> 起点：ImmortalWrt 18.06，内核 5.4.224
> 终点：bleachwrt mini 24.10.5，内核 6.18.66

![升级路线](images/02-route.png)

## 0. 先看结论

1. **bleachwrt 必须配 hanwckf 108M U-Boot**，不能配 OpenWrt 官方 FIT U-Boot。
2. 换完 U-Boot 后旧系统起不来是**正常现象**，设备会自己进入 TFTP 恢复循环，不需要精确掐 RESET 时序。
3. `sysupgrade -F` 只能跳过镜像校验，**不能把两种 flash 布局变成兼容**。
4. 所谓“变砖”的典型特征是：能 ping 通、22/80 全关、MAC 每轮启动都变。这时 SPI 里的 U-Boot 还活着，能救。
5. Factory 分区备份是底线，丢了 WiFi 校准数据可能永久无 WiFi。

## 1. 准备与备份

需要的文件：

| 文件 | 用途 |
|---|---|
| `openwrt-24.10.5-...-preloader.bin` | 官方 BL2 |
| `openwrt-24.10.5-...-bl31-uboot.fip` | 官方 FIT U-Boot |
| `openwrt-24.10.5-...-initramfs-recovery.itb` | TFTP 救援内存系统 |
| `openwrt-24.10.5-...-squashfs-sysupgrade.itb` | 官方持久系统 |
| `bleachwrt-mini-...-squashfs-sysupgrade.bin` | 目标固件 |
| `360t7-OLD-uboot-fip.bin` | hanwckf U-Boot（最终使用） |
| `kmod-mtd-rw_*.ipk` | 解锁只读 `fip` |

备份（脚本见 `scripts/backup.sh`）：

```sh
# 配置
ssh root@<旧机IP> 'tar czf - /etc/config 2>/dev/null' > 360t7-18.06-config.tgz

# Factory 校准分区，先确认 mtd 号
ssh root@<旧机IP> 'grep -i factory /proc/mtd'
ssh root@<旧机IP> 'dd if=/dev/mtd3 of=/tmp/factory.bin && cat /tmp/factory.bin' > 360t7-factory.bin

ls -l 360t7-factory.bin    # 应为 2,097,152 字节（0x200000）
```

> 本项目实测 Factory 在 `mtd3`。**不同固件分区编号可能不同，务必先看 `/proc/mtd`。**

## 2. 换 U-Boot（官方 FIT 路线）

旧 18.06 的固件校验器不认 24.10 的 itb，后台直接刷会失败，所以先换引导：

```sh
scp openwrt-24.10.5-...-preloader.bin root@<旧机IP>:/tmp/
scp openwrt-24.10.5-...-bl31-uboot.fip root@<旧机IP>:/tmp/

ssh root@<旧机IP> '
  opkg install kmod-mtd-rw 2>/dev/null
  mtd write /tmp/openwrt-24.10.5-...-preloader.bin BL2 &&
  mtd write /tmp/openwrt-24.10.5-...-bl31-uboot.fip FIP
'
ssh root@<旧机IP> reboot
```

> 分区名以 `/proc/mtd` 为准，常见为大写 `BL2` / `FIP`。
> 若报 `Can't open device for writing!`，先装 `kmod-mtd-rw` 并 `insmod mtd-rw.ko i_want_a_brick=1`。

重启后旧系统**不会起来**，设备直接进入 U-Boot 的 TFTP 恢复模式：

- 路由器地址：`192.168.1.1`
- 只回 ICMP，22/80 全关
- 每 5 秒向 `192.168.1.254` 发一次 RRQ，请求
  `openwrt-mediatek-filogic-qihoo_360t7-initramfs-recovery.itb`

## 3. TFTP 救援：三件事缺一不可

![TFTP 救援](images/04-tftp.png)

### 3.1 地址必须真的在

Linux 上手工加地址：

```sh
sudo ip addr add 192.168.1.254/24 dev <网卡>
```

但 NetworkManager 可能几分钟后把它抹掉。稳妥做法是写进连接配置：

```sh
nmcli con mod "<连接名>" +ipv4.addresses 192.168.1.254/24
nmcli con up "<连接名>"
```

或者跑一个每 2 秒补一次的守护脚本。

### 3.2 TFTP 服务必须绑对地址

```sh
sudo apt install tftpd-hpa
sudo sed -i \
  's|^TFTP_DIRECTORY=.*|TFTP_DIRECTORY="/path/to/tftp"|; s|^TFTP_ADDRESS=.*|TFTP_ADDRESS="192.168.1.254:69"|' \
  /etc/default/tftpd-hpa
sudo systemctl restart tftpd-hpa
```

目录里的文件名**必须去掉版本号**：

```
openwrt-mediatek-filogic-qihoo_360t7-initramfs-recovery.itb
```

### 3.3 防火墙必须放行

```sh
sudo ufw allow from 192.168.1.0/24 to any port 69 proto udp
```

验证：

```sh
ss -uln | grep :69
sudo journalctl -u tftpd-hpa -f | grep RRQ
sudo tcpdump -ni <网卡> 'udp or arp'
```

看到 RRQ 就说明设备找过来了。下载完成后 initramfs 会启动，默认地址 `192.168.1.1`，root 无密码或 `password`。

## 4. 刷官方 24.10.5 落地

```sh
scp openwrt-24.10.5-...-squashfs-sysupgrade.itb root@192.168.1.1:/tmp/
ssh root@192.168.1.1 'sysupgrade -n /tmp/openwrt-24.10.5-...-squashfs-sysupgrade.itb'
```

重启后进入官方 24.10.5：内核 6.6.119，root 无密码，overlay 约 79MB。此时是 **FIT 布局**。

## 5. 翻车：强刷 bleachwrt 后无限重启

```sh
scp bleachwrt-mini-...-squashfs-sysupgrade.bin root@192.168.1.1:/tmp/
ssh root@192.168.1.1 'sysupgrade -n /tmp/bleachwrt-mini-...-squashfs-sysupgrade.bin'
```

写入看似成功，重启后却是：

```
$ ping -c1 192.168.1.1
64 bytes from 192.168.1.1: icmp_seq=1 ttl=64  OK
$ nc -zv 192.168.1.1 22
22/tcp closed
$ nc -zv 192.168.1.1 80
80/tcp closed
$ arp -n 192.168.1.1
c6:f8:52:db:e7:f7
4a:ac:62:dc:bb:a0   ← 每次重启都变
```

![重启循环](images/05-bootloop.png)

### 根因

![布局对比](images/03-layout.png)

| | OpenWrt 官方 U-Boot | hanwckf U-Boot |
|---|---|---|
| 布局 | FIT | 108M |
| 引导对象 | `fit` 卷（kernel + rootfs 打包） | `kernel` + `root` 两个独立卷 |
| 镜像 | `sysupgrade.itb` | `sysupgrade.bin`（tar） |

bleachwrt 的 tar 被写进了 FIT 布局的分区，U-Boot 按 FIT 规则找不到 `fit` 卷，于是每轮启动都失败重来。MAC 每轮变化，是因为网络子系统每次都在未完成初始化的状态下重新生成地址。

**结论：不是砖，是布局不匹配。** 换回 hanwckf U-Boot 即可。

## 6. 救回来：写回 hanwckf U-Boot

再次用 TFTP 拉起 initramfs（官方 FIT U-Boot 还在，所以还能拉），然后：

```sh
# 1. 解锁只读 fip
opkg install /tmp/kmod-mtd-rw_*.ipk --force-depends
insmod /lib/modules/$(uname -r)/mtd-rw.ko i_want_a_brick=1
mtd unlock fip

# 2. 写入 hanwckf FIP 并校验
mtd write /tmp/360t7-OLD-uboot-fip.bin fip
mtd verify /tmp/360t7-OLD-uboot-fip.bin fip

# 3. 重启
reboot
```

> `fip` 在 OpenWrt 内核里默认只读（`flags=0x0`），必须先 `kmod-mtd-rw` + `i_want_a_brick=1`，否则 `mtd write` 直接失败。

### 进入 hanwckf U-Boot 网页

1. 断电。
2. 按住 RESET 不松。
3. 上电，约 8 秒后松开。
4. 电脑设为 `192.168.1.x`，浏览器打开 `http://192.168.1.1`。

上传并触发写入：

```sh
curl -F "firmware=@bleachwrt-mini-...-squashfs-sysupgrade.bin" http://192.168.1.1/upload
curl -s http://192.168.1.1/flashing.html >/dev/null   # 这一步才真正写 flash
```

等待 1～3 分钟，bleachwrt 启动。

## 7. 最终配置

```sh
# LAN
uci set network.lan.ipaddr='192.168.9.1'
uci set network.lan.netmask='255.255.255.0'
uci commit network

# WiFi（密码用你自己的）
uci set wireless.radio0.channel='1'
uci set wireless.radio0.htmode='HE20'
uci set wireless.radio0.txpower='27'
uci set wireless.radio1.channel='149'
uci set wireless.radio1.htmode='HE80'
uci set wireless.radio1.txpower='29'
```

完整脚本见 `scripts/setup-wifi.sh`。最终状态：

| 项目 | 值 |
|---|---|
| LAN | `192.168.9.1/24` |
| WAN | DHCP，`192.168.1.3` |
| 2.4G | ch1 / HE20 / 27 dBm |
| 5G | ch149 / HE80 / 29 dBm |
| 漫游 | 11r / 11k / 11v |
| 主机名 | `360t7` |

## 8. 六个坑

| # | 坑 | 现象 | 解法 |
|---|---|---|---|
| 1 | **U-Boot 布局不匹配** | 强刷后无限重启，ping 通但 22/80 全关，MAC 每轮变 | 换回 hanwckf 108M U-Boot，用网页刷 `sysupgrade.bin` |
| 2 | NetworkManager 抹掉手工地址 | `192.168.1.254` 几分钟后消失，设备永远不发 RRQ | 写进 `nmcli` 连接配置，或加守护脚本 |
| 3 | 防火墙吞 UDP/69 | 抓包有 RRQ，设备收不到回包 | `ufw allow ... port 69 proto udp` |
| 4 | TFTP 服务绑 `0.0.0.0` | 回包源地址是别的网卡，U-Boot 不认 | `TFTP_ADDRESS="192.168.1.254:69"` |
| 5 | 自制 TFTP 脚本 | RRQ 偏移解析错、线程不执行 | 直接用 `tftpd-hpa` |
| 6 | 固件下载被截断 | `sysupgrade` 报 `Image metadata not present` / `short read` | 核对总大小与 `sha256`，`curl -C -` 续传 |

附带一条：抓包过滤别写 `udp port 69`，服务端用临时端口回包，会看不到 DATA/ACK。用 `udp or arp`。

## 9. 回退与救砖

| 场景 | 做法 |
|---|---|
| 想回官方 | 写回官方 FIP，TFTP 拉 initramfs，刷官方 `sysupgrade.itb` |
| 想回旧 18.06 | 写回旧 FIP，旧 rootfs 未动，配置仍在 overlay |
| U-Boot 本身坏了 | `mtk_uartboot` + `mt7981-bl2-ram-ddr3-1866mhz-bga.bin` 从串口载入 |
| WiFi 校准丢了 | `mtd write 360t7-factory.bin Factory` |

**三条红线：**

1. 阶段之间不要断电。
2. 不要用旧 18.06 的 LuCI 刷 24.10 的 itb。
3. Factory 备份别跳过。

## 10. 命令速查

```sh
# 看分区
cat /proc/mtd

# 解锁并写 fip
insmod /lib/modules/$(uname -r)/mtd-rw.ko i_want_a_brick=1
mtd unlock fip
mtd write <fip> fip && mtd verify <fip> fip

# 校验固件
sha256sum bleachwrt-aria.bin
tar tf bleachwrt-aria.bin | head

# 看 U-Boot 恢复流量
sudo tcpdump -ni <网卡> 'udp or arp'
sudo journalctl -u tftpd-hpa -f | grep RRQ
```
