module("luci.controller.backstageplanning", package.seeall)

function index()
    if luci.sys.call("[ -x /usr/bin/backstageplanning ]") ~= 0 then
        return
    end
    entry({"admin", "services", "backstageplanning"}, call("action_index"), _("后台规划"), 10)
end

function action_index()
    local uci = require("luci.model.uci").cursor()
    local http = require("luci.http")
    local sys = require("luci.sys")
    local template = require("luci.template")

    if http.formvalue("save") then
        local new_proto = http.formvalue("proto")
        
        if new_proto == "static" then
            -- 静态模式：写入所有配置
            uci:set("network", "lan", "proto", "static")
            uci:set("network", "lan", "ipaddr", http.formvalue("ip"))
            uci:set("network", "lan", "netmask", http.formvalue("mask"))
            uci:set("network", "lan", "gateway", http.formvalue("gw"))
            
            -- DNS 配置：直接设置为字符串
            local dns_str = http.formvalue("dns") or ""
            uci:delete("network", "lan", "dns")
            if dns_str ~= "" then
                uci:set("network", "lan", "dns", dns_str)
            end
            
            uci:set("network", "lan", "peerdns", "0")
            uci:set("network", "lan", "delegate", "0")
        else
            -- DHCP 模式：只保留 proto 和 device
            uci:set("network", "lan", "proto", "dhcp")
            uci:delete("network", "lan", "ipaddr")
            uci:delete("network", "lan", "netmask")
            uci:delete("network", "lan", "gateway")
            uci:delete("network", "lan", "dns")
            uci:delete("network", "lan", "peerdns")
            uci:delete("network", "lan", "delegate")
        end
        
        uci:commit("network")
        sys.exec("/etc/init.d/network restart >/dev/null 2>&1 &")
        
        http.prepare_content("text/html; charset=utf-8")
        http.write([[
        <!DOCTYPE html>
        <html><head><meta charset="utf-8"><title>网络重启中</title></head>
        <body><h2>配置已保存，网络正在重启...</h2>
        <p><a href="]] .. luci.dispatcher.build_url("admin/services/backstageplanning") .. [[">返回</a></p>
        </body></html>
        ]])
        return
    end

    -- 获取当前配置用于显示
    local proto = uci:get("network", "lan", "proto") or "dhcp"
    local ip = uci:get("network", "lan", "ipaddr") or ""
    local mask = uci:get("network", "lan", "netmask") or "255.255.255.0"
    local gw = uci:get("network", "lan", "gateway") or ""
    local dns = uci:get("network", "lan", "dns") or ""

    template.render("backstageplanning", {
        proto = proto,
        ip = ip,
        mask = mask,
        gw = gw,
        dns = dns
    })
end