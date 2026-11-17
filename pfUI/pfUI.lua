-- handlers get this/event/arg1 through pfScript (compat/compat114.lua); identity on 1.12
local pfScript = pfUI_Compat114 and pfUI_Compat114.WrapScript or function(_, fn) return fn end

-- own keys: SLASH_RELOAD1 / SlashCmdList.RELOAD belong to Blizzard's /reload on 1.14
SLASH_PFRELOAD1 = '/rl'
SlashCmdList.PFRELOAD = function(msg, editbox)
  ReloadUI()
end

local addonName = ...

SLASH_PFUI1 = '/pfui'
SlashCmdList.PFUI = function(msg, editbox)
  pfUI.gui:SetShown(not pfUI.gui:IsShown())
end

SLASH_PFGM1, SLASH_PFGM2 = '/gm', '/support'
SlashCmdList.PFGM = function(msg, editbox)
  ToggleHelpFrame(1)
end

-- pfUI.lua is not run inside pfUI.env, so use the shimmed CreateFrame explicitly: this frame's
-- OnEvent handler reads the global arg1 (compat/compat114.lua)
local pfUI = (pfUI_Compat114 and pfUI_Compat114.CreateFrame or CreateFrame)("Frame", addonName, UIParent)
pfUI:RegisterEvent("ADDON_LOADED")

-- setup bootvar
pfUI.bootup = true

-- the flavor TOCs set LoadSavedVariablesFirst, so the SavedVariables are
-- already loaded here. A save file can hold `pfUI_config = nil` (the client
-- writes unset variables that way after a session without the ClassicAPI DLL,
-- where pfUI.toc loads only API_Check.lua), so default every one of them.
pfUI_playerDB = pfUI_playerDB or {}
pfUI_config = pfUI_config or {}
pfUI_init = pfUI_init or {}
pfUI_profiles = pfUI_profiles or {}
pfUI_addon_profiles = pfUI_addon_profiles or {}
pfUI_cache = pfUI_cache or {}

-- localization
pfUI_locale = {}
pfUI_translation = {}

-- initialize default variables
pfUI.cache = {}
pfUI.module = {}
pfUI.modules = {}
pfUI.skin = {}
pfUI.skins = {}
pfUI.environment = {}
pfUI.movables = {}
pfUI.version = {}
pfUI.env = {}

-- Capability flag: this fork's pfActionBar buttons correctly handle the modern
-- HookScript widget method, so ClassicAPI's AddOnCompat shim must NOT shadow
-- HookScript during actionbar load (older forks branch on `if button.HookScript`
-- and take a modern path they were never written for). This describes behavior,
-- not identity: a fork that keeps the HookScript-correct actionbar code keeps
-- the flag; one that lacks it should drop the flag and get the safe fallback.
pfUI.handlesHookScript = true

-- pfUI's own EventRegistry: carries pfUI's custom events ("bag:closed",
-- "config:changed", ...) and game events alike. Register game events with
-- RegisterFrameEventAndCallback instead of creating a frame per listener.
pfUI.events = pfUI_CreateEventRegistry()
pfUI.events:OnLoad()

-- check if macro addons are loaded (disables macrotweak/macroscan)
function pfUI:MacroAddonsLoaded()
  return IsAddOnLoaded("Supermacro") or IsAddOnLoaded("SuperCleveRoidMacros") or IsAddOnLoaded("UltimaMacros")
end

pfUI.name = addonName
pfUI.path = "Interface\\AddOns\\" .. addonName

-- handle/convert media dir paths
pfUI.media = setmetatable({}, { __index = function(tab,key)
  local value = tostring(key)
  if value:find("img:") then
    value = string.gsub(value, "img:", pfUI.path .. "\\img\\")
  elseif value:find("font:") then
    value = string.gsub(value, "font:", pfUI.path .. "\\fonts\\")
  else
    value = string.gsub(value, "Interface\\AddOns\\pfUI\\", pfUI.path .. "\\")
  end
  rawset(tab,key,value)
  return value
end})

pfUI.client = INTERFACE_VERSION or select(4, GetBuildInfo())

