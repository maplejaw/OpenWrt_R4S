#!/bin/sh
set -eu

uci -q delete network.lan.ipaddr || true
uci -q delete network.lan.netmask || true
uci -q delete network.lan.dns || true
uci batch <<'UCI'
set network.lan.proto='static'
add_list network.lan.ipaddr='192.168.50.2/24'
set network.lan.gateway='192.168.50.1'
add_list network.lan.dns='192.168.50.1'
set dhcp.lan.ignore='1'
set dhcp.lan.ra='disabled'
set dhcp.lan.dhcpv6='disabled'
set dhcp.lan.ndp='disabled'
set luci.main.lang='zh_cn'
set luci.main.mediaurlbase='/luci-static/argon'
set argon.@global[0].online_wallpaper='none'
commit network
commit dhcp
commit luci
commit argon
UCI

test -x /usr/bin/zsh
grep -qxF /usr/bin/zsh /etc/shells 2>/dev/null ||
    printf '%s\n' /usr/bin/zsh >> /etc/shells
sed -i '/^root:/s|:[^:]*$|:/usr/bin/zsh|' /etc/passwd

password_file=/etc/r4s-root-password-hash
if [ -f "$password_file" ]; then
    shadow_temp=$(mktemp /etc/.shadow-r4s.XXXXXX)
    trap 'rm -f "$shadow_temp"' EXIT
    awk -F: -v OFS=: '
        NR == FNR { hash = $0; next }
        $1 == "root" { $2 = hash; found = 1 }
        { print }
        END { if (!found) exit 1 }
    ' "$password_file" /etc/shadow > "$shadow_temp"
    chmod 600 "$shadow_temp"
    mv "$shadow_temp" /etc/shadow
    rm -f "$password_file"
fi
