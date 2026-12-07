#!/usr/bin/env bash
set -euo pipefail

repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
overlay=${1:?Usage: preset-terminal-tools.sh OVERLAY_DIR}
root="$overlay/root"
omz="$root/.oh-my-zsh"
plugins="$omz/custom/plugins"

unpack() {
    local project=$1 commit=$2 destination=$3
    mkdir -p "$destination"
    curl -fsSL --retry 3 "https://codeload.github.com/$project/tar.gz/$commit" |
        tar -xz --strip-components=1 --no-same-owner -C "$destination"
}

unpack ohmyzsh/ohmyzsh 2dee1cb94f5221de0bc13f4f3fa3680d58207f9e "$omz"
unpack zsh-users/zsh-autosuggestions 85919cd1ffa7d2d5412f6d3fe437ebdbeeec4fc5 "$plugins/zsh-autosuggestions"
unpack zsh-users/zsh-syntax-highlighting e6683f20e5c38d3e5447f45845d04ddda75d0f23 "$plugins/zsh-syntax-highlighting"
unpack zsh-users/zsh-completions b5956035a7307e7e0a87a2f2937ad9c715cca72e "$plugins/zsh-completions"

sed 's/\r$//' "$repo/data/zsh/.zshrc" > "$root/.zshrc"