-- setup pfUI namespace
setmetatable(pfUI.env, {__index = getfenv(0)})
pfUI.env._G = getfenv(0)
-- frames pfUI creates get the this/event/arg1 wrappers (compat/compat114.lua)
if pfUI_Compat114 and pfUI_Compat114.CreateFrame then pfUI.env.CreateFrame = pfUI_Compat114.CreateFrame end
pfUI.env.pfScript = pfScript
if pfUI_Compat114 then
  if pfUI_Compat114.PlaySound then pfUI.env.PlaySound = pfUI_Compat114.PlaySound end
  if pfUI_Compat114.C_Item then pfUI.env.C_Item = pfUI_Compat114.C_Item end
  -- 1.12 had one global ChatFrameEditBox; on 1.14 the default chat frame's edit box stands in for it
  local box = _G.ChatFrame1EditBox or (DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.editBox)
  if box then pfUI.env.ChatFrameEditBox = box end
  -- functions only Blizzard code may call on 1.14: pfUI's own calls become a one-time notice
  -- instead of the "blocked from an action" popup
  for name, fn in pairs(pfUI_Compat114.protectedEnv or {}) do pfUI.env[name] = fn end
  -- list views of the client's older ScrollBox revision, adapted (compat/scroll114.lua)
  for name, fn in pairs(pfUI_Compat114.envExtras or {}) do pfUI.env[name] = fn end
end

-- every pfUI.api entry is also a global of the pfUI environment
pfUI.api = setmetatable({}, {__newindex = function(api, key, value)
  rawset(api, key, value)
  pfUI.env[key] = value
end})

PFUI_CLASS_COLORS = setmetatable({
  WARRIOR = { r = 0.78, g = 0.61, b = 0.43 },
  MAGE    = { r = 0.25, g = 0.78, b = 0.92 },
  ROGUE   = { r = 1,    g = 0.96, b = 0.41 },
  DRUID   = { r = 1,    g = 0.49, b = 0.04 },
  HUNTER  = { r = 0.67, g = 0.83, b = 0.45 },
  SHAMAN  = { r = 0,    g = 0.44, b = 0.87 },
  PRIEST  = { r = 1,    g = 1,    b = 1    },
  WARLOCK = { r = 0.53, g = 0.53, b = 0.93 },
  PALADIN = { r = 0.96, g = 0.55, b = 0.73 },
}, { __index = function(t,k)
  local unknownColor = CreateColor(0.6, 0.6, 0.6, 1)
  unknownColor.colorStr = unknownColor:GenerateHexColor()
  return unknownColor
end})

for _, classColor in pairs(PFUI_CLASS_COLORS) do
  Mixin(classColor, ColorMixin)
  classColor.a = 1
  classColor.colorStr = classColor:GenerateHexColor()
end

