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
            uci:set("network", "lan", "proto", "static")
            uci:set("network", "lan", "ipaddr", http.formvalue("ip"))
            uci:set("network", "lan", "netmask", http.formvalue("mask"))
            uci:set("network", "lan", "gateway", http.formvalue("gw"))
            uci:set("network", "lan", "broadcast", http.formvalue("bcast"))
            
            local dns_str = http.formvalue("dns") or ""
            uci:delete("network", "lan", "dns")
            if dns_str ~= "" then
                for dns in string.gmatch(dns_str, "[^%s]+") do
                    uci:add_list("network", "lan", "dns", dns)
                end
            end
            uci:set("network", "lan", "peerdns", "0")
            uci:set("network", "lan", "delegate", "0")
        else
            uci:set("network", "lan", "proto", "dhcp")
            uci:delete("network", "lan", "ipaddr")
            uci:delete("network", "lan", "netmask")
            uci:delete("network", "lan", "gateway")
            uci:delete("network", "lan", "broadcast")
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

    -- 执行 shell 脚本获取所有数据
    local shell_script = [[
STATUS=$(ubus call network.interface.lan status 2>/dev/null)
IP=$(echo "$STATUS" | jsonfilter -e "@[\"ipv4-address\"][0].address")
GW=$(echo "$STATUS" | jsonfilter -e "@.route" | grep -oE "\"nexthop\": \"[0-9.]+\"" | head -n 1 | cut -d\" -f4)

# 子网掩码转换
MASK_BITS=$(echo "$STATUS" | jsonfilter -e "@[\"ipv4-address\"][0].mask")
case "$MASK_BITS" in
    8)  MASK="255.0.0.0" ;;
    16) MASK="255.255.0.0" ;;
    24) MASK="255.255.255.0" ;;
    32) MASK="255.255.255.255" ;;
    *)  MASK="255.255.255.0" ;;
esac

DNS_A=$(echo "$STATUS" | jsonfilter -e "@[\"dns-server\"]" | tr -d "[],\"")
DNS_I=$(echo "$STATUS" | jsonfilter -e "@.inactive[\"dns-server\"]" | tr -d "[],\"")
DNS_ALL=$(echo "$DNS_A $DNS_I" | tr " " "\n" | grep -v "^$" | sort -u | xargs)
[ -z "$DNS_ALL" ] && DNS_ALL="$GW"

DEV=$(echo "$STATUS" | jsonfilter -e "@.l3_device" || echo "br-lan")
BCAST=$(ip -4 addr show dev "$DEV" | awk "/brd / {print \$4}" | head -n 1)
PROTO=$(echo "$STATUS" | jsonfilter -e "@.proto")

echo "IP=$IP"
echo "MASK=$MASK"
echo "GW=$GW"
echo "DNS=$DNS_ALL"
echo "BCAST=$BCAST"
echo "PROTO=$PROTO"
]]

    local result = sys.exec(shell_script)
    
    local ip = ""
    local mask = "255.255.255.0"
    local gw = ""
    local dns = ""
    local bcast = ""
    local proto = "dhcp"
    
    for line in string.gmatch(result, "[^\n]+") do
        if line:match("^IP=") then
            ip = line:sub(4)
        elseif line:match("^MASK=") then
            mask = line:sub(6)
        elseif line:match("^GW=") then
            gw = line:sub(4)
        elseif line:match("^DNS=") then
            dns = line:sub(5)
        elseif line:match("^BCAST=") then
            bcast = line:sub(7)
        elseif line:match("^PROTO=") then
            proto = line:sub(7)
        end
    end
    
    -- 静态模式从 UCI 覆盖（用户编辑时显示 UCI 中的值）
    if proto == "static" then
        local uci_ip = uci:get("network", "lan", "ipaddr")
        if uci_ip and uci_ip ~= "" then ip = uci_ip end
        local uci_mask = uci:get("network", "lan", "netmask")
        if uci_mask and uci_mask ~= "" then mask = uci_mask end
        local uci_gw = uci:get("network", "lan", "gateway")
        if uci_gw and uci_gw ~= "" then gw = uci_gw end
        local uci_bcast = uci:get("network", "lan", "broadcast")
        if uci_bcast and uci_bcast ~= "" then bcast = uci_bcast end
        
        local dns_list = uci:get_all("network", "lan", "dns")
        if dns_list and type(dns_list) == "table" and #dns_list > 0 then
            dns = table.concat(dns_list, " ")
        else
            local dns_val = uci:get("network", "lan", "dns")
            if dns_val and dns_val ~= "" then
                dns = dns_val
            end
        end
    end
    
    local proto_display = "DHCP客户端"
    if proto == "static" then
        proto_display = "静态地址"
    end

    template.render("backstageplanning", {
        proto = proto_display,
        ip = ip,
        mask = mask,
        gw = gw,
        dns = dns,
        bcast = bcast
    })
end