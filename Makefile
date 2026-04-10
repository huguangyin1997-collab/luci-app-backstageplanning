include $(TOPDIR)/rules.mk

LUCI_TITLE:=LuCI Support for Backstage Planning
LUCI_DEPENDS:=+luci-mod-admin-full
LUCI_PKGARCH:=all

PKG_NAME:=luci-app-backstageplanning
PKG_VERSION:=1.0
PKG_RELEASE:=1

include $(TOPDIR)/feeds/luci/luci.mk

# call BuildPackage - OpenWrt buildroot signature