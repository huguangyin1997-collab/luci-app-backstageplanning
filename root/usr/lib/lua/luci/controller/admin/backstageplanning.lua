module("luci.controller.admin.backstageplanning", package.seeall)

function index()
    -- 创建左侧菜单项，使用中文翻译
    local page = entry({"admin", "backstageplanning"}, 
                       template("admin_backstageplanning/index"), 
                       _("快捷工具"),  -- 会自动翻译为中文
                       45)
    
    page.dependent = false
    page.acl_depends = { "luci-admin-full" }
    
    -- API接口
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
    end
    
    luci.http.prepare_content("application/json")
    luci.http.write_json(result)
end

-- 动态获取LAN接口名称
function get_lan_iface()
    local cmd = 'grep -A5 "config interface \'lan\'" /etc/config/network | grep "option device" | awk \'{print $3}\' | tr -d "\'"\'"\''
    local iface = luci.sys.exec(cmd):gsub("%s+", "")
    if iface ~= "" and luci.sys.call("ip link show " .. iface .. " >/dev/null 2>&1") == 0 then
        return iface
    end
    iface = luci.sys.exec("ip route | grep default | awk '{print $5}' | head -1"):gsub("%s+", "")
    if iface ~= "" then
        return iface
    end
    return "eth0"
end

function change_ip()
    local ip = luci.http.formvalue("ip")
    local netmask = luci.http.formvalue("netmask")
    local gateway = luci.http.formvalue("gateway")
    local dns1 = luci.http.formvalue("dns1")
    local dns2 = luci.http.formvalue("dns2")
    
    if not ip or ip == "" then
        return { success = false, error = _("Password cannot be empty") }
    end
    
    if not ip:match("^(%d{1,3}%.){3}%d{1,3}$") then
        return { success = false, error = _("Invalid IP address format") }
    end
    
    luci.sys.exec("cp /etc/config/network /etc/config/network.bak")
    
    local network_config = "/etc/config/network"
    
    -- 修改IP
    luci.sys.exec(string.format([[
        sed -i "/option ipaddr/s/.*/option ipaddr '%s'/" %s
    ]], ip, network_config))
    
    -- 修改子网掩码
    if netmask and netmask ~= "" then
        luci.sys.exec(string.format([[
            sed -i "/option netmask/s/.*/option netmask '%s'/" %s
        ]], netmask, network_config))
    end
    
    -- 修改网关
    if gateway and gateway ~= "" then
        if tonumber(luci.sys.exec("grep -c 'option gateway' " .. network_config)) > 0 then
            luci.sys.exec(string.format([[
                sed -i "/option gateway/s/.*/option gateway '%s'/" %s
            ]], gateway, network_config))
        else
            luci.sys.exec(string.format([[
                sed -i "/option ipaddr '%s'/a\\\toption gateway '%s'" %s
            ]], ip, gateway, network_config))
        end
    end
    
    -- 修改DNS
    if dns1 and dns1 ~= "" then
        luci.sys.exec(string.format([[
            sed -i "/list dns/d" %s
        ]], network_config))
        
        luci.sys.exec(string.format([[
            sed -i "/option gateway/a\\\tlist dns '%s'" %s
        ]], dns1, network_config))
        
        if dns2 and dns2 ~= "" then
            luci.sys.exec(string.format([[
                sed -i "/list dns '%s'/a\\\tlist dns '%s'" %s
            ]], dns1, dns2, network_config))
        end
    end
    
    luci.sys.exec("/etc/init.d/network restart")
    
    return { success = true, message = _("IP configuration changed, please login again"), new_ip = ip }
end

function do_reboot()
    luci.sys.exec("(sleep 1; reboot) &")
    return { success = true, message = _("System is rebooting...") }
end

function do_shutdown()
    luci.sys.exec("(sleep 1; poweroff) &")
    return { success = true, message = _("System is shutting down...") }
end

function change_password()
    local username = luci.http.formvalue("username") or "root"
    local password = luci.http.formvalue("password")
    local confirm = luci.http.formvalue("confirm")
    
    if not password or password == "" then
        return { success = false, error = _("Password cannot be empty") }
    end
    
    if password ~= confirm then
        return { success = false, error = _("Passwords do not match") }
    end
    
    if #password < 5 then
        return { success = false, error = _("Password must be at least 5 characters") }
    end
    
    local cmd = string.format('echo "%s:%s" | chpasswd', username, password)
    local result = luci.sys.exec(cmd .. " 2>&1")
    
    if result and result ~= "" then
        return { success = false, error = "密码修改失败: " .. result }
    end
    
    return { success = true, message = _("Password changed successfully, please login again") }
end

function get_status()
    local iface = get_lan_iface()
    
    local current_ip = luci.sys.exec("ip -4 addr show " .. iface .. " 2>/dev/null | grep 'inet ' | awk '{print $2}' | cut -d/ -f1")
    current_ip = current_ip:gsub("%s+", "")
    
    local current_mask = luci.sys.exec("grep -A5 'config interface' /etc/config/network | grep 'option netmask' | awk '{print $3}' | tr -d \"'\"")
    current_mask = current_mask:gsub("%s+", "")
    
    local current_gateway = luci.sys.exec("ip route | grep default | awk '{print $3}'")
    current_gateway = current_gateway:gsub("%s+", "")
    
    local dns_list = {}
    local dns_lines = luci.sys.exec("grep 'list dns' /etc/config/network | awk '{print $3}' | tr -d \"'\"")
    for line in dns_lines:gmatch("[^\n]+") do
        if line ~= "" then
            table.insert(dns_list, line:gsub("%s+", ""))
        end
    end
    
    return {
        success = true,
        current_ip = current_ip,
        current_mask = current_mask,
        current_gateway = current_gateway,
        dns1 = dns_list[1] or "",
        dns2 = dns_list[2] or "",
        iface = iface
    }
end