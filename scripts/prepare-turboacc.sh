#!/usr/bin/env bash
# Reproduce the TurboACC setup of the original firmware, but with every
# third-party source pinned to a commit instead of "git clone HEAD".
#
#   * luci-app-turboacc  1.3   (chenmozhijin/turboacc @ 8aee0a36, 2024-08-17)
#   * nft-fullcone / kmod-nft-fullcone (chenmozhijin/turboacc "package" branch
#                                  @ 6571ca15, 2024-07-04)
#   * patched firewall4 2024-05-21-4c01d1eb, libnftnl 1.2.6, nftables 1.0.9
#   * kernel hack-5.15/952 (conntrack events), as required by nft-fullcone
#
# Usage: scripts/prepare-turboacc.sh [openwrt-dir]
set -euo pipefail

OWRT="${1:-openwrt}"
[ -d "$OWRT/package" ] || { echo "error: $OWRT does not look like an OpenWrt tree" >&2; exit 1; }

TURBO_PKG=6571ca15ce0947e44b9837f23531ac7f7306a1e0
TURBO_LUCI=8aee0a36932f8a8255d5413db29eab777eae4aba
FIREWALL4_DIR=firewall4-4c01d1ebf99e8ecfa69758a9b4f450ecef7b93cd
LIBNFTNL_DIR=libnftnl-1.2.6
NFTABLES_DIR=nftables-1.0.9

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

git init -q "$TMP/turboacc"
git -C "$TMP/turboacc" remote add origin https://github.com/chenmozhijin/turboacc.git
git -C "$TMP/turboacc" fetch -q --depth 1 origin "$TURBO_PKG"
git -C "$TMP/turboacc" fetch -q --depth 1 origin "$TURBO_LUCI"

# --- package branch snapshot (patched netfilter stack + nft-fullcone + hack patches)
git -C "$TMP/turboacc" checkout -q "$TURBO_PKG"

mkdir -p "$OWRT/package/turboacc"
cp -r "$TMP/turboacc/nft-fullcone" "$OWRT/package/turboacc/nft-fullcone"

rm -rf "$OWRT/package/network/config/firewall4" \
       "$OWRT/package/libs/libnftnl" \
       "$OWRT/package/network/utils/nftables"
cp -r "$TMP/turboacc/$FIREWALL4_DIR/firewall4" "$OWRT/package/network/config/firewall4"
cp -r "$TMP/turboacc/$LIBNFTNL_DIR/libnftnl"    "$OWRT/package/libs/libnftnl"
cp -r "$TMP/turboacc/$NFTABLES_DIR/nftables"    "$OWRT/package/network/utils/nftables"

cp -f "$TMP/turboacc/hack-5.15/952-add-net-conntrack-events-support-multiple-registrant.patch" \
      "$OWRT/target/linux/generic/hack-5.15/952-add-net-conntrack-events-support-multiple-registrant.patch"
if ! grep -q "CONFIG_NF_CONNTRACK_CHAIN_EVENTS" "$OWRT/target/linux/generic/config-5.15"; then
	echo "# CONFIG_NF_CONNTRACK_CHAIN_EVENTS is not set" >> "$OWRT/target/linux/generic/config-5.15"
fi

# --- luci branch snapshot (luci-app-turboacc 1.3)
git -C "$TMP/turboacc" checkout -q "$TURBO_LUCI"
cp -r "$TMP/turboacc/luci-app-turboacc" "$OWRT/package/turboacc/luci-app-turboacc"

echo "TurboACC prepared:"
echo "  package/turboacc/luci-app-turboacc (v1.3)"
echo "  package/turboacc/nft-fullcone (kmod-nft-fullcone)"
echo "  package/network/config/firewall4 ($FIREWALL4_DIR)"
echo "  package/libs/libnftnl ($LIBNFTNL_DIR)"
echo "  package/network/utils/nftables ($NFTABLES_DIR)"
echo "  target/linux/generic/hack-5.15/952-*.patch"
