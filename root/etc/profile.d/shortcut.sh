#!/bin/sh

# SSH快捷菜单 - 使用标准OpenWRT命令

show_menu() {
    clear
    echo "=========================================="
    echo "     OpenWRT 快捷管理菜单"
    echo "=========================================="
    echo "1. 更改IP地址"
    echo "2. 立即重启系统 (reboot)"
    echo "3. 立即关机 (poweroff)"
    echo "4. 更改密码"
    echo "5. 查看当前IP"
    echo "6. 重启网络"
    echo "7. 查看系统状态"
    echo "8. 修改DNS"
    echo "0. 退出菜单"
    echo "=========================================="
    echo -n "请选择: "
}

change_ip() {
    echo "当前IP信息："
    ifconfig br-lan | grep "inet addr"
    echo ""
    echo -n "请输入新IP地址 [172.16.1.233]: "
    read new_ip
    new_ip=${new_ip:-172.16.1.233}
    
    echo -n "请输入子网掩码 [255.255.255.0]: "
    read netmask
    netmask=${netmask:-255.255.255.0}
    
    echo -n "请输入网关 [172.16.1.254]: "
    read gateway
    
    # 备份配置
    cp /etc/config/network /etc/config/network.bak
    
    # 修改IP
    sed -i "/option ipaddr/s/.*/option ipaddr '$new_ip'/" /etc/config/network
    sed -i "/option netmask/s/.*/option netmask '$netmask'/" /etc/config/network
    
    if [ -n "$gateway" ]; then
        sed -i "/option gateway/s/.*/option gateway '$gateway'/" /etc/config/network
    fi
    
    echo "IP已修改为 $new_ip"
    echo -n "是否立即重启网络？(y/n): "
    read confirm
    if [ "$confirm" = "y" ] || [ "$confirm" = "Y" ]; then
        /etc/init.d/network restart
        echo "网络已重启"
    fi
    echo "按任意键继续..."
    read -r
}

change_dns() {
    echo "当前DNS配置："
    grep "list dns" /etc/config/network
    echo ""
    echo -n "请输入首选DNS [223.5.5.5]: "
    read dns1
    dns1=${dns1:-223.5.5.5}
    
    echo -n "请输入备用DNS [223.6.6.6]: "
    read dns2
    
    echo -n "请输入第三DNS [119.29.29.29]: "
    read dns3
    
    # 删除所有现有DNS
    sed -i "/list dns/d" /etc/config/network
    
    # 添加新DNS
    sed -i "/option gateway/a\\\tlist dns '$dns1'" /etc/config/network
    if [ -n "$dns2" ]; then
        sed -i "/list dns '$dns1'/a\\\tlist dns '$dns2'" /etc/config/network
    fi
    if [ -n "$dns3" ]; then
        sed -i "/list dns '$dns2'/a\\\tlist dns '$dns3'" /etc/config/network
    fi
    
    /etc/init.d/network restart
    echo "DNS已修改并重启网络"
    echo "按任意键继续..."
    read -r
}

reboot_system() {
    echo "确认立即重启系统？(y/n): "
    read confirm
    if [ "$confirm" = "y" ] || [ "$confirm" = "Y" ]; then
        echo "系统正在重启..."
        reboot
    fi
}

shutdown_system() {
    echo "确认立即关机？(y/n): "
    read confirm
    if [ "$confirm" = "y" ] || [ "$confirm" = "Y" ]; then
        echo "系统正在关机..."
        poweroff
    fi
}

change_password() {
    passwd
    echo "按任意键继续..."
    read -r
}

show_ip() {
    echo "=========================================="
    echo "当前网络配置："
    echo "=========================================="
    ifconfig br-lan | grep "inet addr"
    echo ""
    echo "网关："
    ip route | grep default
    echo ""
    echo "DNS："
    grep "list dns" /etc/config/network
    echo "=========================================="
    echo "按任意键继续..."
    read -r
}

restart_network() {
    /etc/init.d/network restart
    echo "网络已重启"
    sleep 2
}

show_status() {
    echo "=========================================="
    echo "系统状态"
    echo "=========================================="
    echo "系统负载："
    uptime
    echo ""
    echo "内存使用："
    free -h
    echo ""
    echo "磁盘使用："
    df -h /overlay
    echo "=========================================="
    echo "按任意键继续..."
    read -r
}

while true; do
    show_menu
    read choice
    case $choice in
        1) change_ip ;;
        2) reboot_system ;;
        3) shutdown_system ;;
        4) change_password ;;
        5) show_ip ;;
        6) restart_network ;;
        7) show_status ;;
        8) change_dns ;;
        0) echo "退出"; break ;;
        *) echo "无效选择"; sleep 1 ;;
    esac
done