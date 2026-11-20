if pfUI_Cursive_off then return end setfenv(1, pfUI_Cursive_env)
-- ClassicAPIOptionsKit's page API (optionspanel.lua builds Cursive's pages with it) on pfUI's settings
-- window: each Kit page is a page under Combat » Cursive, each control a pfUI row. A row reads and
-- writes its Kit setting (get / set / reset) through a store, the way the gui's CVAR store reads game
-- state: a switch shows as "1" / "0", a number as its text. A Kit:Text paragraph becomes the tooltip
-- of the control before it; a page's subtitle the tooltip of its first control.
local Kit = {}
pfUI_Cursive_shim.ClassicAPIOptionsKit = Kit

function Kit.Copy(value)
  if type(value) ~= "table" then return value end
  local copy = {}
  for k, v in pairs(value) do copy[k] = Kit.Copy(v) end
  return copy
end

-- fn runs once on the next frame however many times this is called in one
function Kit.Defer(fn)
  local frame = CreateFrame("Frame")
  frame:Hide()
  frame:SetScript("OnUpdate", pfScript("OnUpdate", function()
    this:Hide()
    fn()
  end))
  return function() frame:Show() end
end

function Kit.Binder(db, defaults, onChange)
  local function Table() if type(db) == "function" then return db() end return db end
  local function Default(key)
    if type(defaults) == "function" then return defaults(key) end
    return defaults and defaults[key]
  end
  return function(key)
    return {
      get = function() return Table()[key] end,
      set = function(value)
        Table()[key] = value
        if onChange then onChange(key, value) end
      end,
      reset = function()
        Table()[key] = Kit.Copy(Default(key))
        if onChange then onChange(key) end
      end,
      default = function() return Default(key) end,
    }
  end
end

-- [[ stores: a Kit setting as a pfUI row's value ]]
local function Format(kind, v)
  if kind == "checkbox" then return v and "1" or "0" end
  if v == nil then return "" end
  return tostring(v)
end
local function Parse(kind, text, old)
  if kind == "checkbox" then return text == "1" end
  if kind == "number" then return tonumber(text) or old end
  return text
end
local function Store(kind, setting)
  local store = setmetatable({}, {
    __index = function() return Format(kind, setting.get()) end,
    __newindex = function(_, _, text) setting.set(Parse(kind, text, setting.get())) end,
  })
  -- (the default, for the row's mark and its right-click reset)
  local default = setting.default and setting.default()
  if default ~= nil then pfUI:SetConfigDefaults(store, { v = Format(kind, default) }) end
  return store
end

-- [[ pages ]]
local pages, order = {}, {}
local Page = {}
Page.__index = Page


local function Setting(page, o)
  local setting = o.setting or (o.key and page.bind and page.bind(o.key))
  if o.onSet and setting then
    local set = setting.set
    setting = { get = setting.get, reset = setting.reset, default = setting.default,
      set = function(value) set(value) o.onSet(value) end }
  end
  return setting
end

local function Add(page, row)
  if page.note and not row.tooltip then row.tooltip = page.note end
  page.note = nil
  table.insert(page.rows, row)
  page.last = row
end

function Page:Header(text) table.insert(self.rows, { kind = "header", label = text }) end
function Page:Spacer() table.insert(self.rows, { kind = "spacer" }) end
function Page:Text(text)
  local last = self.last
  if last then
    last.tooltip = last.tooltip and (last.tooltip .. "\n\n" .. text) or text
  else
    self.note = self.note and (self.note .. "\n\n" .. text) or text
  end
end
function Page:Refresh() end

local function Control(kind)
  return function(self, o)
    Add(self, { kind = kind, label = o.label, tooltip = o.tooltip, enabledIf = o.enabledIf, setting = Setting(self, o),
      min = o.min, max = o.max, step = o.step, options = o.options })
  end
end
Page.Checkbox = Control("checkbox")
Page.Slider = Control("number")
Page.Number = Control("number")
Page.EditBox = Control("text")
Page.Dropdown = Control("dropdown")
function Page:Button(o)
  Add(self, { kind = "button", label = o.label, tooltip = o.tooltip, onClick = o.onClick })
end

local function Build(page)
  return function(p)
    for _, row in ipairs(page.rows) do
      local opts = { tooltip = row.tooltip, enabledIf = row.enabledIf }
      if row.kind == "header" then
        p:Header(row.label)
      elseif row.kind == "spacer" then
        p:Spacer()
      elseif row.kind == "button" then
        p:Buttons({ row.label, row.onClick })
      elseif row.kind == "checkbox" then
        p:Checkbox(row.label, Store("checkbox", row.setting), "v", function() end, opts)
      elseif row.kind == "number" then
        opts.min, opts.max, opts.step = row.min, row.max, row.step or 1
        p:Number(row.label, Store("number", row.setting), "v", function() end, opts)
      elseif row.kind == "text" then
        p:Text(row.label, Store("text", row.setting), "v", function() end, opts)
      elseif row.kind == "dropdown" then
        local values = {}
        for _, option in ipairs(row.options or {}) do
          table.insert(values, tostring(option.value) .. ":" .. tostring(option.text or option.value))
        end
        p:Dropdown(row.label, Store("text", row.setting), "v", values, function() end, opts)
      end
    end
  end
end

local function Flush()
  local gui = pfUI.gui
  if not gui or not gui.AddPage then return end
  local T = pfUI:GetEnvironment().T
  local CAT = T["Combat"]
  for _, page in ipairs(order) do
    if not page.added then
      page.added = true
      -- (the first page is Cursive's own: "General" in the group, like DPSMate's)
      local title = page.parent and page.name or T["General"]
      gui:AddPage(page.id, CAT, title, Build(page), { group = "Cursive" })
    end
  end
end
pfUI_Cursive_FlushPages = Flush

function Kit:NewPage(o)
  local page = setmetatable({ name = o.name, parent = o.parent, bind = o.bind, rows = {},
    id = "cursive." .. string.lower(string.gsub(o.name or "page", "%s+", "")) }, Page)
  page.note = o.subtitle
  pages[o.name] = page
  table.insert(order, page)
  Flush()
  return page
end

function Kit:Open(page)
  Flush()
  local gui = pfUI.gui
  if not gui or not gui.OpenPage then return end
  gui:Show()
  gui:OpenPage(page.id)
end
