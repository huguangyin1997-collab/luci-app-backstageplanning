module("luci.controller.admin.backstageplanning", package.seeall)

function index()
    local page = entry({"admin", "backstageplanning"}, 
                       template("admin_backstageplanning/index"), 
                       _("后台规划"), 80)
    page.dependent = false
    page.acl_depends = { "luci-admin-full" }
    
    entry({"admin", "backstageplanning", "api"}, 
          call("action_api"), nil)
end

function action_api()
    local action = luci.http.formvalue("action")
    local result = {}
    
    if action == "change_ip" then
        result = change_ip()
    elseif action == "reboot" then
        result = do_reboot()
    elseif action == "shutdown" then
        result = do_shutdown()
    elseif action == "change_password" then
        result = change_password()
    elseif action == "get_status" then
        result = get_status()
    elseif action == "change_dns" then
        result = change_dns()
    end
    
    luci.http.prepare_content("application/json")
    luci.http.write_json(result)
end

function change_ip()
    local ip = luci.http.formvalue("ip")
    local netmask = luci.http.formvalue("netmask")
    local gateway = luci.http.formvalue("gateway")
    local dns1 = luci.http.formvalue("dns1")
    local dns2 = luci.http.formvalue("dns2")
    local dns3 = luci.http.formvalue("dns3")
    
    if not ip or ip == "" then
        return { success = false, error = "IP地址不能为空" }
    end
    
    if not ip:match("^(%d{1,3}%.){3}%d{1,3}$") then
        return { success = false, error = "IP地址格式错误" }
    end
    
    luci.sys.exec("cp /etc/config/network /etc/config/network.bak")
    
    local network_config = "/etc/config/network"
    
    local cmd = string.format([[
        sed -i "/config interface 'lan'/,/option ipaddr/ s/option ipaddr '.*'/option ipaddr '%s'/" %s
    ]], ip, network_config)
    luci.sys.exec(cmd)
    
    if netmask and netmask ~= "" then
        cmd = string.format([[
            sed -i "/config interface 'lan'/,/option netmask/ s/option netmask '.*'/option netmask '%s'/" %s
        ]], netmask, network_config)
        luci.sys.exec(cmd)
    end
    
    if gateway and gateway ~= "" then
        local has_gateway = luci.sys.exec(string.format("grep -c 'option gateway' %s", network_config))
        if tonumber(has_gateway) > 0 then
            cmd = string.format([[
                sed -i "/config interface 'lan'/,/option gateway/ s/option gateway '.*'/option gateway '%s'/" %s
            ]], gateway, network_config)
        else
            cmd = string.format([[
                sed -i "/option ipaddr '%s'/a\\\toption gateway '%s'" %s
            ]], ip, gateway, network_config)
        end
        luci.sys.exec(cmd)
    end
    
    if dns1 and dns1 ~= "" then
        luci.sys.exec(string.format([[
            sed -i "/config interface 'lan'/,/list dns/ d" %s
        ]], network_config))
        
        luci.sys.exec(string.format([[
            sed -i "/option gateway/a\\\tlist dns '%s'" %s
        ]], dns1, network_config))
        
        if dns2 and dns2 ~= "" then
            luci.sys.exec(string.format([[
                sed -i "/list dns '%s'/a\\\tlist dns '%s'" %s
            ]], dns1, dns2, network_config))
        end
        
        if dns3 and dns3 ~= "" then
            luci.sys.exec(string.format([[
                sed -i "/list dns '%s'/a\\\tlist dns '%s'" %s
            ]], dns2 or dns1, dns3, network_config))
        end
    end
    
    luci.sys.exec("/etc/init.d/network restart")
    
    return { success = true, message = "静态IP配置已更改，请重新登录", new_ip = ip }
end