function pfUI:UpdateFonts()
  -- abort when config is not ready yet
  if not pfUI_config or not pfUI_config.global then return end

  -- load font configuration
  local default, tooltip, unit, unit_name, combat
  if pfUI_config.global.force_region == "1" and GetLocale() == "zhCN" then
    -- force locale compatible fonts (zhCN 1.12)
    default = "Fonts\\FZXHLJW.TTF"
    tooltip = "Fonts\\FZXHLJW.TTF"
    combat = "Fonts\\FZXHLJW.TTF"
    unit = "Fonts\\FZXHLJW.TTF"
    unit_name = "Fonts\\FZXHLJW.TTF"
  elseif pfUI_config.global.force_region == "1" and GetLocale() == "zhTW" then
    -- force locale compatible fonts (zhTW 1.12)
    default = "Fonts\\FZXHLJW.ttf"
    tooltip = "Fonts\\FZXHLJW.ttf"
    combat = "Fonts\\FZXHLJW.ttf"
    unit = "Fonts\\FZXHLJW.ttf"
    unit_name = "Fonts\\FZXHLJW.ttf"
  elseif pfUI_config.global.force_region == "1" and GetLocale() == "koKR" then
    -- force locale compatible fonts (koKR)
    default = "Fonts\\2002.TTF"
    tooltip = "Fonts\\2002.TTF"
    combat = "Fonts\\2002.TTF"
    unit = "Fonts\\2002.TTF"
    unit_name = "Fonts\\2002.TTF"
  else
    -- use default entries
    default = pfUI.media[pfUI_config.global.font_default]
    tooltip = pfUI.media[pfUI_config.tooltip.font_tooltip]
    combat = pfUI.media[pfUI_config.global.font_combat]
    unit = pfUI.media[pfUI_config.global.font_unit]
    unit_name = pfUI.media[pfUI_config.global.font_unit_name]
  end

  -- write setting shortcuts
  pfUI.font_default = default
  pfUI.font_combat = combat
  pfUI.font_unit = unit
  pfUI.font_unit_name = unit_name

  -- skip setting fonts, keep blizzard defaults
  if pfUI_config.global.font_blizzard == "1" then
    return
  end

  -- set game constants
  STANDARD_TEXT_FONT = default
  DAMAGE_TEXT_FONT   = combat
  NAMEPLATE_FONT     = default
  UNIT_NAME_FONT     = unit_name

  -- If the Invisible font is selected, suppress all combat text entirely
  if string.find(combat or "", "AdobeBlank") then
    pfUI.SetUIVar("SHOW_COMBAT_TEXT", "0")
  end

  -- set dropdown font to default size (1.14: a UIDropDownMenu global; unit menus run protected
  -- actions through it, so it stays untouched there)
  if not pfUI_Compat114 then
    UIDROPDOWNMENU_DEFAULT_TEXT_HEIGHT = 11
  end

  -- change default game font objects
  local function SetFontObj(name, ...)
    local obj = _G[name]
    if obj and obj.SetFont then obj:SetFont(...) end
  end

  SetFontObj("SystemFont", default, 15)
  SetFontObj("GameFontNormal", default, 12)
  SetFontObj("GameFontBlack", default, 12)
  SetFontObj("GameFontNormalSmall", default, 11)
  SetFontObj("GameFontNormalLarge", default, 16)
  SetFontObj("GameFontNormalHuge", default, 20)
  SetFontObj("NumberFontNormal", default, 14, "OUTLINE")
  SetFontObj("NumberFontNormalSmall", default, 14, "OUTLINE")
  SetFontObj("NumberFontNormalLarge", default, 16, "OUTLINE")
  SetFontObj("NumberFontNormalHuge", default, 30, "OUTLINE")
  SetFontObj("QuestTitleFont", default, 18)
  SetFontObj("QuestFont", default, 13)
  SetFontObj("QuestFontHighlight", default, 14)
  SetFontObj("ItemTextFontNormal", default, 15)
  SetFontObj("MailTextFontNormal", default, 15)
  SetFontObj("SubSpellFont", default, 12)
  SetFontObj("DialogButtonNormalText", default, 16)
  SetFontObj("ZoneTextFont", default, 34, "OUTLINE")
  SetFontObj("SubZoneTextFont", default, 24, "OUTLINE")
  SetFontObj("GameTooltipText", tooltip, pfUI_config.tooltip.font_tooltip_size)
  SetFontObj("GameTooltipTextSmall", tooltip, pfUI_config.tooltip.font_tooltip_size)
  SetFontObj("GameTooltipHeaderText", tooltip, pfUI_config.tooltip.font_tooltip_size + 1)
  -- 1.12 draws the map label on a large unscaled canvas (102); the 1.14 map uses a 32pt font
  SetFontObj("WorldMapTextFont", default, pfUI_Compat114 and 28 or 102, pfUI_Compat114 and "OUTLINE" or "THICK")
  SetFontObj("InvoiceTextFontNormal", default, 12)
  SetFontObj("InvoiceTextFontSmall", default, 12)
  SetFontObj("CombatTextFont", combat, 25)
  SetFontObj("ChatFontNormal", default, 13, pfUI_config.chat.text.outline == "1" and "OUTLINE")

  if TextStatusBarTextSmall then -- does not exist in koKR
    TextStatusBarTextSmall:SetFont(default, 12, "NORMAL")
  end
end

