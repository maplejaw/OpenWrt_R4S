#!/usr/bin/env bash
set -euo pipefail

repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
overlay=${1:?Usage: preset-terminal-tools.sh OVERLAY_DIR}
root="$overlay/root"
omz="$root/.oh-my-zsh"
plugins="$omz/custom/plugins"

unpack() {
    local project=$1 destination=$2
    mkdir -p "$destination"
    curl -fsSL --retry 3 "https://codeload.github.com/$project/tar.gz/HEAD" |
        tar -xz --strip-components=1 --no-same-owner -C "$destination"
}

unpack ohmyzsh/ohmyzsh "$omz"
unpack zsh-users/zsh-autosuggestions "$plugins/zsh-autosuggestions"
unpack zsh-users/zsh-syntax-highlighting "$plugins/zsh-syntax-highlighting"
unpack zsh-users/zsh-completions "$plugins/zsh-completions"

sed 's/\r$//' "$repo/data/zsh/.zshrc" > "$root/.zshrc"
