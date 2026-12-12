#!/usr/bin/env bash
set -euo pipefail

repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
output=$(realpath -m -- "${1:-$repo/dist}")
work=$(realpath -m -- "${R4S_BUILD_DIR:-${XDG_CACHE_HOME:-$HOME/.cache}/r4s-imagebuilder}")
export PATH="${R4S_HOST_TOOLS:+$R4S_HOST_TOOLS:}/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"

version=25.12.2
profile=friendlyarm_nanopi-r4s
target=rockchip-armv8
kernel_partsize=64
rootfs_partsize=1024
builder="immortalwrt-imagebuilder-$version-$target.Linux-x86_64"
archive="$builder.tar.zst"
checksum=089862cb214e3a738a67fa02156489f4a0f71ea20b79c332f7e63443498de471
download="https://downloads.immortalwrt.org/releases/$version/targets/rockchip/armv8"

if [[ $(uname -sm) != 'Linux x86_64' ]]; then
    echo 'Run this script on x86_64 Linux or WSL Ubuntu.' >&2
    exit 1
fi
case "$work" in
    *[[:space:]]*|/mnt/*) echo 'Use a Linux build directory without spaces (R4S_BUILD_DIR).' >&2; exit 1 ;;
esac

password_hash=${R4S_ROOT_PASSWORD_HASH:-}
unset R4S_ROOT_PASSWORD_HASH
local_password_file="$repo/config/r4s-root-password.hash"
if [[ -z $password_hash && -f $local_password_file ]]; then
    password_hash=$(<"$local_password_file")
    password_hash=${password_hash%$'\r'}
fi
if [[ -n $password_hash && ! $password_hash =~ ^\$(1|5|6)\$[^[:space:]:]+\$[./A-Za-z0-9]+$ ]]; then
    echo 'Provide a complete crypt(3) hash in R4S_ROOT_PASSWORD_HASH or config/r4s-root-password.hash.' >&2
    exit 1
fi

mkdir -p "$work" "$output"
exec 9>"$work/build.lock"
flock 9
stage=$(mktemp -d "$work/build.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT

if [[ ! -f $work/$archive ]]; then
    curl -fSL --retry 3 -o "$stage/$archive" "$download/$archive"
    printf '%s  %s\n' "$checksum" "$stage/$archive" | sha256sum -c -
    mv -- "$stage/$archive" "$work/$archive"
fi
printf '%s  %s\n' "$checksum" "$work/$archive" | sha256sum -c -
if [[ ! -d $work/$builder ]]; then
    tar --zstd -xf "$work/$archive" -C "$stage"
    mv -- "$stage/$builder" "$work/$builder"
fi

overlay="$stage/files"
install -Dm755 "$repo/scripts/r4s-firstboot.sh" "$overlay/etc/uci-defaults/zz-r4s-local"
install -Dm644 "$repo/data/wallpaper/1.png" "$overlay/www/luci-static/argon/background/1.png"
if [[ -n $password_hash ]]; then
    (umask 077; printf '%s\n' "$password_hash" > "$overlay/etc/r4s-root-password-hash")
fi
unset password_hash
bash "$repo/scripts/preset-terminal-tools.sh" "$overlay"
bash "$repo/scripts/preset-clash-core.sh" "$overlay"

mapfile -t packages < "$repo/config/r4s.packages"
mkdir -p "$stage/images" "$work/$builder/tmp"
cd "$work/$builder"
# ImageBuilder exposes ROOTFS_PARTSIZE but reads the boot partition size from .config.
if ! grep -Eq '^CONFIG_TARGET_KERNEL_PARTSIZE=[0-9]+$' .config; then
    echo 'ImageBuilder is missing CONFIG_TARGET_KERNEL_PARTSIZE.' >&2
    exit 1
fi
sed -i "s/^CONFIG_TARGET_KERNEL_PARTSIZE=.*/CONFIG_TARGET_KERNEL_PARTSIZE=$kernel_partsize/" .config
make image PROFILE="$profile" ROOTFS_PARTSIZE="$rootfs_partsize" PACKAGES="${packages[*]}" \
    FILES="$overlay" BIN_DIR="$stage/images"

rootfs=build_dir/target-aarch64_generic_musl/root-rockchip
cmp "$overlay/www/luci-static/argon/background/1.png" "$rootfs/www/luci-static/argon/background/1.png"
cmp "$overlay/etc/uci-defaults/zz-r4s-local" "$rootfs/etc/uci-defaults/zz-r4s-local"
cmp "$overlay/etc/openclash/core/clash_meta" "$rootfs/etc/openclash/core/clash_meta"
test -x "$rootfs/etc/openclash/core/clash_meta"
test -x "$rootfs/usr/bin/zsh"
test -f "$rootfs/root/.oh-my-zsh/themes/ys.zsh-theme"
if [[ -f $overlay/etc/r4s-root-password-hash ]]; then
    cmp -s "$overlay/etc/r4s-root-password-hash" "$rootfs/etc/r4s-root-password-hash"
else
    test ! -e "$rootfs/etc/r4s-root-password-hash"
fi

cd "$stage/images"
prefix="immortalwrt-$version-$target-$profile"
image="$prefix-squashfs-sysupgrade.img.gz"
manifest="$prefix.manifest"
cut -d' ' -f1 "$manifest" > "$stage/installed-packages"
for package in "${packages[@]}"; do
    if ! grep -Fxq "$package" "$stage/installed-packages"; then
        echo "Missing package in image manifest: $package" >&2
        exit 1
    fi
done
awk -v image="$image" '$NF == image || $NF == "*" image' sha256sums | sha256sum -c -
"$work/$builder/staging_dir/host/bin/fwtool" -i "$stage/metadata.json" "$image"
python3 - "$stage/metadata.json" "$profile" "$version" "$image" "$kernel_partsize" "$rootfs_partsize" <<'PY'
import gzip
import json
import struct
import sys

metadata_path, board, release, image_path, kernel_partsize, rootfs_partsize = sys.argv[1:]
with open(metadata_path) as metadata:
    version = json.load(metadata)["version"]
if (version["board"], version["version"]) != (board, release):
    sys.exit("Unexpected device or version in firmware metadata")

with gzip.open(image_path, "rb") as image:
    mbr = image.read(512)
if mbr[510:512] != b"\x55\xaa":
    sys.exit("Missing MBR signature in firmware image")
kernel_sectors = struct.unpack_from("<I", mbr, 458)[0]
rootfs_sectors = struct.unpack_from("<I", mbr, 474)[0]
if (kernel_sectors, rootfs_sectors) != (int(kernel_partsize) * 2048, int(rootfs_partsize) * 2048):
    sys.exit("Unexpected partition sizes in firmware image")
print(f"Verified boot partition ({kernel_partsize} MiB) and root partition ({rootfs_partsize} MiB)")
PY

sha256sum "$image" "$manifest" > SHA256SUMS
cp -- "$image" "$manifest" SHA256SUMS "$output/"
cd "$output"
sha256sum -c SHA256SUMS
printf 'Firmware and manifest: %s\n' "$output"