-- the locale table is built on the first call, which comes from the
-- api files, after the locale files have loaded
function pfUI:GetEnvironment()
  if not pfUI.env.L then
    local L = pfUI_locale[GetLocale()] or pfUI_locale["enUS"]
    L["class"] = L["class"] or tInvert(LOCALIZED_CLASS_NAMES_MALE)
    if not L["race"] then
      L["race"] = {}
      local i = 1
      local raceInfo = C_CreatureInfo.GetRaceInfo(i)
      while raceInfo ~= nil do
        L["race"][raceInfo.clientFileString] = {
          raceName = raceInfo.raceName,
          raceID = raceInfo.raceID,
          faction = C_CreatureInfo.GetFactionInfo(i).groupTag,
        }
        i = i + 1
        raceInfo = C_CreatureInfo.GetRaceInfo(i)
      end
    end
    pfUI.env.L = L
  end

  return pfUI.env
end

-- C and T read the saved config, so they are set once it has loaded
local function SetupConfigEnvironment()
  local language = pfUI_config.global.language
  local lang = pfUI_translation[language] and language or GetLocale()
  pfUI.env.T = setmetatable(pfUI_translation[lang] or {}, { __index = function(tab,key)
    local value = tostring(key)
    rawset(tab,key,value)
    return value
  end})
  pfUI.env.C = pfUI_config
end

-- [ New Module Registry ]
-- Tracks modules introduced after initial release so existing users get
-- a one-time prompt asking if they want to enable them.
pfUI.new_modules = {}

function pfUI:RegisterNewModule(name, label, class)
  table.insert(pfUI.new_modules, { name = name, label = label, class = class })
end

function pfUI:CheckNewModules()
  pfUI_init.seen_modules = pfUI_init.seen_modules or {}

  local pending = 0
  local playerClass = UnitClassBase("player")
  for _, entry in pairs(pfUI.new_modules) do
    if not pfUI_init.seen_modules[entry.name] and pfUI_init["finalize"] then
      if not entry.class or entry.class == playerClass then
        pending = pending + 1
      end
    end
  end

  if pending == 0 then return end

  local remaining = pending
  local needsReload = false

  local function onAnswer()
    remaining = remaining - 1
    if remaining <= 0 and needsReload then
      ReloadUI()
    end
  end

  for _, entry in pairs(pfUI.new_modules) do
    local name = entry.name
    if not pfUI_init.seen_modules[name] then
      -- Skip modules restricted to a different class
      if entry.class and entry.class ~= playerClass then
        -- don't mark as seen - player might have a druid alt later
      else
      pfUI_init.seen_modules[name] = true

      -- Only prompt existing users (firstrun wizard already ran)
      if pfUI_init["finalize"] then
        StaticPopupDialogs["PFUI_NEW_MODULE_" .. strupper(name)] = {
          text = "|cff33ffccpfUI|r: New module available!\n\n|cffffffffDo you want to enable |cff33ffcc" .. (entry.label or name) .. "|r|cffffffff?\n\nYou can always change this later in the pfUI settings.|r",
          button1 = "Yes",
          button2 = "No",
          OnAccept = function()
            pfUI_config["disabled"] = pfUI_config["disabled"] or {}
            pfUI_config["disabled"][name] = nil
            onAnswer()
          end,
          OnCancel = function()
            pfUI_config["disabled"] = pfUI_config["disabled"] or {}
            pfUI_config["disabled"][name] = "1"
            needsReload = true
            onAnswer()
          end,
          timeout = 0,
          whileDead = true,
          hideOnEscape = false,
        }
        StaticPopup_Show("PFUI_NEW_MODULE_" .. strupper(name))
      end
      end -- else (class match)
    end
  end
end

local function BackwardsCompatRegister(func, arg3)
  if arg3 and type(func) == "string" and type(arg3) == "function" and func:find("vanilla") then
    return arg3
  end
  return func
end

function pfUI:RegisterModule(name, func, arg3)
  if pfUI.module[name] then return end
  func = BackwardsCompatRegister(func, arg3)
  pfUI.module[name] = func
  table.insert(pfUI.modules, name)
  if not pfUI.bootup then
    pfUI:LoadModule(name)
  end
end

function pfUI:RegisterSkin(name, func, arg3)
  if pfUI.skin[name] then return end
  func = BackwardsCompatRegister(func, arg3)
  pfUI.skin[name] = func
  table.insert(pfUI.skins, name)
  if not pfUI.bootup then
    pfUI:LoadSkin(name)
  end