function change_dns()
    local dns1 = luci.http.formvalue("dns1")
    local dns2 = luci.http.formvalue("dns2")
    local dns3 = luci.http.formvalue("dns3")
    
    if not dns1 or dns1 == "" then
        return { success = false, error = "至少需要一个DNS服务器" }
    end
    
    local network_config = "/etc/config/network"
    
    luci.sys.exec(string.format([[
        sed -i "/config interface 'lan'/,/list dns/ d" %s
    ]], network_config))
    
    local gateway_line = luci.sys.exec(string.format([[
        grep -n "option gateway" %s | head -1 | cut -d: -f1
    ]], network_config))
    gateway_line = gateway_line:gsub("%s+", "")
    
    if gateway_line and gateway_line ~= "" then
        luci.sys.exec(string.format([[
            sed -i "%s a\\\tlist dns '%s'" %s
        ]], gateway_line, dns1, network_config))
    else
        local ipaddr_line = luci.sys.exec(string.format([[
            grep -n "option ipaddr" %s | head -1 | cut -d: -f1
        ]], network_config))
        ipaddr_line = ipaddr_line:gsub("%s+", "")
        luci.sys.exec(string.format([[
            sed -i "%s a\\\tlist dns '%s'" %s
        ]], ipaddr_line, dns1, network_config))
    end
    
    if dns2 and dns2 ~= "" then
        luci.sys.exec(string.format([[
            sed -i "/list dns '%s'/a\\\tlist dns '%s'" %s
        ]], dns1, dns2, network_config))
    end
    
    if dns3 and dns3 ~= "" then
        local last_dns = dns2 or dns1
        luci.sys.exec(string.format([[
            sed -i "/list dns '%s'/a\\\tlist dns '%s'" %s
        ]], last_dns, dns3, network_config))
    end
    
    luci.sys.exec("/etc/init.d/network restart")
    
    return { success = true, message = "DNS已修改成功" }
end

-- 立即重启 - 使用reboot命令
function do_reboot()
    luci.sys.exec("(sleep 1; reboot) &")
    return { success = true, message = "系统正在重启..." }
end

-- 立即关机 - 使用poweroff命令
function do_shutdown()
    luci.sys.exec("(sleep 1; poweroff) &")
    return { success = true, message = "系统正在关机..." }
end

function change_password()
    local username = luci.http.formvalue("username") or "root"
    local password = luci.http.formvalue("password")
    local confirm = luci.http.formvalue("confirm")
    
    if not password or password == "" then
        return { success = false, error = "密码不能为空" }
    end
    
    if password ~= confirm then
        return { success = false, error = "两次输入的密码不一致" }
    end
    
    if #password < 5 then
        return { success = false, error = "密码长度至少5位" }
    end
    
    local cmd = string.format('echo "%s:%s" | chpasswd', username, password)
    local result = luci.sys.exec(cmd .. " 2>&1")
    
    if result and result ~= "" then
        return { success = false, error = "密码修改失败: " .. result }
    end
    
    return { success = true, message = "密码修改成功，请重新登录" }
end

function get_status()
    local network_config = "/etc/config/network"
    
    local current_ip = luci.sys.exec("ifconfig br-lan 2>/dev/null | grep 'inet addr' | awk '{print $2}' | cut -d: -f2")
    if current_ip == "" then
        current_ip = luci.sys.exec("ip addr show br-lan 2>/dev/null | grep 'inet ' | awk '{print $2}' | cut -d/ -f1")
    end
    current_ip = current_ip:gsub("%s+", "")
    
    local current_mask = luci.sys.exec("ifconfig br-lan 2>/dev/null | grep 'inet addr' | awk '{print $4}' | cut -d: -f2")
    if current_mask == "" then
        current_mask = luci.sys.exec("ip addr show br-lan 2>/dev/null | grep 'inet ' | awk '{print $2}' | cut -d/ -f2")
        if current_mask == "24" then current_mask = "255.255.255.0"
        elseif current_mask == "16" then current_mask = "255.255.0.0"
        elseif current_mask == "8" then current_mask = "255.0.0.0"
        end
    end
    current_mask = current_mask:gsub("%s+", "")
    
    local current_gateway = luci.sys.exec("ip route | grep default | awk '{print $3}'")
    current_gateway = current_gateway:gsub("%s+", "")
    
    local dns_list = {}
    local dns_lines = luci.sys.exec(string.format([[
        sed -n "/config interface 'lan'/,/^config/ p" %s | grep "list dns" | awk '{print $3}' | tr -d "'"
    ]], network_config))
    
    for line in dns_lines:gmatch("[^\n]+") do
        if line ~= "" then
            table.insert(dns_list, line:gsub("%s+", ""))
        end
    end
    
    local hostname = luci.sys.exec("cat /proc/sys/kernel/hostname")
    hostname = hostname:gsub("%s+", "")
    
    local device = luci.sys.exec("grep -A1 'config interface' /etc/config/network | grep 'option device' | head -1 | awk '{print $3}' | tr -d \"'\"")
    device = device:gsub("%s+", "")
    
    return {
        success = true,
        current_ip = current_ip,
        current_mask = current_mask,
        current_gateway = current_gateway,
        dns1 = dns_list[1] or "",
        dns2 = dns_list[2] or "",
        dns3 = dns_list[3] or "",
        hostname = hostname,
        device = device
    }
end