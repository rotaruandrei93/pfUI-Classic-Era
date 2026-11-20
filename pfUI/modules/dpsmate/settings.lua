-- DPSMate's settings as pages of pfUI's settings window (category "DPSMate"), in place of DPSMate's own
-- options window: /dps config, the menu's "Configure" and the title bar's settings button open them.
--
-- The rows read and write DPSMateSettings through stores (like the gui's CVAR store): a true / false
-- setting shows as "1" / "0", a number as its text, a colour {r, g, b} as "r,g,b,1". A change is applied
-- the way DPSMate's own window applied it, by DPSMate's own code:
--   * a switch whose button did more than flip the value (hide the windows, the minimap button, ...):
--     that button's click handler runs, with DPSMate_ConfigMenu_Menu.Key set to the window;
--   * a slider: DPSMate's (hidden) slider is set to the value, and its own handler applies it;
--   * a list or colour: the value is stored, then DPSMate:InitializeFrames() and SetStatusBarValue()
--     draw the windows again from the settings (pfUI's meter dock puts a docked window back).
-- The settings that are only read where they are used take effect without more.
pfUI:RegisterModule("dpsmate_settings", function()
  if not _G.DPSMate or _G.pfUI_DPSMate_off or not pfUI.gui or not pfUI.gui.AddPage then return end
  local DPSMate, gui = _G.DPSMate, pfUI.gui
  local L = DPSMate.L or {}
  local function Label(key, fallback) return L[key] or fallback or key end

  local function Settings() return _G.DPSMateSettings end
  local function Window(k) local s = Settings(); return s and s.windows and s.windows[k] end

  -- a store over a DPSMate table; `apply(key, value, old)` applies a change (the store has written it)
  local function Store(get, apply)
    return setmetatable({}, {
      __index = function(_, key)
        local t = get()
        local v = t and t[key]
        if type(v) == "boolean" then return v and "1" or "0"
        elseif type(v) == "number" then return tostring(v)
        elseif type(v) == "table" and type(v[1]) == "number" then
          return string.format("%.3f,%.3f,%.3f,1", v[1], v[2] or 0, v[3] or 0)
        end
        return v
      end,
      __newindex = function(_, key, value)
        local t = get()
        if not t then return end
        local old = t[key]
        if type(old) == "boolean" then
          value = value == "1"
        elseif type(old) == "number" then
          value = tonumber(value) or old
        elseif type(old) == "table" and type(old[1]) == "number" then
          local r, g, b = strsplit(",", value or "")
          value = { tonumber(r) or old[1], tonumber(g) or old[2], tonumber(b) or old[3] }
        end
        if apply then apply(key, value, old, t) else t[key] = value end
      end,
    })
  end

  -- DPSMate's own controls (its options window, hidden) apply a change as they did there
  local function ClickControl(name, k)
    local control = _G[name]
    local onclick = control and control:GetScript("OnClick")
    if not onclick then return false end
    if k then DPSMate_ConfigMenu_Menu.Key = k end
    onclick(control, "LeftButton", false)
    return true
  end

  local function SetSlider(name, value, k)
    local slider = _G[name]
    if not slider then return false end
    if k then DPSMate_ConfigMenu_Menu.Key = k end
    if slider:GetValue() == value and slider.func then
      slider.func()
    else
      slider:SetValue(value)
    end
    return true
  end

  -- the windows drawn again from the settings
  local function Redraw()
    DPSMate:InitializeFrames()
    -- (InitializeFrames hides a title bar and shows class icons, but does not undo either)
    for _, val in pairs(Settings().windows) do
      local head = _G["DPSMate_" .. val.name .. "_Head"]
      if head and val.titlebar then head:Show() end
      if not val.classicons then
        for i = 1, 40 do
          local icon = _G["DPSMate_" .. val.name .. "_ScrollFrame_Child_StatusBar" .. i .. "_Icon"]
          local name = _G["DPSMate_" .. val.name .. "_ScrollFrame_Child_StatusBar" .. i .. "_Name"]
          local bar = _G["DPSMate_" .. val.name .. "_ScrollFrame_Child_StatusBar" .. i]
          if icon then icon:Hide() end
          if name and bar then
            name:ClearAllPoints()
            name:SetPoint("TOPLEFT", bar, "TOPLEFT", 2, 0)
            name:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT")
          end
        end
      end
    end
    DPSMate:SetStatusBarValue()
  end

  -- [ the settings of all of DPSMate ]
  local TOGGLE = { -- their button did more than flip the value
    showminimapbutton = "DPSMate_ConfigMenu_Tab_GeneralOptions_Minimap",
    showtotals = "DPSMate_ConfigMenu_Tab_GeneralOptions_Total",
    hidewhensolo = "DPSMate_ConfigMenu_Tab_GeneralOptions_Solo",
    hideincombat = "DPSMate_ConfigMenu_Tab_GeneralOptions_Combat",
    hideinpvp = "DPSMate_ConfigMenu_Tab_GeneralOptions_PVP",
    disablewhilehidden = "DPSMate_ConfigMenu_Tab_GeneralOptions_Disable",
    mergepets = "DPSMate_ConfigMenu_Tab_GeneralOptions_MergePets",
  }
  local SLIDER = {
    datasegments = "DPSMate_ConfigMenu_Tab_GeneralOptions_Segments",
    targetscale = "DPSMate_ConfigMenu_Tab_GeneralOptions_TargetScale",
    mainupdatetime = "DPSMate_ConfigMenu_Tab_GeneralOptions_UpdateInterval",
    autowipesessions = "DPSMate_ConfigMenu_Tab_GeneralOptions_AutoWipe",
  }
  local general = Store(Settings, function(key, value, old, t)
    if TOGGLE[key] then
      t[key] = old -- (the button flips it)
      if not ClickControl(TOGGLE[key]) then t[key] = value end
    elseif SLIDER[key] then
      if not SetSlider(SLIDER[key], value) then t[key] = value end
    elseif key == "lock" then
      if value then DPSMate.Options:Lock() else DPSMate.Options:Unlock() end
    elseif key == "enable" then
      t[key] = value
      Redraw()
    else
      t[key] = value
    end
  end)

  -- [ the settings of one window ]
  local WTOGGLE = { -- their button did more than flip the value
    titlebar = "DPSMate_ConfigMenu_Tab_TitleBar_Enable",
    classicons = "DPSMate_ConfigMenu_Tab_Bars_ClassIcons",
    barbg = "DPSMate_ConfigMenu_Tab_Bars_DisableBG",
    cbtdisplay = "DPSMate_ConfigMenu_Tab_TitleBar_Box1_CBTDisplay",
  }
  local WSLIDER = {
    barfontsize = "DPSMate_ConfigMenu_Tab_Bars_BarFontSize",
    barspacing = "DPSMate_ConfigMenu_Tab_Bars_BarSpacing",
    barheight = "DPSMate_ConfigMenu_Tab_Bars_BarHeight",
    totopacity = "DPSMate_ConfigMenu_Tab_Bars_TotalAlpha",
    titlebarfontsize = "DPSMate_ConfigMenu_Tab_TitleBar_BarFontSize",
    titlebarheight = "DPSMate_ConfigMenu_Tab_TitleBar_BarHeight",
    titlebaropacity = "DPSMate_ConfigMenu_Tab_TitleBar_BGOpacity",
    scale = "DPSMate_ConfigMenu_Tab_Content_Scale",
    opacity = "DPSMate_ConfigMenu_Tab_Content_Opacity",
    bgopacity = "DPSMate_ConfigMenu_Tab_Content_BGOpacity",
    borderopacity = "DPSMate_ConfigMenu_Tab_Content_BorderOpacity",
  }
  local windowStores = {}
  local function WindowStore(k)
    k = tonumber(k)
    if not windowStores[k] then
      windowStores[k] = Store(function() return Window(k) end, function(key, value, old, t)
        if WTOGGLE[key] then
          t[key] = old
          if not ClickControl(WTOGGLE[key], k) then t[key] = value; Redraw() end
        elseif WSLIDER[key] then
          if not SetSlider(WSLIDER[key], value, k) then t[key] = value; Redraw() end
        else
          t[key] = value
          Redraw()
        end
      end)
    end
    return windowStores[k]
  end

  local function Windows()
    local list = {}
    for k, val in ipairs(Settings().windows) do table.insert(list, { tostring(k), val.name }) end
    if not list[1] then list[1] = { "1", "DPSMate" } end
    return list
  end

  local function Names(t)
    return function()
      local list = {}
      for name in pairs(t or {}) do table.insert(list, name) end
      table.sort(list)
      for i, name in ipairs(list) do list[i] = name .. ":" .. name end
      return list
    end
  end
  local function Numbered(labels)
    return function()
      local list = {}
      for i, label in ipairs(labels) do list[i] = i .. ":" .. label end
      return list
    end
  end
  local O = DPSMate.Options

  local CAT = T["Combat"] -- (Combat » DPSMate » ...)
  local GROUP = { group = "DPSMate" }
  local nop = function() end

  -- (the pages are added at login: on a first login DPSMate makes its settings on VARIABLES_LOADED,
  -- after pfUI's modules start, and the window and mode lists come from them)
  local function AddPages()

    -- General
    gui:AddPage("dpsmate.general", CAT, T["General"], function(p)
      p:Header("pfUI")
      p:Checkbox(T["Dock Into The Right Chat Panel (Its Button Switches Chat / Meters)"], C.thirdparty.dpsmate, "dock")
      p:Checkbox(T["pfUI Look (Font, Bars, Background)"], C.thirdparty.dpsmate, "skin")
      p:Header(Label("generaloptions", "General Options"))
      p:Checkbox(Label("enable", "Enable"), general, "enable", nop)
      p:Checkbox(Label("lock", "Lock windows"), general, "lock", nop)
      p:Checkbox(Label("minimap"), general, "showminimapbutton", nop)
      p:Checkbox(Label("showtotal"), general, "showtotals", nop)
      p:Checkbox(Label("solo"), general, "hidewhensolo", nop)
      p:Checkbox(Label("combat"), general, "hideincombat", nop)
      p:Checkbox(Label("pvp"), general, "hideinpvp", nop)
      p:Checkbox(Label("loginhide"), general, "hideonlogin", nop)
      p:Checkbox(Label("disable"), general, "disablewhilehidden", nop)
      p:Checkbox(Label("mergepets"), general, "mergepets", nop)
      p:Checkbox(Label("bossfights"), general, "onlybossfights", nop)
      p:Number(Label("segments"), general, "datasegments", nop, { min = 1, max = 20, step = 1 })
      p:Number(Label("targetscale"), general, "targetscale", nop, { min = .3, max = 2, step = .01 })
      p:Number(Label("updateinterval"), general, "mainupdatetime", nop, { min = .016, max = 2, step = .016 })
      p:Number(Label("autowipe"), general, "autowipesessions", nop, { min = 0, max = 30, step = 1 })
    end, GROUP)

    -- Windows: make, remove, copy
    local scratch = { name = "", remove = "", from = "", to = "" }
    local function WindowNames()
      local list = {}
      for _, val in ipairs(Settings().windows) do table.insert(list, val.name .. ":" .. val.name) end
      return list
    end
    gui:AddPage("dpsmate.windows", CAT, Label("window", "Windows"), function(p)
      p:Header(Label("createwindow", "Create window"))
      p:Text(T["Name"], scratch, "name", nop)
      p:Buttons({ Label("submit", "Create"), function()
        if scratch.name == "" then return end
        DPSMate_ConfigMenu_Tab_Window_Editbox:SetText(scratch.name)
        O:CreateWindow()
        O:InitializeHideShowWindow()
        scratch.name = ""
        pfUI.gui:NoteReload(scratch, "name", "")
      end })
      p:Header(Label("remove", "Remove"))
      p:Dropdown(T["Window"], scratch, "remove", WindowNames, nop)
      p:Buttons({ Label("remove", "Remove"), function()
        if scratch.remove == "" or not _G["DPSMate_" .. scratch.remove] then return end
        DPSMate_ConfigMenu.Selected = scratch.remove
        O:RemoveWindow()
        O:InitializeHideShowWindow()
        scratch.remove = ""
        pfUI.gui:NoteReload(scratch, "remove", "")
      end })
      p:Header(Label("copy", "Copy"))
      p:Dropdown(Label("copyfrom", "Copy configuration from"), scratch, "from", WindowNames, nop)
      p:Dropdown(Label("copyto", "Copy configuration to"), scratch, "to", WindowNames, nop)
      p:Buttons({ Label("copy", "Copy"), function()
        if scratch.from == "" or scratch.to == "" or scratch.from == scratch.to then return end
        DPSMate_ConfigMenu_Tab_Window_ConfigFromText:SetText(scratch.from)
        DPSMate_ConfigMenu_Tab_Window_ConfigToText:SetText(scratch.to)
        O:CopyConfiguration()
        Redraw()
      end })
      p:Header(Label("testmode", "Test mode"))
      p:Buttons({ Label("testmode", "Test mode"), function() O:ActivateTestMode() end })
    end, GROUP)

    -- Bars, Title bar, Content: one window at a time
    local windows = Windows()
    gui:AddVariantPage("dpsmate.bars", CAT, Label("bars", "Bars"), windows, WindowStore, function(p, k)
      local w = WindowStore(k)
      p:Dropdown(Label("barfont"), w, "barfont", Names(O.fonts), nop)
      p:Number(Label("barfontsize"), w, "barfontsize", nop, { min = 1, max = 32, step = 1 })
      p:Dropdown(Label("barfontflags"), w, "barfontflag", Names(O.fontflags), nop)
      p:Color(Label("fontcolor"), w, "barfontcolor", nop)
      p:Dropdown(Label("bartexture"), w, "bartexture", Names(O.statusbars), nop)
      p:Number(Label("barspacing"), w, "barspacing", nop, { min = 1, max = 10, step = 1 })
      p:Number(Label("barheight"), w, "barheight", nop, { min = 10, max = 25, step = 1 })
      p:Color(Label("bgbarcolor"), w, "bgbarcolor", nop)
      p:Checkbox(Label("classicons"), w, "classicons", nop)
      p:Checkbox(Label("ranks"), w, "ranks", nop)
      p:Checkbox(Label("disablebarbg"), w, "barbg", nop)
      p:Number(Label("totalbaropacity"), w, "totopacity", nop, { min = 0, max = 1, step = .1 })
    end, GROUP)

    gui:AddVariantPage("dpsmate.titlebar", CAT, Label("titlebar", "Title bar"), windows, WindowStore, function(p, k)
      local w = WindowStore(k)
      p:Checkbox(Label("enable"), w, "titlebar", nop)
      p:Dropdown(Label("barfont"), w, "titlebarfont", Names(O.fonts), nop)
      p:Number(Label("barfontsize"), w, "titlebarfontsize", nop, { min = 1, max = 32, step = 1 })
      p:Dropdown(Label("barfontflags"), w, "titlebarfontflag", Names(O.fontflags), nop)
      p:Color(Label("fontcolor"), w, "titlebarfontcolor", nop)
      p:Dropdown(Label("bartexture"), w, "titlebartexture", Names(O.statusbars), nop)
      p:Number(Label("barheight"), w, "titlebarheight", nop, { min = 10, max = 32, step = 1 })
      p:Color(Label("bgcolor"), w, "titlebarbgcolor", nop)
      p:Number(Label("bgOpacity"), w, "titlebaropacity", nop, { min = 0, max = 1, step = .1 })
      p:Header(T["Buttons"])
      p:Checkbox(Label("report"), w, "titlebarreport", nop)
      p:Checkbox(Label("mode"), w, "titlebarsegments", nop)
      p:Checkbox(Label("reset"), w, "titlebarreset", nop)
      p:Checkbox(Label("config"), w, "titlebarconfig", nop)
      p:Checkbox(Label("enabledisable"), w, "titlebarenable", nop)
      p:Checkbox(Label("filter"), w, "titlebarfilter", nop)
      p:Checkbox(Label("cbtdisplay"), w, "cbtdisplay", nop)
    end, GROUP)

    gui:AddVariantPage("dpsmate.content", CAT, Label("content", "Content"), windows, WindowStore, function(p, k)
      local w = WindowStore(k)
      p:Dropdown(Label("bgtex"), w, "contentbgtexture", Names(O.bgtexture), nop)
      p:Color(Label("bgcolor"), w, "contentbgcolor", nop)
      p:Number(Label("scale"), w, "scale", nop, { min = .5, max = 3, step = .1 })
      p:Number(Label("opacity"), w, "opacity", nop, { min = 0, max = 1, step = .1 })
      p:Number(Label("bgOpacity"), w, "bgopacity", nop, { min = 0, max = 1, step = .1 })
      p:Number(Label("borderOpacity"), w, "borderopacity", nop, { min = 0, max = 1, step = .1 })
      p:Dropdown(Label("bordertexture"), w, "bordertexture", Names(O.bordertextures), nop)
      p:Color(Label("bordercolor"), w, "contentbordercolor", nop)
      p:Dropdown(Label("borderstrata"), w, "borderstrata", Numbered({ "Background", "Low", "High" }), nop)
      p:Dropdown(Label("numberformat"), w, "numberformat",
        Numbered({ Label("normal"), Label("condensed"), Label("commas"), Label("semicondensed") }), nop)
    end, GROUP)

    -- Data resets: 1 yes, 2 no, 3 ask
    gui:AddPage("dpsmate.dataresets", CAT, Label("dataresets", "Data resets"), function(p)
      local answers = Numbered({ Label("yes"), Label("no"), Label("ask") })
      p:Dropdown(Label("enterworldinstance"), general, "dataresetsworld", answers, nop)
      p:Dropdown(Label("joinparty"), general, "dataresetsjoinparty", answers, nop)
      p:Dropdown(Label("partymemberchanged"), general, "dataresetspartyamount", answers, nop)
      p:Dropdown(Label("leavingparty"), general, "dataresetsleaveparty", answers, nop)
      p:Dropdown(Label("dataresetslogout"), general, "dataresetslogout", answers, nop)
    end, GROUP)

    -- Columns: per mode, which numbers a bar shows
    local COLUMNS = {
      { "dps", "columnsdps", "dps", "dps", "percent", "edps" },
      { "damage", "columnsdmg", "damage", "dps", "percent", "edps" },
      { "damagetaken", "columnsdmgtaken", "damagetaken", "dtps", "percent", "edtps" },
      { "dtps", "columnsdtps", "dtps", "dtps", "percent", "edtps" },
      { "enemydamagedone", "columnsedd", "enemydamagedone", "dps", "percent", "edps" },
      { "enemydamagetaken", "columnsedt", "enemydamagetaken", "dtps", "percent", "edtps" },
      { "healing", "columnshealing", "healing", "hps", "percent", "ehps" },
      { "healingtaken", "columnshealingtaken", "healingtaken", "hps", "percent", "ehps" },
      { "hps", "columnshps", "hps", "hps", "percent", "ehps" },
      { "overhealing", "columnsoverhealing", "overhealing", "hps", "percent", "ehps" },
      { "effectivehealing", "columnsehealing", "effectivehealing", "hps", "percent", "ehps" },
      { "effectivehealingtaken", "columnsehealingtaken", "effectivehealingtaken", "hps", "percent", "ehps" },
      { "effectivehps", "columnsehps", "effectivehps", "hps", "percent", "ehps" },
      { "absorbs", "columnsabsorbs", "absorbs", "percent", "hps", "ehps" },
      { "absorbstaken", "columnsabsorbstaken", "absorbstaken", "percent", "hps", "ehps" },
      { "healingandabsorbs", "columnshab", "healingandabsorbs", "hps", "percent", "ehps" },
      { "OHPS", "columnsohps", "OHPS", "OHPS", "percent", "eohps" },
      { "OHealingTaken", "columnsohealingtaken", "OHealingTaken", "OHPS", "percent", "eohps" },
      { "friendlyfire", "columnsfriendlyfire", "friendlyfire", "dps", "percent", "edps" },
      { "friendlyfiretaken", "columnsfriendlyfiretaken", "friendlyfiretaken", "dps", "percent", "edps" },
      { "threat", "columnsthreat", "threat", "tps", "percent", "etps" },
      { "tps", "columnstps", "tps", "tps", "percent", "etps" },
      { "deaths", "columnsdeaths", "deaths", "percent" },
      { "interrupts", "columnsinterrupts", "interrupts", "percent" },
      { "dispels", "columnsdispels", "dispels", "percent" },
      { "dispelsreceived", "columnsdispelsreceived", "dispelsreceived", "percent" },
      { "decurses", "columnsdecurses", "decurses", "percent" },
      { "decursesreceived", "columnsdecursesreceived", "decursesreceived", "percent" },
      { "curedisease", "columnsdisease", "curedisease", "percent" },
      { "curediseasereceived", "columnsdiseasereceived", "curediseasereceived", "percent" },
      { "curepoison", "columnspoison", "curepoison", "percent" },
      { "curepoisonreceived", "columnspoisonreceived", "curepoisonreceived", "percent" },
      { "liftmagic", "columnsmagic", "liftmagic", "percent" },
      { "liftmagicreceived", "columnsmagicreceived", "liftmagicreceived", "percent" },
      { "aurasgained", "columnsaurasgained", "aurasgained", "percent" },
      { "auraslost", "columnsauraslost", "auraslost", "percent" },
      { "aurauptime", "columnsaurauptime", "aurauptime", "percent" },
      { "procs", "columnsprocs", "procs", "percent" },
      { "casts", "columnscasts", "casts", "percent" },
      { "fails", "columnsfails", "fails", "percent" },
      { "ccbreaker", "columnsccbreaker", "ccbreaker", "percent" },
    }
    local modes, byKey = {}, {}
    for _, entry in ipairs(COLUMNS) do
      if Settings()[entry[2]] then
        table.insert(modes, { entry[2], Label(entry[1]) })
        byKey[entry[2]] = entry
      end
    end
    local columnStores = {}
    local function ColumnStore(key)
      if not columnStores[key] then
        -- the columns are 1..4 in DPSMate; the rows' keys are "c1".."c4"
        columnStores[key] = Store(function()
          local t = Settings()[key]
          return t and setmetatable({}, {
            __index = function(_, c) return t[tonumber(string.sub(c, 2))] end,
            __newindex = function(_, c, v) t[tonumber(string.sub(c, 2))] = v end,
          })
        end, function(c, value, old, t)
          t[c] = value
          DPSMate:SetStatusBarValue()
        end)
      end
      return columnStores[key]
    end
    if modes[1] then
      gui:AddVariantPage("dpsmate.columns", CAT, Label("columns", "Columns"), modes, ColumnStore, function(p, key)
        local entry, store = byKey[key], ColumnStore(key)
        for i = 3, #entry do
          p:Checkbox(Label(entry[i]), store, "c" .. (i - 2), nop)
        end
      end, GROUP)
    end

    -- Tooltips
    gui:AddPage("dpsmate.tooltips", CAT, Label("tooltips", "Tooltips"), function(p)
      p:Checkbox(Label("showtooltips"), general, "showtooltips", nop)
      p:Checkbox(Label("informativetooltips"), general, "informativetooltips", nop)
      p:Number(Label("subviewrows"), general, "subviewrows", nop, { min = 1, max = 10, step = 1 })
      p:Dropdown(Label("tooltipanchor", "Position"), general, "tooltipanchor",
        Numbered({ Label("default"), Label("topright"), Label("topleft"), Label("left"), Label("top") }), nop)
    end, GROUP)

    -- Modes: which modes the mode menu offers
    local shown = setmetatable({}, {
      __index = function(_, prefix)
        local hidden = Settings().hiddenmodes
        return (hidden and hidden[prefix]) and "0" or "1"
      end,
      __newindex = function(_, prefix, value)
        local s = Settings()
        s.hiddenmodes = s.hiddenmodes or {}
        local args = O.Options and O.Options[1] and O.Options[1].args
        if value == "1" then
          s.hiddenmodes[prefix] = nil
          -- the mode menu's entry, as DPSMate's own window put it back
          local name
          for n, p in pairs(DPSMate.ModuleNames) do if p == prefix then name = n end end
          if args and name then
            args[prefix] = { order = 300, type = "toggle", name = name, desc = "Show " .. name .. ",",
              get = function() return Settings().windows[O.Dewdrop:GetOpenedParent().Key].options[1][prefix] end,
              set = function() O:ToggleDrewDrop(1, prefix, O.Dewdrop:GetOpenedParent()) end,
            }
          end
        else
          s.hiddenmodes[prefix] = true
          if args then args[prefix] = nil end
        end
      end,
    })
    gui:AddPage("dpsmate.modes", CAT, Label("modes", "Modes"), function(p)
      local names = {}
      for name in pairs(DPSMate.ModuleNames or {}) do table.insert(names, name) end
      table.sort(names)
      for _, name in ipairs(names) do
        p:Checkbox(name, shown, DPSMate.ModuleNames[name], nop)
      end
    end, GROUP)

    -- Broadcasting
    gui:AddPage("dpsmate.broadcasting", CAT, Label("broadcasting", "Broadcasting"), function(p)
      p:Checkbox(Label("enablebroadcasting", "Enable"), general, "broadcasting", nop)
      p:Checkbox(Label("useraidwarning"), general, "bcrw", nop)
      p:Checkbox(Label("relevantcds"), general, "bccd", nop)
      p:Checkbox(Label("ress"), general, "bcress", nop)
      p:Checkbox(Label("killingblows"), general, "bckb", nop)
      p:Checkbox(Label("fails"), general, "bcfail", nop)
    end, GROUP)

  end

  local login = CreateFrame("Frame")
  login:RegisterEvent("PLAYER_LOGIN")
  login:SetScript("OnEvent", pfScript("OnEvent", function()
    this:UnregisterAllEvents()
    if Settings() and Settings().windows then AddPages() end
  end))
  if IsLoggedIn and IsLoggedIn() and Settings() and Settings().windows then AddPages() end

  -- DPSMate's own options window opens these pages instead (/dps config, the menu's Configure, the
  -- title bar's settings button); it is DPSMate's own frame, so it is hooked
  DPSMate_ConfigMenu:HookScript("OnShow", pfScript("OnShow", function()
    this:Hide()
    if not pfUI.gui:IsShown() then pfUI.gui:Show() end
    pfUI.gui:OpenPage("dpsmate.general")
  end))
end)