end

-- an error in one module or skin goes to the error handler without
-- stopping the ones that load after it
-- pfUI.loadlog records how each module/skin loaded; /pfcompat modules prints it
pfUI.loadlog = { order = {}, status = {} }
local function RunLogged(kind, name, func)
  local key = kind .. ":" .. name
  pfUI.loadlog.order[#pfUI.loadlog.order + 1] = key
  local ok, err = xpcall(func, function(e)
    return tostring(e) .. "\n" .. (debugstack and debugstack(2, 6, 0) or "")
  end)
  pfUI.loadlog.status[key] = ok and "ok" or err
  -- a failing error handler must not end the loader loop
  if not ok then pcall(geterrorhandler(), err) end
end

function pfUI:LoadModule(m)
  setfenv(pfUI.module[m], pfUI:GetEnvironment())
  RunLogged("module", m, pfUI.module[m])
end

-- 1.12-era Blizzard skins reference frames that do not exist on 1.14. For those skins every
-- missing Blizzard global (and _G[name]) resolves to a harmless dummy that swallows any call,
-- so the part of the skin that matches this client still applies instead of aborting.
local Null
do
  local function self_() return Null end
  local function zero() return 0 end
  Null = setmetatable({}, {
    __index = function(t, k) return Null end,
    __call = self_, __add = zero, __sub = zero, __mul = zero, __div = zero, __unm = zero,
    __concat = function(a, b) return "" end,
    __lt = function() return false end, __le = function() return false end,
    __tostring = function() return "" end,
  })
end

local lenientSkins = { ["Mailbox"] = true }
-- skins that are not loaded at all (none at the moment)
local skippedSkins = {}
local lenientEnv
local function GetLenientEnv()
  if lenientEnv then return lenientEnv end
  local base = pfUI:GetEnvironment()
  local realG = getfenv(0)
  local function missing(k)
    return type(k) == "string" and k:find("^%u") ~= nil
  end
  local gproxy = setmetatable({}, {
    __index = function(t, k)
      local v = realG[k]
      if v == nil and missing(k) then return Null end
      return v
    end,
    __newindex = function(t, k, v) realG[k] = v end,
  })
  lenientEnv = setmetatable({ _G = gproxy }, {
    __index = function(t, k)
      local v = base[k]
      if v == nil and missing(k) then return Null end
      return v
    end,
    __newindex = function(t, k, v) rawset(t, k, v) end,
  })
  return lenientEnv
end

function pfUI:LoadSkin(s)
  if skippedSkins[s] then
    pfUI.loadlog.order[#pfUI.loadlog.order + 1] = "skin:" .. s
    pfUI.loadlog.status["skin:" .. s] = "ok"
    return
  end
  if lenientSkins[s] then
    setfenv(pfUI.skin[s], GetLenientEnv())
  else
    setfenv(pfUI.skin[s], pfUI:GetEnvironment())
  end
  RunLogged("skin", s, pfUI.skin[s])
end

pfUI:SetScript("OnEvent", pfScript("OnEvent", function()

  -- make sure to initialize and set our fonts
  -- each time an addon got loaded but only
  -- when the config is already accessible
  if not pfUI.bootup then
    pfUI:UpdateFonts()
  end

  if arg1 == pfUI.name then
    -- read pfUI version from .toc file. Source/dev installs leave Version as
    -- "@project-version@" until release tooling substitutes it — mark those
    -- explicitly as "dev" instead of pretending they're a real numbered build.
    local raw = tostring(GetAddOnMetadata(pfUI.name, "Version"))
    if raw:find("@") then
      pfUI.version.major, pfUI.version.minor, pfUI.version.fix = 0, 0, 0
      pfUI.version.string = "dev"
    else
      local major, minor, fix = pfUI.api.strsplit(".", (string.gsub(raw, "^[vV]", "")))
      pfUI.version.major = tonumber(major) or 0
      pfUI.version.minor = tonumber(minor) or 0
      pfUI.version.fix   = tonumber(fix)   or 0
      pfUI.version.string = pfUI.version.major .. "." .. pfUI.version.minor .. "." .. pfUI.version.fix
    end

    -- use "Modern" as default profile on a fresh install
    if TableIsEmpty(pfUI_init) and TableIsEmpty(pfUI_config) then
      pfUI_config = pfUI.api.CopyTable(pfUI_profiles["Modern"]) or {}
    end

    pfUI:LoadConfig()
    pfUI:MigrateConfig()
    pfUI.UpdateLuaErrors()
    pfUI.UpdateErrorMessages()
    SetupConfigEnvironment()
    pfUI:UpdateFonts()

    -- scale UIParent before the modules size their borders from it
    pfUI.api.UpdateUIScale()
    pfUI.events:RegisterFrameEventAndCallback("UI_SCALE_CHANGED", pfUI.api.UpdateUIScale)

    -- load modules
    for _, m in pairs(this.modules) do
      if not ( pfUI_config["disabled"] and pfUI_config["disabled"][m]  == "1" ) then
        local okLoad, errLoad = pcall(pfUI.LoadModule, pfUI, m)
        if not okLoad then pcall(geterrorhandler(), errLoad) end
      end
    end

    -- load skins
    for _, s in pairs(this.skins) do
      if not ( pfUI_config["disabled"] and pfUI_config["disabled"]["skin_" .. s]  == "1" ) then
        local okLoad, errLoad = pcall(pfUI.LoadSkin, pfUI, s)
        if not okLoad then pcall(geterrorhandler(), errLoad) end
      end
    end

    pfUI.bootup = nil

    -- Prompt existing users about newly introduced modules
    pfUI:CheckNewModules()
  end
end))

pfUI.backdrop = {
  bgFile = "Interface\\BUTTONS\\WHITE8X8", tile = false, tileSize = 0,
  edgeFile = "Interface\\BUTTONS\\WHITE8X8", edgeSize = 1,
  insets = {left = -1, right = -1, top = -1, bottom = -1},
}
pfUI.backdrop_no_top = pfUI.backdrop

pfUI.backdrop_thin = {
  bgFile = "Interface\\BUTTONS\\WHITE8X8", tile = false, tileSize = 0,
  edgeFile = "Interface\\BUTTONS\\WHITE8X8", edgeSize = 1,
  insets = {left = 0, right = 0, top = 0, bottom = 0},
}

pfUI.backdrop_hover = {
  edgeFile = "Interface\\BUTTONS\\WHITE8X8", edgeSize = 24,
  insets = {left = -1, right = -1, top = -1, bottom = -1},
}

pfUI.backdrop_shadow = {
  edgeFile = pfUI.media["img:glow2"], edgeSize = 8,
  insets = {left = 0, right = 0, top = 0, bottom = 0},
}

pfUI.backdrop_blizz_bg = {
  bgFile =  "Interface\\BUTTONS\\WHITE8X8", tile = true, tileSize = 8,
  insets = { left = 3, right = 3, top = 3, bottom = 3 }
}

pfUI.backdrop_blizz_border = {
  edgeFile = pfUI.media["img:border_blizz"], edgeSize = 6,
  insets = { left = 3, right = 3, top = 3, bottom = 3 }
}

pfUI.backdrop_blizz_full = {
  bgFile =  "Interface\\BUTTONS\\WHITE8X8", tile = true, tileSize = 8,
  edgeFile = pfUI.media["img:border_blizz"], edgeSize = 6,
  insets = { left = 3, right = 3, top = 3, bottom = 3 }
}

-- pfUI's message(): an INFO line in chat. On 1.14 `message` and `print` are Blizzard globals
-- (writing them taints), so pfUI's version lives in its environment there.
local function message(msg)
  DEFAULT_CHAT_FRAME:AddMessage("|cffcccc33INFO: |cffffff55" .. ( msg or "nil" ))
end
pfUI.env.message = message
if not pfUI_Compat114 then
  _G.message = message
  _G.print = _G.print or message
end

-- Lua errors: Blizzard's error window (default), chat or nothing.
-- 1.12: the handler shows each error through ScriptErrors_Message:SetText. ClassicAPI's error
-- window takes that slot, and !BugGrabber (BugSack) takes it from ClassicAPI when installed;
-- the option leaves the slot to whichever of them holds it, or takes it for chat / nothing.
-- 1.14: there is no ScriptErrors_Message, and writing fields of Blizzard frames taints them.
-- The client's own window is switched by the scriptErrors CVar; chat / nothing go through
-- seterrorhandler, the supported way, and BugGrabber is left alone when it is loaded.
local function ChatError(_, msg)
  if PF_DEBUG_MODE then
    local height = GetErrorCallstackHeight and GetErrorCallstackHeight()
    message(height and GetCallstackHeight and debugstack(GetCallstackHeight() - height + 1) or debugstack(2))
  end
  DEFAULT_CHAT_FRAME:AddMessage("|cffcc3333ERROR: |cffff5555" .. tostring(msg))
end

if ScriptErrors_Message then
  local errorslot = ScriptErrors_Message.SetText
  local errorslots = { default = errorslot, chat = ChatError, hide = nop }

  function pfUI.UpdateLuaErrors()
    ScriptErrors_Message.SetText = errorslots[pfUI_config.global.luaerrors]
  end
else
  local blizzard = geterrorhandler()
  local handlers = {
    chat = function(msg) ChatError(nil, msg) end,
    hide = function() end,
  }

  function pfUI.UpdateLuaErrors()
    local mode = pfUI_config.global.luaerrors
    -- BugGrabber owns the handler when installed; pfUI does not fight it
    if IsAddOnLoaded("!BugGrabber") or IsAddOnLoaded("BugSack") then return end
    if handlers[mode] then
      seterrorhandler(handlers[mode])
    else
      seterrorhandler(blizzard)
    end
  end
end

-- The game's red error messages ("Not enough mana") in UIErrorsFrame: all of
-- them, one line at a time, or none. Hidden stops the game's messages only;
-- addons that call AddMessage still show.
local errorsheight = UIErrorsFrame:GetHeight()

function pfUI.UpdateErrorMessages()
  local mode = pfUI_config.global.uierrors
  UIErrorsFrame:SetHeight(mode == "single" and 25 or errorsheight)
  if mode == "hide" then
    UIErrorsFrame:UnregisterEvent("UI_ERROR_MESSAGE")
  else
    UIErrorsFrame:RegisterEvent("UI_ERROR_MESSAGE")
  end
end

-- 1.12 UI option globals and the CVars that hold them on 1.14 (FrameXML/InterfaceOptionsFrame.lua)
pfUI.uvar_cvars = {
  ALWAYS_SHOW_MULTIBARS = "alwaysShowActionBars", SHOW_BUFF_DURATIONS = "buffDurations",
  NAMEPLATES_ON = "nameplateShowEnemies", LOCK_ACTIONBAR = "lockActionBars",
  AUTO_LOOT_DEFAULT = "autoLootDefault", LOOT_UNDER_MOUSE = "lootUnderMouse",
  SHOW_TARGET_OF_TARGET = "showTargetOfTarget", SHOW_PARTY_BACKGROUND = "showPartyBackground",
  SHOW_PARTY_PETS = "showPartyPets", SHOW_DISPELLABLE_DEBUFFS = "showDispelDebuffs",
  SHOW_CASTABLE_BUFFS = "showCastableBuffs", REMOVE_CHAT_DELAY = "removeChatDelay",
  SHOW_COMBAT_TEXT = "enableFloatingCombatText", SHOW_COMBAT_HEALING = "floatingCombatTextCombatHealing",
  SHOW_DAMAGE = "floatingCombatTextCombatDamage",
  COMBAT_TEXT_SHOW_LOW_HEALTH_MANA = "floatingCombatTextLowManaHealth",
  COMBAT_TEXT_SHOW_AURAS = "floatingCombatTextAuras", COMBAT_TEXT_SHOW_AURA_FADE = "floatingCombatTextAuraFade",
  COMBAT_TEXT_SHOW_COMBAT_STATE = "floatingCombatTextCombatState",
  COMBAT_TEXT_SHOW_DODGE_PARRY_MISS = "floatingCombatTextDodgeParryMiss",
  COMBAT_TEXT_SHOW_RESISTANCES = "floatingCombatTextDamageReduction",
  COMBAT_TEXT_SHOW_REPUTATION = "floatingCombatTextRepChanges",
  COMBAT_TEXT_SHOW_REACTIVES = "floatingCombatTextReactives",
  COMBAT_TEXT_SHOW_FRIENDLY_NAMES = "floatingCombatTextFriendlyHealers",
  COMBAT_TEXT_SHOW_COMBO_POINTS = "floatingCombatTextComboPoints",
  COMBAT_TEXT_SHOW_MANA = "floatingCombatTextEnergyGains",
  COMBAT_TEXT_SHOW_ENERGIZE = "floatingCombatTextEnergyGains",
  COMBAT_TEXT_FLOAT_MODE = "floatingCombatTextFloatMode",
  COMBAT_TEXT_SHOW_HONOR_GAINED = "floatingCombatTextHonorGains",
}

-- set a 1.12 UI option global; on 1.14 the matching CVar (options without one do not exist there)
function pfUI.SetUIVar(name, value)
  if not pfUI_Compat114 then _G[name] = value return end
  local cvar = pfUI.uvar_cvars[name]
  if cvar and GetCVar(cvar) ~= nil then SetCVar(cvar, value) end
end

function pfUI.GetUIVar(name)
  if not pfUI_Compat114 then return _G[name] end
  local cvar = pfUI.uvar_cvars[name]
  return cvar and GetCVar(cvar) or nil
end

function pfUI.SetupCVars()
  ClearTutorials()
  TutorialFrame_HideAllAlerts()

  ConsoleExec("CameraDistanceMaxFactor 5")

  SetCVar("autoSelfCast", "1")
  SetCVar("profanityFilter", "0")
  SetCVar("countdownForCooldowns", "1")

  MultiActionBar_ShowAllGrids()

  -- 1.12 option globals. On 1.14 they mirror CVars that Blizzard syncs itself (writing the
  -- globals would taint them), see pfUI.SetUIVar.
  pfUI.SetUIVar("ALWAYS_SHOW_MULTIBARS", "1")
  pfUI.SetUIVar("SHOW_BUFF_DURATIONS", "1")
  pfUI.SetUIVar("QUEST_FADING_DISABLE", "1")
  pfUI.SetUIVar("NAMEPLATES_ON", "1")
  pfUI.SetUIVar("SIMPLE_CHAT", "0")

  -- Only force combat text CVars when not using the Invisible font.
  -- If AdobeBlank is selected, the player wants no combat text -- respect that.
  local isInvisible = pfUI_config.global.font_combat and
    string.find(pfUI_config.global.font_combat, "AdobeBlank")
  if not isInvisible then
    pfUI.SetUIVar("SHOW_COMBAT_TEXT", "1")
    pfUI.SetUIVar("COMBAT_TEXT_SHOW_LOW_HEALTH_MANA", "1")
    pfUI.SetUIVar("COMBAT_TEXT_SHOW_AURAS", "1")
    pfUI.SetUIVar("COMBAT_TEXT_SHOW_AURA_FADE", "1")
    pfUI.SetUIVar("COMBAT_TEXT_SHOW_COMBAT_STATE", "1")
    pfUI.SetUIVar("COMBAT_TEXT_SHOW_DODGE_PARRY_MISS", "1")
    pfUI.SetUIVar("COMBAT_TEXT_SHOW_RESISTANCES", "1")
    pfUI.SetUIVar("COMBAT_TEXT_SHOW_REPUTATION", "1")
    pfUI.SetUIVar("COMBAT_TEXT_SHOW_REACTIVES", "1")
    pfUI.SetUIVar("COMBAT_TEXT_SHOW_FRIENDLY_NAMES", "1")
    pfUI.SetUIVar("COMBAT_TEXT_SHOW_COMBO_POINTS", "1")
    pfUI.SetUIVar("COMBAT_TEXT_SHOW_MANA", "1")
    pfUI.SetUIVar("COMBAT_TEXT_FLOAT_MODE", "1")
    pfUI.SetUIVar("COMBAT_TEXT_SHOW_HONOR_GAINED", "1")
  end
  UIParentLoadAddOn("Blizzard_CombatText")
end

_G.PLAYER_BUFF_START_ID = -1
