# NanoPi R4S 旁路由固件

使用 ImmortalWrt 25.12.2 ImageBuilder 构建普通 NanoPi R4S 固件。启动分区为 64 MiB，根分区为 1 GiB。预装 PassWall、FRP、OpenClash、DDNS-Go 和 Tailscale。FRP 使用该版本的 ImmortalWrt 软件源。PassWall 和 OpenClash 默认关闭，OpenClash 的 Mihomo 核心在设备上配置。

LuCI 默认简体中文，使用 Argon 和仓库里的登录壁纸。SSH 登录使用 zsh，带原来的 Oh My Zsh 配置、`ys` 主题和三个扩展。R4S 管理地址为 `192.168.50.2/24`，网关和 DNS 为 `192.168.50.1`。主路由负责 DHCP 和 IPv6 RA。

## 本地构建

在 x86_64 Ubuntu 或 Windows 的 WSL Ubuntu 里，从本仓库目录运行：

```bash
sudo apt-get update
sudo apt-get install -y make curl zstd bzip2 unzip file
bash scripts/build-r4s.sh
```

默认输出到 `dist/`。也可以指定输出目录，例如 `bash scripts/build-r4s.sh /mnt/d/R4S/firmware`。产物包括 R4S 的 squashfs 镜像、软件包清单和 `SHA256SUMS`。Linux 构建目录默认位于 `~/.cache/r4s-imagebuilder/`，可以通过 `R4S_BUILD_DIR` 指定 Linux 文件系统上的其他目录。

如需在自用镜像里沿用原 root 密码，输入已有的完整密码哈希：

```bash
read -rsp '请输入 root 密码哈希：' root_hash
echo
R4S_ROOT_PASSWORD_HASH="$root_hash" bash scripts/build-r4s.sh /mnt/d/R4S/firmware-private
unset root_hash
```

密码哈希会进入镜像，自用产物请存放在本地。未提供哈希时，首次登录后设置密码。

## GitHub Actions

先在 GitHub 仓库的 **Settings → Secrets and variables → Actions** 添加仓库 Secret `R4S_ROOT_PASSWORD_HASH`，值为原 root 密码的完整哈希。随后在 **Actions → Build R4S** 点击 **Run workflow**。构建完成后从该次运行的 **Artifacts** 下载固件。缺少 Secret 时构建会报错。

Actions 产物包含预设密码的哈希。有仓库读取权限的 GitHub 用户可以下载 Artifact。

修改预装软件包请编辑 `config/r4s.packages`，修改旁路由地址请编辑 `scripts/r4s-firstboot.sh`。旧的 21.02 源码编译配置留在 `config/r4s.config` 供参考。
