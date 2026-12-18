local addonName, ns = ...

local function GetGameConstants()
    if ns.GameInfo then
        local ok, constants = pcall(ns.GameInfo.GetConstants, ns.GameInfo)
        if ok and type(constants) == "table" then
            return constants
        end
    end
    return {}
end

local function GetInterfaceVersion()
    local constants = GetGameConstants()
    local interfaceValue = tonumber(constants.interfaceVersion)
    if interfaceValue and interfaceValue > 0 then
        return tostring(interfaceValue)
    end
    if type(GetBuildInfo) == "function" then
        local ok, _, _, _, toc = pcall(GetBuildInfo)
        if ok and toc ~= nil then
            return tostring(toc)
        end
    end
    return "—"
end

local function GetCharacterCount()
    local characters = ns.db and ns.db.characters
    if type(characters) ~= "table" then
        return 0
    end
    local count = 0
    for _ in pairs(characters) do
        count = count + 1
    end
    return count
end

local function GetModuleCount()
    if ns.Registry and type(ns.Registry.GetModules) == "function" then
        local ok, modules = pcall(ns.Registry.GetModules, ns.Registry)
        if ok and type(modules) == "table" then
            return #modules
        end
    end
    if ns.API and type(ns.API.GetModules) == "function" then
        local ok, modules = pcall(ns.API.GetModules, ns.API)
        if ok and type(modules) == "table" then
            return #modules
        end
    end
    return 0
end

local function GetErrorCount()
    local errors = ns.db and ns.db.errors
    if type(errors) ~= "table" then
        return 0
    end
    return #errors
end

local function GetLastErrorSnippet()
    local errors = ns.db and ns.db.errors
    if type(errors) ~= "table" or #errors == 0 or type(errors[1]) ~= "table" then
        return ns.T("No errors recorded.", "没有记录到错误。")
    end
    local entry = errors[1]
    local snippet = "[" .. tostring(entry.label or "error") .. "] " .. tostring(entry.message or "")
    if #snippet > 220 then
        snippet = snippet:sub(1, 217) .. "..."
    end
    return snippet
end

