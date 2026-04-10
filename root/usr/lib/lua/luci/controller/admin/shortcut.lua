module("luci.controller.admin.shortcut", package.seeall)

function index()
    local page = entry({"admin", "shortcut"}, template("admin_shortcut/shortcut"), _("快捷菜单"), 90)
    page.dependent = false
    page.acl_depends = { "luci-admin-full" }
    
    entry({"admin", "shortcut", "run"}, call("action_run"), nil)
end

function action_run()
    local cmd = luci.http.formvalue("cmd")
    local name = luci.http.formvalue("name")
    
    if cmd and name then
        -- 安全检查
        local safe_cmd = cmd:gsub("[;|&`$<>]", "")
        local output = luci.sys.exec(safe_cmd .. " 2>&1")
        
        luci.http.prepare_content("application/json")
        luci.http.write_json({
            success = true,
            output = output,
            name = name
        })
    end
end