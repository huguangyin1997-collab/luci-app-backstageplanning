#!/bin/sh

# ==========================================
# OpenWRT SSH快捷菜单
# SSH登录后输入 menu 即可打开
# ==========================================

# 检测系统语言
if [ -f /etc/openwrt_release ] && grep -q "zh-cn" /etc/openwrt_release 2>/dev/null; then
    LANG_CN=1
fi

# 动态获取LAN接口名称
get_lan_iface() {
    local iface=$(grep -A5 "config interface 'lan'" /etc/config/network | grep "option device" | awk '{print $3}' | tr -d "'")
    if [ -n "$iface" ] && ip link show "$iface" >/dev/null 2>&1; then
        echo "$iface"
        return
    fi
    iface=$(ip route | grep default | awk '{print $5}' | head -1)
    if [ -n "$iface" ]; then
        echo "$iface"
        return
    fi
    echo "eth0"
}

# 显示菜单（支持中英文）
show_menu() {
    clear
    echo "=========================================="
    if [ "$LANG_CN" = "1" ]; then
        echo "     OpenWRT 快捷管理菜单"
    else
        echo "     OpenWRT Quick Management Menu"
    fi
    echo "=========================================="
    if [ "$LANG_CN" = "1" ]; then
        echo " 1. 更改IP地址"
        echo " 2. 重启系统"
        echo " 3. 关机"
        echo " 4. 更改密码"
        echo " 5. 查看当前IP"
        echo " 0. 退出菜单"
    else
        echo " 1. Change IP Address"
        echo " 2. Reboot System"
        echo " 3. Shutdown"
        echo " 4. Change Password"
        echo " 5. Show Current IP"
        echo " 0. Exit Menu"
    fi
    echo "=========================================="
    if [ "$LANG_CN" = "1" ]; then
        echo -n "请选择: "
    else
        echo -n "Select: "
    fi
}

# 更改IP地址
change_ip() {
    LAN_IFACE=$(get_lan_iface)
    
    CURRENT_IP=$(grep -A5 "config interface 'lan'" /etc/config/network | grep "option ipaddr" | awk '{print $3}' | tr -d "'")
    CURRENT_NETMASK=$(grep -A5 "config interface 'lan'" /etc/config/network | grep "option netmask" | awk '{print $3}' | tr -d "'")
    CURRENT_GATEWAY=$(grep -A5 "config interface 'lan'" /etc/config/network | grep "option gateway" | awk '{print $3}' | tr -d "'")
    CURRENT_DNS1=$(grep "list dns" /etc/config/network | head -1 | awk '{print $3}' | tr -d "'")
    CURRENT_DNS2=$(grep "list dns" /etc/config/network | sed -n '2p' | awk '{print $3}' | tr -d "'")
    
    echo "=========================================="
    if [ "$LANG_CN" = "1" ]; then
        echo "修改IP地址"
    else
        echo "Change IP Address"
    fi
    echo "=========================================="
    
    if [ "$LANG_CN" = "1" ]; then
        echo "网络接口: $LAN_IFACE"
        echo "当前IP: ${CURRENT_IP:-未设置}"
        echo "当前掩码: ${CURRENT_NETMASK:-255.255.255.0}"
        echo "当前网关: ${CURRENT_GATEWAY:-未设置}"
        echo "当前DNS: ${CURRENT_DNS1:-未设置} ${CURRENT_DNS2:+ $CURRENT_DNS2}"
        echo ""
        echo -n "请输入新IP地址 [${CURRENT_IP:-172.16.1.233}]: "
    else
        echo "Network Interface: $LAN_IFACE"
        echo "Current IP: ${CURRENT_IP:-Not set}"
        echo "Current Netmask: ${CURRENT_NETMASK:-255.255.255.0}"
        echo "Current Gateway: ${CURRENT_GATEWAY:-Not set}"
        echo "Current DNS: ${CURRENT_DNS1:-Not set} ${CURRENT_DNS2:+ $CURRENT_DNS2}"
        echo ""
        echo -n "Enter new IP address [${CURRENT_IP:-172.16.1.233}]: "
    fi
    read new_ip
    new_ip=${new_ip:-${CURRENT_IP:-172.16.1.233}}
    
    if [ "$LANG_CN" = "1" ]; then
        echo -n "请输入子网掩码 [${CURRENT_NETMASK:-255.255.255.0}]: "
    else
        echo -n "Enter netmask [${CURRENT_NETMASK:-255.255.255.0}]: "
    fi
    read netmask
    netmask=${netmask:-${CURRENT_NETMASK:-255.255.255.0}}
    
    if [ "$LANG_CN" = "1" ]; then
        echo -n "请输入网关 [${CURRENT_GATEWAY:-172.16.1.254}]: "
    else
        echo -n "Enter gateway [${CURRENT_GATEWAY:-172.16.1.254}]: "
    fi
    read gateway
    gateway=${gateway:-$CURRENT_GATEWAY}
    
    if [ "$LANG_CN" = "1" ]; then
        echo -n "请输入首选DNS [${CURRENT_DNS1:-223.5.5.5}]: "
    else
        echo -n "Enter primary DNS [${CURRENT_DNS1:-223.5.5.5}]: "
    fi
    read dns1
    dns1=${dns1:-${CURRENT_DNS1:-223.5.5.5}}
    
    if [ "$LANG_CN" = "1" ]; then
        echo -n "请输入备用DNS [${CURRENT_DNS2:-223.6.6.6}]: "
    else
        echo -n "Enter secondary DNS [${CURRENT_DNS2:-223.6.6.6}]: "
    fi
    read dns2
    dns2=${dns2:-$CURRENT_DNS2}
    
    cp /etc/config/network /etc/config/network.bak
    
    sed -i "/option ipaddr/s/.*/option ipaddr '$new_ip'/" /etc/config/network
    sed -i "/option netmask/s/.*/option netmask '$netmask'/" /etc/config/network
    
    if [ -n "$gateway" ]; then
        if grep -q "option gateway" /etc/config/network; then
            sed -i "/option gateway/s/.*/option gateway '$gateway'/" /etc/config/network
        else
            sed -i "/option ipaddr '$new_ip'/a\\\toption gateway '$gateway'" /etc/config/network
        fi
    fi
    
    sed -i "/list dns/d" /etc/config/network
    sed -i "/option gateway/a\\\tlist dns '$dns1'" /etc/config/network
    if [ -n "$dns2" ]; then
        sed -i "/list dns '$dns1'/a\\\tlist dns '$dns2'" /etc/config/network
    fi
    
    echo ""
    if [ "$LANG_CN" = "1" ]; then
        echo "✓ IP已修改为 $new_ip"
        echo "✓ DNS已修改为 $dns1 ${dns2:+ $dns2}"
        echo ""
        echo -n "是否立即重启网络？(y/n): "
    else
        echo "✓ IP changed to $new_ip"
        echo "✓ DNS changed to $dns1 ${dns2:+ $dns2}"
        echo ""
        echo -n "Restart network now? (y/n): "
    fi
    read confirm
    if [ "$confirm" = "y" ] || [ "$confirm" = "Y" ]; then
        /etc/init.d/network restart
        if [ "$LANG_CN" = "1" ]; then
            echo "网络已重启"
        else
            echo "Network restarted"
        fi
    fi
    
    if [ "$LANG_CN" = "1" ]; then
        echo "按任意键继续..."
    else
        echo "Press any key to continue..."
    fi
    read -r
}