local function BuildDiagnosticsText()
    local constants = GetGameConstants()
    local summary = {}
    if ns.GameInfo and type(ns.GameInfo.GetCharacterSummary) == "function" then
        local ok, value = pcall(ns.GameInfo.GetCharacterSummary, ns.GameInfo)
        if ok and type(value) == "table" then
            summary = value
        end
    end
    local lines = {
        string.format("%s %s", tostring(ns.name or "WarbandMate"), tostring(ns.version or "?")),
        ns.T("Client", "客户端版本") .. ": " .. tostring(constants.clientVersion or "?"),
        ns.T("Interface", "接口版本") .. ": " .. GetInterfaceVersion(),
        ns.T("Project", "游戏版本") .. ": " .. tostring(constants.project or "?"),
        ns.T("Max Level", "最高等级") .. ": " .. tostring(constants.maxLevel or 0),
        ns.T("Schema Version", "数据版本") .. ": " .. tostring((ns.db and ns.db.schemaVersion) or 0),
        ns.T("Modules", "模块数量") .. ": " .. tostring(GetModuleCount()),
        ns.T("Characters", "角色数量") .. ": " .. tostring(GetCharacterCount()),
        ns.T("Max Level Characters", "满级角色数量") .. ": " .. tostring(summary.maxLevelCount or 0),
        ns.T("Errors", "错误数量") .. ": " .. tostring(GetErrorCount()),
        "",
        ns.T("Last Error", "最近错误") .. ": " .. GetLastErrorSnippet(),
    }
    if GetErrorCount() > 0 and ns.ErrorLog and type(ns.ErrorLog.GetText) == "function" then
        local ok, logText = pcall(ns.ErrorLog.GetText, ns.ErrorLog)
        if ok and type(logText) == "string" and logText ~= "" then
            lines[#lines + 1] = ""
            lines[#lines + 1] = ns.T("Error Log", "错误日志") .. ":"
            lines[#lines + 1] = logText
        end
    end
    return table.concat(lines, "\n")
end

local function BuildCommandEntries()
    local entries = {}
    local runtime = ns.Runtime
    if not runtime then
        return entries
    end
    local commands = runtime.commands or {}
    local order = runtime.commandOrder
    if type(order) == "table" and #order > 0 then
        for _, name in ipairs(order) do
            local spec = commands[name]
            if type(spec) == "table" and not spec.hidden then
                entries[#entries + 1] = {
                    name = name,
                    usage = spec.usage or ("/wm " .. tostring(name)),
                    help = spec.help or "",
                }
            end
        end
    else
        local names = {}
        for name in pairs(commands) do
            names[#names + 1] = name
        end
        table.sort(names)
        for _, name in ipairs(names) do
            local spec = commands[name]
            if type(spec) == "table" and not spec.hidden then
                entries[#entries + 1] = {
                    name = name,
                    usage = spec.usage or ("/wm " .. tostring(name)),
                    help = spec.help or "",
                }
            end
        end
    end
    return entries
end

local function RequestUIRefresh()
    if ns.UI and ns.UI.RequestRefresh then
        ns.UI:RequestRefresh()
    end
end

local function CreateView(page, ctx)
    local UI = ns.UI
    local left = UI:CreatePanel(page, {
        width = 468,
        height = 430,
        x = 0,
        y = 0,
        variant = "transparent",
    })
    local right = UI:CreatePanel(page, {
        width = 456,
        height = 430,
        x = 492,
        y = 0,
        variant = "transparent",
    })

    UI:CreateLabel(left, {
        kind = "sectionTitle",
        text = ns.T("Version & Diagnostics", "版本与诊断"),
        x = 0,
        y = 0,
        width = 468,
    })

    local statPadding = 10
    local statRowHeight = 24
    local stats = {}
    local statRows = {
        { key = "version", label = ns.T("Version", "版本") },
        { key = "client", label = ns.T("Client Version", "客户端版本") },
        { key = "interface", label = ns.T("Interface", "接口版本") },
        { key = "maxLevel", label = ns.T("Max Level", "最高等级") },
        { key = "schema", label = ns.T("Schema Version", "数据版本") },
        { key = "characters", label = ns.T("Characters", "角色数量") },
        { key = "modules", label = ns.T("Modules", "模块数量") },
        { key = "errors", label = ns.T("Errors", "错误数量") },
    }
    local statsHeight = statPadding * 2 + #statRows * statRowHeight
    local statsPanel = UI:CreatePanel(left, {
        width = 468,
        height = statsHeight,
        x = 0,
        y = -24,
        variant = "inset",
    })
    for index, row in ipairs(statRows) do
        local y = -statPadding - (index - 1) * statRowHeight
        UI:CreateLabel(statsPanel, {
            kind = "label",
            text = row.label,
            x = statPadding,
            y = y,
            width = 280,
        })
        stats[row.key] = UI:CreateLabel(statsPanel, {
            kind = "value",
            text = "—",
            x = 468 - statPadding - 160,
            y = y,
            width = 160,
            align = "right",
        })
    end

    local diagnosticsY = -24 - statsHeight - 14
    UI:CreateLabel(left, {
        kind = "sectionTitle",
        text = ns.T("Diagnostics", "诊断操作"),
        x = 0,
        y = diagnosticsY,
        width = 468,
    })

    local function OpenErrorLog()
        if ns.ErrorLog and type(ns.ErrorLog.ShowWindow) == "function" then
            local ok, err = pcall(ns.ErrorLog.ShowWindow, ns.ErrorLog)
            if not ok then
                ns:LogError("about:errors", tostring(err))
            end
        end
    end

    local function CopyDiagnostics()
        local text = BuildDiagnosticsText()
        if ctx and type(ctx.Copy) == "function" then
            return ctx:Copy(text)
        end
        if ns.API and type(ns.API.CopyText) == "function" then
            return ns.API:CopyText(text)
        end
        return false
    end

    local function ClearErrors()
        if ns.ErrorLog and type(ns.ErrorLog.Clear) == "function" then
            local ok, err = pcall(ns.ErrorLog.Clear, ns.ErrorLog)
            if not ok then
                ns:LogError("about:clear", tostring(err))
                return
            end
        end
        ns:Print(ns.T("Error log cleared.", "错误日志已清除。"))
        if page._wmRefresh then
            page._wmRefresh()
        end
        RequestUIRefresh()
    end

    local buttonsY = diagnosticsY - 26
    UI:CreateButton(left, {
        text = ns.T("Open Error Log", "打开错误日志"),
        width = 140,
        height = 22,
        x = 0,
        y = buttonsY,
        onClick = OpenErrorLog,
    })
    UI:CreateButton(left, {
        text = ns.T("Copy Diagnostics", "复制诊断信息"),
        width = 140,
        height = 22,
        x = 148,
        y = buttonsY,
        onClick = CopyDiagnostics,
    })
    UI:CreateButton(left, {
        text = ns.T("Clear Errors", "清除错误"),
        width = 120,
        height = 22,
        x = 296,
        y = buttonsY,
        onClick = ClearErrors,
    })

    local lastErrorTitleY = buttonsY - 36
    UI:CreateLabel(left, {
        kind = "sectionTitle",
        text = ns.T("Last Error", "最近错误"),
        x = 0,
        y = lastErrorTitleY,
        width = 468,
    })
    local errorCard = UI:CreatePanel(left, {
        width = 468,
        height = 78,
        x = 0,
        y = lastErrorTitleY - 24,
        variant = "inset",
    })
    local lastErrorText = UI:CreateLabel(errorCard, {
        kind = "secondary",
        color = "muted",
        text = "",
        x = 10,
        y = -8,
        width = 448,
        wrap = true,
    })

    UI:CreateLabel(right, {
        kind = "sectionTitle",
        text = ns.T("Command Reference", "命令速查"),
        x = 0,
        y = 0,
        width = 456,
    })
    local listHolder = UI:CreatePanel(right, {
        anchor = {
            { "TOPLEFT", right, "TOPLEFT", 0, -24 },
            { "BOTTOMRIGHT", right, "BOTTOMRIGHT", 0, 0 },
        },
        variant = "transparent",
    })

    local commandList = UI:CreateList(listHolder, {
        rowHeight = 34,
        rowWidth = 436,
        rightInset = 20,
        emptyText = ns.T("No commands are registered.", "暂无已注册命令。"),
        emptyX = 6,
        emptyY = -42,
        emptyWidth = 420,
        onBind = function(row, entry)
            if not row.usage then
                row.usage = UI:CreateLabel(row, {
                    kind = "value",
                    x = 8,
                    y = -3,
                    width = 400,
                })
                row.help = UI:CreateLabel(row, {
                    kind = "secondary",
                    color = "muted",
                    x = 8,
                    y = -18,
                    width = 400,
                })
            end
            row.usage:SetText(tostring(entry and entry.usage or ""))
            row.help:SetText(tostring(entry and entry.help or ""))
        end,
    })
    page.commandList = commandList
    page.commandEmpty = commandList.empty

    local function Refresh()
        if stats.version then
            stats.version:SetText(tostring(ns.version or "?"))
        end
        if stats.client then
            stats.client:SetText(tostring(GetGameConstants().clientVersion or "?"))
        end
        if stats.interface then
            stats.interface:SetText(GetInterfaceVersion())
        end
        if stats.maxLevel then
            stats.maxLevel:SetText(tostring(GetGameConstants().maxLevel or 0))
        end
        if stats.schema then
            stats.schema:SetText(tostring((ns.db and ns.db.schemaVersion) or 0))
        end
        if stats.characters then
            stats.characters:SetText(tostring(GetCharacterCount()))
        end
        if stats.modules then
            stats.modules:SetText(tostring(GetModuleCount()))
        end
        if stats.errors then
            stats.errors:SetText(tostring(GetErrorCount()))
        end
        lastErrorText:SetText(GetLastErrorSnippet())
        if UI.StyleText then
            UI:StyleText(lastErrorText, GetErrorCount() > 0 and "bad" or "muted")
        end
        local entries = BuildCommandEntries()
        commandList:SetData(entries)
    end

    page._wmRefresh = Refresh
    Refresh()
end

local function RefreshView(page)
    if page and page._wmRefresh then
        page._wmRefresh()
    end
end

local manifest = {
    id = "about",
    api = 1,
    title = ns.T("About", "关于"),
    description = ns.T("Version, diagnostics, error log and command reference.",
        "查看版本、诊断信息、错误日志与命令速查。"),
    category = "settings",
    order = 10,
    keywords = { "关于", "about", "version", "版本", "诊断", "diagnostics", "命令", "commands" },
    hasSettings = false,
    views = {
        {
            id = "about.overview",
            title = ns.T("Overview", "概览"),
            keywords = { "关于", "about", "诊断", "diagnostics", "错误", "errors", "命令", "commands" },
            create = CreateView,
            refresh = RefreshView,
        },
    },
}

WarbandMateAPI:DefineModule(manifest)
