#!/usr/bin/env bash
set -euo pipefail

overlay=${1:?Usage: preset-clash-core.sh OVERLAY_DIR}
upstream=https://github.com/MetaCubeX/mihomo/releases
release_url=$(curl -fsSL --retry 3 -o /dev/null -w '%{url_effective}' "$upstream/latest")
version=${release_url##*/}
if [[ $release_url != "$upstream/tag/$version" || ! $version =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    echo "Unexpected Mihomo stable release URL: $release_url" >&2
    exit 1
fi

asset="mihomo-linux-arm64-$version.gz"
checksum=$(curl -fsSL --retry 3 "$upstream/expanded_assets/$version" |
    awk -v label="Copy to clipboard digest for $asset" '
        index($0, "aria-label=\"" label "\"") && match($0, /value="sha256:[0-9a-f]+"/) {
            print substr($0, RSTART + 14, RLENGTH - 15)
        }
    ')
if [[ ! $checksum =~ ^[0-9a-f]{64}$ ]]; then
    echo "Could not find the SHA-256 digest for $asset." >&2
    exit 1
fi

temp=$(mktemp -d)
trap 'rm -rf -- "$temp"' EXIT
curl -fsSL --retry 3 -o "$temp/$asset" "$upstream/download/$version/$asset"
printf '%s  %s\n' "$checksum" "$temp/$asset" | sha256sum -c -
gzip -dc -- "$temp/$asset" > "$temp/clash_meta"
if [[ $(file -b "$temp/clash_meta") != *'ELF 64-bit LSB'*'ARM aarch64'* ]]; then
    echo "Unexpected executable format for $asset." >&2
    exit 1
fi
install -Dm755 "$temp/clash_meta" "$overlay/etc/openclash/core/clash_meta"
printf 'Preset OpenClash Meta core: Mihomo %s (linux-arm64)\n' "$version"
