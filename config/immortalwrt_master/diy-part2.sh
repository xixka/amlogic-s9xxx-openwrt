#!/bin/bash
#========================================================================================================================
# https://github.com/ophub/amlogic-s9xxx-openwrt
# Description: Automatically Build OpenWrt
# Function: DIY script (After updating feeds — modify the default IP, hostname, theme, add/remove packages, etc.)
# Source code repository: https://github.com/immortalwrt/immortalwrt / Branch: master
#========================================================================================================================

# ------------------------------- Main source configuration -------------------------------
#
# Set the default LAN IP address
default_ip="192.168.1.1"
ip_regex="^((25[0-5]|2[0-4][0-9]|[01]?[0-9][0-9]?)\.){3}(25[0-5]|2[0-4][0-9]|[01]?[0-9][0-9]?)$"
# Override default IP if a valid custom IP is provided as the first argument
[[ -n "${1}" && "${1}" != "${default_ip}" && "${1}" =~ ${ip_regex} ]] && {
    echo "Modify default IP address to: ${1}"
    sed -i "/lan) ipad=\${ipaddr:-/s/\${ipaddr:-\"[^\"]*\"}/\${ipaddr:-\"${1}\"}/" package/base-files/*/bin/config_generate
}

# Set the default password for the 'root' user (change empty password to 'password')
sed -i 's/root:::0:99999:7:::/root:$1$V4UetPzk$CYXluq4wUazHjmCDBCqXF.::0:99999:7:::/g' package/base-files/files/etc/shadow

# Append source repository information to etc/openwrt_release
sed -i "s|DISTRIB_REVISION='.*'|DISTRIB_REVISION='R$(date +%Y.%m.%d)'|g" package/base-files/files/etc/openwrt_release
echo "DISTRIB_SOURCEREPO='github.com/immortalwrt/immortalwrt'" >>package/base-files/files/etc/openwrt_release
echo "DISTRIB_SOURCECODE='immortalwrt'" >>package/base-files/files/etc/openwrt_release
echo "DISTRIB_SOURCEBRANCH='master'" >>package/base-files/files/etc/openwrt_release

# Configure ccache for build acceleration
# Remove existing ccache settings
sed -i '/CONFIG_DEVEL/d' .config
sed -i '/CONFIG_CCACHE/d' .config
# Apply new ccache configuration
if [[ "${2}" == "true" ]]; then
    echo "CONFIG_DEVEL=y" >>.config
    echo "CONFIG_CCACHE=y" >>.config
    echo 'CONFIG_CCACHE_DIR="$(TOPDIR)/.ccache"' >>.config
else
    echo '# CONFIG_DEVEL is not set' >>.config
    echo "# CONFIG_CCACHE is not set" >>.config
    echo 'CONFIG_CCACHE_DIR=""' >>.config
fi
#
# ------------------------------- Main source configuration ends -------------------------------

# ------------------------------- Additional customizations -------------------------------
#
# Disable USB scatter-gather for the mt76-usb driver (module parameter of usb.c:
# mt76u_check_sg()). Prevents mt76x2u firmware hangs (mt76x02u_mcu_wait_resp
# failed with -110) under high traffic on Amlogic N1. The files/ overlay is
# copied into the final rootfs and overwrites the file shipped by kmod-mt76-usb.
rm -rf files/etc/modules.d/mt76-usb
mkdir -p files/etc/modules.d
echo "mt76-usb disable_usb_sg=1" >files/etc/modules.d/mt76-usb

# Enlarge the kernel UDP receive buffers (default net.core.rmem_default is 212992
# bytes). DNS queries from LAN clients arrive in bursts (dozens of apps at PC boot)
# and every received skb is charged its full truesize, so the dnsmasq/smartdns
# sockets overflow and the kernel drops queries (Udp RcvbufErrors). Applied by
# /etc/init.d/sysctl (START=11) before dnsmasq/smartdns create their sockets.
# Use files/etc/sysctl.d/ instead of files/etc/sysctl.conf: sysctl.conf is kept
# across sysupgrade and the preserved copy would override this, sysctl.d is not.
mkdir -p files/etc/sysctl.d
cat >files/etc/sysctl.d/99-dns-rcvbuf.conf <<EOF
net.core.rmem_default=4194304
net.core.rmem_max=4194304
net.core.netdev_max_backlog=2000
EOF
#
# Add luci-app-amlogic
rm -rf package/luci-app-amlogic
git clone -b main https://github.com/ophub/luci-app-amlogic.git package/luci-app-amlogic
#
# Apply patches
# git apply ../config/patches/{0001*,0002*}.patch --directory=feeds/luci
#
# ------------------------------- Additional customizations ends -------------------------------
