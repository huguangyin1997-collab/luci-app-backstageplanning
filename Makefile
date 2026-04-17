include $(TOPDIR)/rules.mk

PKG_NAME:=luci-app-backstageplanning
PKG_VERSION:=1.0
PKG_RELEASE:=28

include $(INCLUDE_DIR)/package.mk

define Package/luci-app-backstageplanning
  SECTION:=luci
  CATEGORY:=LuCI
  SUBMENU:=3. Applications
  TITLE:=Backstage Planning - LAN Settings
  PKGARCH:=all
  DEPENDS:=+luci-base
endef

define Package/luci-app-backstageplanning/description
	LuCI support for LAN port settings management with Miku theme
endef

define Build/Prepare
	mkdir -p $(PKG_BUILD_DIR)
	$(CP) ./luasrc $(PKG_BUILD_DIR)/
	$(CP) ./root $(PKG_BUILD_DIR)/
endef

define Build/Configure
endef

define Build/Compile
endef

define Package/luci-app-backstageplanning/install
	$(INSTALL_DIR) $(1)/usr/lib/lua/luci/controller
	$(INSTALL_DATA) $(PKG_BUILD_DIR)/luasrc/controller/* $(1)/usr/lib/lua/luci/controller/
	
	$(INSTALL_DIR) $(1)/usr/lib/lua/luci/view
	$(INSTALL_DATA) $(PKG_BUILD_DIR)/luasrc/view/* $(1)/usr/lib/lua/luci/view/
	
	$(INSTALL_DIR) $(1)/usr/bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/root/usr/bin/backstageplanning $(1)/usr/bin/
endef

define Package/luci-app-backstageplanning/postinst
#!/bin/sh
if [ -z "$$IPKG_INSTROOT" ]; then
    sed -i '/# BEGIN_BACKSTAGEPLANNING/,/# END_BACKSTAGEPLANNING/d' /etc/profile
    cat >> /etc/profile <<-EOF
	
	# BEGIN_BACKSTAGEPLANNING
	if [ -t 0 ] && [ -z "\$$BACKSTAGE_ACTIVE" ] && [ -x /usr/bin/backstageplanning ]; then
	    export BACKSTAGE_ACTIVE=1
	    /usr/bin/backstageplanning
	    unset BACKSTAGE_ACTIVE
	fi
	# END_BACKSTAGEPLANNING
	EOF
fi
exit 0
endef

define Package/luci-app-backstageplanning/prerm
#!/bin/sh
if [ -z "$$IPKG_INSTROOT" ]; then
    sed -i '/# BEGIN_BACKSTAGEPLANNING/,/# END_BACKSTAGEPLANNING/d' /etc/profile
fi
exit 0
endef

$(eval $(call BuildPackage,luci-app-backstageplanning))