# 重启系统
reboot_system() {
    if [ "$LANG_CN" = "1" ]; then
        echo -n "确认重启系统？(y/n): "
    else
        echo -n "Confirm reboot? (y/n): "
    fi
    read confirm
    if [ "$confirm" = "y" ] || [ "$confirm" = "Y" ]; then
        if [ "$LANG_CN" = "1" ]; then
            echo "系统正在重启..."
        else
            echo "System is rebooting..."
        fi
        reboot
    fi
}

# 关机
shutdown_system() {
    if [ "$LANG_CN" = "1" ]; then
        echo -n "确认关机？(y/n): "
    else
        echo -n "Confirm shutdown? (y/n): "
    fi
    read confirm
    if [ "$confirm" = "y" ] || [ "$confirm" = "Y" ]; then
        if [ "$LANG_CN" = "1" ]; then
            echo "系统正在关机..."
        else
            echo "System is shutting down..."
        fi
        poweroff
    fi
}

# 更改密码
change_password() {
    if [ "$LANG_CN" = "1" ]; then
        echo "请输入新密码："
    else
        echo "Enter new password:"
    fi
    passwd
    if [ "$LANG_CN" = "1" ]; then
        echo "按任意键继续..."
    else
        echo "Press any key to continue..."
    fi
    read -r
}

# 查看IP
show_ip() {
    LAN_IFACE=$(get_lan_iface)
    echo "=========================================="
    if [ "$LANG_CN" = "1" ]; then
        echo "当前网络配置"
    else
        echo "Current Network Configuration"
    fi
    echo "=========================================="
    
    if [ "$LANG_CN" = "1" ]; then
        echo "网络接口: $LAN_IFACE"
    else
        echo "Network Interface: $LAN_IFACE"
    fi
    echo ""
    
    if [ "$LANG_CN" = "1" ]; then
        echo "IP地址:"
    else
        echo "IP Address:"
    fi
    ip -4 addr show $LAN_IFACE 2>/dev/null | grep "inet " | awk '{print $2}'
    echo ""
    
    if [ "$LANG_CN" = "1" ]; then
        echo "网关:"
    else
        echo "Gateway:"
    fi
    ip route | grep default
    echo ""
    
    if [ "$LANG_CN" = "1" ]; then
        echo "DNS:"
    else
        echo "DNS:"
    fi
    grep "list dns" /etc/config/network
    echo "=========================================="
    
    if [ "$LANG_CN" = "1" ]; then
        echo "按任意键继续..."
    else
        echo "Press any key to continue..."
    fi
    read -r
}

# 菜单主循环
menu_loop() {
    while true; do
        show_menu
        read choice
        case $choice in
            1) change_ip ;;
            2) reboot_system ;;
            3) shutdown_system ;;
            4) change_password ;;
            5) show_ip ;;
            0) 
                if [ "$LANG_CN" = "1" ]; then
                    echo "退出"
                else
                    echo "Exit"
                fi
                break
                ;;
            *) 
                if [ "$LANG_CN" = "1" ]; then
                    echo "无效选择"
                else
                    echo "Invalid choice"
                fi
                sleep 1
                ;;
        esac
    done
}

# SSH登录时自动显示提示
if [ -n "$SSH_CLIENT" ] || [ -n "$SSH_TTY" ]; then
    echo ""
    echo "=========================================="
    if [ "$LANG_CN" = "1" ]; then
        echo " 欢迎使用 OpenWRT 系统"
        echo " 输入 'menu' 打开快捷菜单"
    else
        echo " Welcome to OpenWRT System"
        echo " Type 'menu' to open quick menu"
    fi
    echo "=========================================="
    echo ""
    
    alias menu='menu_loop'
fi