# NanoPi R4S 旁路由固件

使用 ImmortalWrt 25.12.2 ImageBuilder 构建普通 NanoPi R4S 固件。启动分区为 64 MiB，根分区为 1 GiB。预装 PassWall、FRP、OpenClash、DDNS-Go 和 Tailscale。FRP 使用该版本的 ImmortalWrt 软件源。构建时下载并校验最新正式版的 ARM64 Mihomo，预装为 OpenClash 的 Meta 核心。PassWall 和 OpenClash 的开机自启沿用软件包默认设置。

LuCI 默认简体中文，使用 Argon 和仓库里的登录壁纸。SSH 登录使用 zsh，带原来的 Oh My Zsh 配置、`ys` 主题和三个扩展。R4S 管理地址为 `192.168.50.2/24`，网关和 DNS 为 `192.168.50.1`。主路由负责 DHCP 和 IPv6 RA。

## 本地构建

在 x86_64 Ubuntu 或 Windows 的 WSL Ubuntu 里，从本仓库目录运行：

```bash
sudo apt-get update
sudo apt-get install -y make curl zstd bzip2 unzip file
bash scripts/build-r4s.sh
```

默认输出到 `dist/`。也可以指定输出目录，例如 `bash scripts/build-r4s.sh /mnt/d/R4S/firmware`。产物包括 R4S 的 squashfs 镜像、软件包清单和 `SHA256SUMS`。Linux 构建目录默认位于 `~/.cache/r4s-imagebuilder/`，可以通过 `R4S_BUILD_DIR` 指定 Linux 文件系统上的其他目录。

构建优先使用非空的 `R4S_ROOT_PASSWORD_HASH` 环境变量，其次读取 `config/r4s-root-password.hash`。两处都未提供哈希时（例如清空或删除文件），固件不预设 root 密码。要在本地构建时临时指定密码哈希，可以这样运行：

```bash
read -rsp '请输入 root 密码哈希：' root_hash
echo
R4S_ROOT_PASSWORD_HASH="$root_hash" bash scripts/build-r4s.sh /mnt/d/R4S/firmware-private
unset root_hash
```

密码哈希会进入镜像，自用产物请存放在本地。

## GitHub Actions

在 **Actions → Build R4S** 点击 **Run workflow**，构建完成后从该次运行的 **Artifacts** 下载固件。可在 **Settings → Secrets and variables → Actions** 设置 `R4S_ROOT_PASSWORD_HASH`。未设置 Secret 时使用仓库中的 `config/r4s-root-password.hash`，文件缺失或为空时不预设 root 密码。

若配置了预设密码，Actions 产物会包含对应哈希。有仓库读取权限的 GitHub 用户可以下载 Artifact。

修改预装软件包请编辑 `config/r4s.packages`，修改旁路由地址请编辑 `scripts/r4s-firstboot.sh`。旧的 21.02 构建文件归档在 [`old/`](old/)，包括原来的 [R4S 编译配置](old/config/r4s.config)。

## 原版说明（ImmortalWrt 21.02，2022 年）

以下保留当时的源码编译流程和默认设置。

## 在线编译旁路由版！！！
>编译教程参考：https://github.com/P3TERX/Actions-OpenWrt

本固件基于immortalwrt-21.02编译，**仅自用！！！**

如有想借鉴编译的，请 fork 后自定义 [`old/scripts/diy-part2.sh`](old/scripts/diy-part2.sh) 中的 `side_ip` 和 `main_ip`，并且注释掉修改密码的那行。默认开启 IPV6 和 DHCP，如果旁路由不需要的话，可登录后台手动关闭！

**关闭DHCP**：
1. 网络->接口->编辑->DHCP服务器->常规设置：勾选忽略此接口。

**关闭IPV6**：
1. 网络->接口->编辑->DHCP服务器->IPv6设置：禁用RA服务、禁用DHCPv6服务、禁用NDP代理。
2. 网络->接口->编辑->高级设置：取消勾选委托IPv6前缀。

**默认插件**：可自行修改config插件定制增删
* luci-app-frpc
* luci-app-openclash
* luci-app-passwall

**旁路由使用方法**：
* 侵入式：旁路由开启DHCP，主路由默认网关和DNS改成旁路由IP。
* 非侵入式：旁路由关闭DHCP，设备改成静态IP,网关和DNS设置成旁路由IP.

**config文件生成备忘**：
1. 常用命令
```bash

# 拉取分支
git clone -b openwrt-21.02 --single-branch https://github.com/immortalwrt/immortalwrt
cd immortalwrt

# 更新下载安装订阅源包含的软件包
./scripts/feeds update -a
./scripts/feeds install -a 

# 定制组件
make menuconfig

# 若在调整OpenWrt系统组件的过程有多次保存操作，则建议先删除.config.old文件再继续操作
rm -f .config.old

# 根据编译环境生成默认配置
make defconfig

# 对比默认配置的差异部分生成配置文件（可以理解为增量）
./scripts/diffconfig.sh > seed.config

# 剔除#号开头的行
sed -i '/^#/d' seed.config

```
2. 配置config
```bash
# 选择编译平台
Target System (Rockchip)  --->
Subtarget (RK33xx boards (64 bit))  --->
Target Profile (FriendlyARM NanoPi R4S)  --->

# 自定义固件大小
(64) Kernel partition size (in MB) (NEW)
(1024) Root filesystem partition size (in MB) (NEW)

# 勾选zsh
Utilities --> Shells --> zsh

# 勾选ipv6
Extra packages ---> ipv6helper

# 勾选主题
LuCI ---> Themes ---> luci-theme-argon

# 勾选luci插件
LuCI ---> Applications ---> luci-app-argon-config
LuCI ---> Applications ---> luci-app-frpc
LuCI ---> Applications ---> luci-app-passwall
LuCI ---> Applications ---> luci-app-openclash
```
