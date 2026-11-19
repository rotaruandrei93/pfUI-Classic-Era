-- pfUI 1.14 compat, part 6: the dropdown widget pfUI's settings are built from.
--
-- pfUI writes  CreateFrame("DropdownButton", nil, parent, "pfUIDropdownTemplate")  and then
--   dropdown:SetupMenu(function(dropdown, root)
--     root:CreateRadio(text, isSelected, setSelected, data) / CreateButton / CreateTitle / CreateDivider ...
-- which is a recent retail widget. Here the same calls are served by a small self-made menu
-- (no UIDropDownMenu, so nothing taints Blizzard's own dropdowns).
-- Also: MenuUtil.CreateContextMenu(owner, generator), and no-op SetPropagateMouseMotion/Clicks.

local compat = _G.pfUI_Compat114
if not compat or compat.menu114 then return end
compat.menu114 = true

local _G = _G
local type, pairs, ipairs, pcall, select, tonumber = type, pairs, ipairs, pcall, select, tonumber
local tinsert, tremove = table.insert, table.remove
local function note(label) compat.filled[#compat.filled + 1] = label end

-- ---------------------------------------------------------------- description tree
local Desc = {}
Desc.__index = Desc

local function new(kind, props)
  local d = setmetatable({ kind = kind, items = {} }, Desc)
  if props then for k, v in pairs(props) do d[k] = v end end
  return d
end

function Desc:CreateButton(text, fn, data)
  local d = new("button", { text = text, fn = fn, data = data })
  tinsert(self.items, d); return d
end
function Desc:CreateRadio(text, isSelected, setSelected, data)
  local d = new("radio", { text = text, isSelected = isSelected, setSelected = setSelected, data = data })
  tinsert(self.items, d); return d
end
function Desc:CreateCheckbox(text, isSelected, setSelected, data)
  local d = new("check", { text = text, isSelected = isSelected, setSelected = setSelected, data = data })
  tinsert(self.items, d); return d
end
function Desc:CreateTitle(text) local d = new("title", { text = text }); tinsert(self.items, d); return d end
function Desc:CreateDivider() local d = new("divider"); tinsert(self.items, d); return d end
function Desc:CreateSpacer() local d = new("divider", { spacer = true }); tinsert(self.items, d); return d end
function Desc:SetTag(tag) self.tag = tag end
function Desc:SetScrollMode() end
function Desc:SetGridMode() end
function Desc:AddInitializer(fn) self.initializers = self.initializers or {}; tinsert(self.initializers, fn) end
function Desc:SetEnabled() end
function Desc:SetTooltip() end
function Desc:SetResponder(fn) self.responder = fn end

local function build(owner, generator)
  local root = new("root")
  if generator then
    local ok, err = pcall(generator, owner, root)
    if not ok then geterrorhandler()(err) end
  end
  return root
end

-- ----------------------------------------------------------------------- popup
local ROW_H, MAX_ROWS = 18, 22
local popup, catcher
local state = {}

local function borderColor()
  local c = _G.pfUI_config and pfUI_config.appearance and pfUI_config.appearance.border and pfUI_config.appearance.border.color
  if type(c) == "string" then
    local r, g, b, a = c:match("([%d%.]+),([%d%.]+),([%d%.]+),?([%d%.]*)")
    if r then return tonumber(r), tonumber(g), tonumber(b), tonumber(a) or 1 end
  end
  return .3, .3, .3, 1
end

local function fontInfo()
  local face = _G.pfUI and pfUI.font_default or STANDARD_TEXT_FONT
  local size = _G.pfUI_config and pfUI_config.global and tonumber(pfUI_config.global.font_size) or 12
  return face or "Fonts\\FRIZQT__.TTF", size - 1
end

local function closeMenu()
  if popup then popup:Hide() end
  if catcher then catcher:Hide() end
  state.owner, state.stack = nil, nil
  local menu = state.menu
  state.menu = nil
  if menu and menu.closed then menu.closed(menu) end
end
compat.CloseMenu = closeMenu

local render

local function ensurePopup()
  if popup then return end
  catcher = CreateFrame("Button", "pfCompatMenuCatcher", UIParent)
  catcher:SetAllPoints(UIParent)
  catcher:SetFrameStrata("FULLSCREEN_DIALOG")
  catcher:EnableMouse(true)
  catcher:RegisterForClicks("AnyUp")
  catcher:SetScript("OnClick", closeMenu)
  catcher:Hide()

  popup = CreateFrame("Frame", "pfCompatMenu", UIParent, "BackdropTemplate")
  popup:SetFrameStrata("FULLSCREEN_DIALOG")
  popup:SetFrameLevel(10)
  popup:EnableMouse(true)
  popup:EnableMouseWheel(true)
  popup:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
  popup:Hide()
  popup.rows = {}
  -- where the shown rows are in a long list
  popup.thumb = popup:CreateTexture(nil, "OVERLAY")
  popup.thumb:SetWidth(3)
  popup.thumb:Hide()
  popup:SetScript("OnMouseWheel", function(self, delta)
    local top = state.stack and state.stack[#state.stack]
    if not top then return end
    local maxOff = math.max(0, #top.list - MAX_ROWS)
    top.offset = math.min(maxOff, math.max(0, (top.offset or 0) - delta * 2))
    render()
  end)
end

local function IsTexturePath(v)
  if type(v) ~= "string" then return false end
  local lower = v:lower()
  local ext = lower:match("%.([%w_]+)$")
  if ext then return ext == "tga" or ext == "blp" end
  -- a game file without extension (pfUI's own bars, "Interface\\TargetingFrame\\UI-StatusBar")
  return lower:find("^interface\\") ~= nil
end

local function IsFontPath(v)
  if type(v) ~= "string" then return false end
  local ext = v:lower():match("%.([%w_]+)$")
  return ext == "ttf" or ext == "otf"
end

-- a long list opens with its selected entry in the middle (a picker shows what is around it)
local function offsetForSelection(list)
  if #list <= MAX_ROWS then return 0 end
  for i, e in ipairs(list) do
    if e.kind == "radio" and e.isSelected then
      local ok, sel = pcall(e.isSelected, e.data)
      if ok and sel then
        return math.max(0, math.min(#list - MAX_ROWS, i - 1 - math.floor(MAX_ROWS / 2)))
      end
    end
  end
  return 0
end
compat.MenuOffsetForSelection = offsetForSelection

-- the hidden text that measures the list's entries (one for every menu)
local measureText

local function getRow(i)
  local row = popup.rows[i]
  if row then return row end
  row = CreateFrame("Button", nil, popup)
  row:SetHeight(ROW_H)
  row:RegisterForClicks("LeftButtonUp")
  row.hl = row:CreateTexture(nil, "BACKGROUND")
  row.hl:SetAllPoints()
  row.hl:SetColorTexture(1, 1, 1, .12)
  row.hl:Hide()
  row.mark = row:CreateTexture(nil, "ARTWORK")
  row.mark:SetSize(6, 6)
  row.mark:SetPoint("LEFT", 6, 0)
  row.text = row:CreateFontString(nil, "OVERLAY")
  -- a preview of the texture a radio picks (bar textures): set only while its row is shown
  row.swatch = row:CreateTexture(nil, "BACKGROUND", nil, -1)
  row.swatch:SetPoint("TOPLEFT", row, "TOPLEFT", 14, -3)
  row.swatch:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -2, 3)
  row.swatch:SetAlpha(.6)
  row.swatch:Hide()
  row.line = row:CreateTexture(nil, "ARTWORK")
  row.line:SetHeight(1)
  row.line:SetPoint("LEFT", 4, 0); row.line:SetPoint("RIGHT", -4, 0)
  row:SetScript("OnEnter", function(self) if self.entry and self.entry.kind ~= "title" and self.entry.kind ~= "divider" then self.hl:Show() end end)
  row:SetScript("OnLeave", function(self) self.hl:Hide() end)
  row:SetScript("OnClick", function(self)
    local e = self.entry
    if not e then return end
    if e.back then
      tremove(state.stack); render(); return
    end
    if e.kind == "button" and #e.items > 0 then
      tinsert(state.stack, { list = e.items, offset = 0, title = e.text })
      render(); return
    end
    if e.kind == "radio" or e.kind == "check" then
      if e.setSelected then pcall(e.setSelected, e.data, {}) end
    elseif e.kind == "button" then
      if e.fn then pcall(e.fn, e.data, {}) end
    else
      return
    end
    local owner = state.owner
    closeMenu()
    if owner and owner.GenerateMenu then owner:GenerateMenu() end
  end)
  popup.rows[i] = row
  return row
end

function render()
  local top = state.stack[#state.stack]
  local list = {}
  if #state.stack > 1 then tinsert(list, { kind = "button", text = "<  " .. (top.title or "Back"), back = true, items = {} }) end
  for _, e in ipairs(top.list) do tinsert(list, e) end
  top.list_with_back = list
  local face, size = fontInfo()
  local br, bg, bb, ba = borderColor()
  popup:SetBackdropColor(.06, .06, .06, .96)
  popup:SetBackdropBorderColor(br, bg, bb, ba)

  local offset = top.offset or 0
  local first = #state.stack > 1 and 2 or 1   -- keep the back row pinned
  -- one width for the whole list, measured over every entry in the menu font: rows drawn in other
  -- fonts (font previews) or scrolled into view do not resize the menu
  if not top.width then
    measureText = measureText or popup:CreateFontString(nil, "OVERLAY")
    local measure = measureText
    measure:SetFont(face, size, "OUTLINE")
    measure:Hide()
    local w = state.minWidth or 100
    for _, e in ipairs(list) do
      if e.kind ~= "divider" then
        local text = e.text or ""
        if e.kind == "button" and #e.items > 0 then text = text .. "  >" end
        measure:SetText(text)
        w = math.max(w, measure:GetStringWidth() + 28)
      end
    end
    top.width = w
  end
  local shown, width = 0, top.width
  for i = 1, #popup.rows do popup.rows[i]:Hide() end

  local y = -4
  local function place(i, e)
    local row = getRow(i)
    row.entry = e
    row.text:SetFont(face, size, "OUTLINE")
    row.line:Hide(); row.mark:Hide(); row.swatch:Hide()
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", popup, "TOPLEFT", 4, y)
    row:SetPoint("TOPRIGHT", popup, "TOPRIGHT", -4, y)
    row.text:ClearAllPoints()
    if e.kind == "divider" then
      row:SetHeight(e.spacer and 6 or 7)
      row.text:SetText("")
      if not e.spacer then row.line:Show(); row.line:SetColorTexture(br, bg, bb, 1) end
    else
      row:SetHeight(ROW_H)
      local text = e.text or ""
      if e.kind == "button" and #e.items > 0 then text = text .. "  >" end
      row.text:SetText(text)
      if e.kind == "title" then
        row.text:SetTextColor(.2, 1, .8, 1)
        row.text:SetPoint("LEFT", row, "LEFT", 6, 0)
      else
        row.text:SetTextColor(1, 1, 1, 1)
        row.text:SetPoint("LEFT", row, "LEFT", (e.kind == "radio" or e.kind == "check") and 16 or 6, 0)
      end
      if e.kind == "radio" or e.kind == "check" then
        local sel = false
        if e.isSelected then local ok, r = pcall(e.isSelected, e.data); sel = ok and r and true or false end
        row.mark:Show()
        row.mark:SetColorTexture(sel and .2 or .25, sel and 1 or .25, sel and .8 or .25, sel and 1 or .6)
        if IsTexturePath(e.data) then row.swatch:SetTexture(e.data); row.swatch:Show() end
        -- a font choice is written in its font (only the rows on screen load theirs; the large
        -- Chinese-capable fonts in fonts\extra stay in the menu font: each is 4-18 MB)
        if IsFontPath(e.data) and not e.data:lower():find("\\extra\\") then
          -- (whether SetFont returns a result on 1.14.2 is not documented: the text is asked
          -- for its font instead, and a font that did not load falls back to the menu font)
          row.text:SetFont(e.data, size, "OUTLINE")
          if not row.text:GetFont() then row.text:SetFont(face, size, "OUTLINE") end
        end
      end
      -- (a text wider than the menu, a font preview, is cut at the menu's edge)
      row.text:SetPoint("RIGHT", row, "RIGHT", -4, 0)
      row.text:SetJustifyH("LEFT")
      row.text:SetWordWrap(false)
    end
    row:Show()
    y = y - row:GetHeight()
    shown = shown + 1
  end

  local rowIndex = 0
  if first == 2 then rowIndex = rowIndex + 1; place(rowIndex, list[1]) end
  for i = first + offset, math.min(#list, first + offset + MAX_ROWS - 1) do
    rowIndex = rowIndex + 1
    place(rowIndex, list[i])
  end
  popup:SetSize(width + 8, -y + 4)
  local total = #list - first + 1
  if total > MAX_ROWS then
    local trackTop, trackH = (first == 2 and ROW_H or 0) + 4, -y - 4 - ((first == 2 and ROW_H) or 0)
    local h = math.max(12, trackH * MAX_ROWS / total)
    local pos = (trackH - h) * offset / math.max(1, total - MAX_ROWS)
    popup.thumb:ClearAllPoints()
    popup.thumb:SetPoint("TOPRIGHT", popup, "TOPRIGHT", -1, -(trackTop + pos))
    popup.thumb:SetHeight(h)
    local hr, hg, hb = 1, .82, 0
    if _G.pfUI and pfUI.api and pfUI.api.GetHighlightColor then hr, hg, hb = pfUI.api.GetHighlightColor() end
    popup.thumb:SetColorTexture(hr, hg, hb, .8)
    popup.thumb:Show()
  else
    popup.thumb:Hide()
  end
end

local function open(owner, generator, anchorTo, minWidth, atCursor, anchorPoint)
  ensurePopup()
  -- a description built beforehand (Menu.PopulateDescription) or a generator
  local root = type(generator) == "table" and generator.kind == "root" and generator or build(owner, generator)
  state.owner = owner
  state.minWidth = minWidth
  state.stack = { { list = root.items, offset = offsetForSelection(root.items) } }
  popup:ClearAllPoints()
  if atCursor then
    local x, y = GetCursorPosition()
    local s = UIParent:GetEffectiveScale()
    popup:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / s, y / s)
  elseif anchorPoint then
    popup:SetPoint(unpack(anchorPoint))
  else
    local pointY = owner and owner.menuPointY or -2
    popup:SetPoint("TOPLEFT", anchorTo or owner, "BOTTOMLEFT", 0, pointY)
  end
  catcher:Show(); catcher:SetFrameLevel(1)
  popup:Show(); popup:SetFrameLevel(10)
  render()
end

-- ------------------------------------------------------------------ the dropdown
local DropdownMethods = {}

function DropdownMethods:SetupMenu(generator)
  self.__generator = generator
  self:GenerateMenu()
end

function DropdownMethods:GenerateMenu()
  local gen = self.__generator
  if not gen then return end
  local root = build(self, gen)
  local text
  local function scan(list)
    for _, e in ipairs(list) do
      if (e.kind == "radio" or e.kind == "check") and e.isSelected then
        local ok, sel = pcall(e.isSelected, e.data)
        if ok and sel and not text then text = e.text end
      end
      if e.items and #e.items > 0 then scan(e.items) end
    end
  end
  scan(root.items)
  self.Text:SetText(text or self.__defaultText or "")
end

function DropdownMethods:SetDefaultText(text) self.__defaultText = text; if not self.Text:GetText() or self.Text:GetText() == "" then self.Text:SetText(text or "") end end
function DropdownMethods:OverrideText(text) self.Text:SetText(text or "") end
function DropdownMethods:CloseMenu() closeMenu() end
function DropdownMethods:IsMenuOpen() return state.owner == self and popup and popup:IsShown() end
function DropdownMethods:SetEnabled(enabled)
  self.__enabled = enabled and true or false
  self:EnableMouse(self.__enabled)
  self:SetAlpha(self.__enabled and 1 or .5)
end
function DropdownMethods:IsEnabled() return self.__enabled ~= false end
function DropdownMethods:OpenMenu()
  if self.__enabled == false then return end
  open(self, self.__generator, self, self:GetWidth())
end

-- the ButtonStateBehaviorMixin stub from ui114.lua gets a working IsOver
if _G.ButtonStateBehaviorMixin then
  _G.ButtonStateBehaviorMixin.IsOver = function(self) return MouseIsOver and MouseIsOver(self) or false end
end

function compat.BuildDropdown(name, parent)
  local f = CreateFrame("Button", name, parent)
  if compat.ShimFrame then compat.ShimFrame(f) end
  f:SetHeight(20)
  f:EnableMouse(true)
  f:RegisterForClicks("LeftButtonUp")
  f.menuPointY = -2

  f.Arrow = CreateFrame("Frame", nil, f, "BackdropTemplate")
  f.Arrow:SetSize(16, 16)
  f.Arrow:SetPoint("RIGHT", f, "RIGHT", -2, 0)
  f.Arrow.Icon = f.Arrow:CreateTexture(nil, "ARTWORK")
  f.Arrow.Icon:SetPoint("TOPLEFT", 3, -3)
  f.Arrow.Icon:SetPoint("BOTTOMRIGHT", -3, 3)

  f.Text = f:CreateFontString(nil, "OVERLAY")
  f.Text:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 11)
  f.Text:SetJustifyH("RIGHT")
  f.Text:SetWordWrap(false)
  f.Text:SetPoint("LEFT", f, "LEFT", 2, 0)
  f.Text:SetPoint("RIGHT", f.Arrow, "LEFT", -4, 0)
  f.Text:SetTextColor(1, 1, 1, 1)

  -- the mixin pfUI defined for the XML template (styling, hover colours)
  if _G.pfUIDropdownMixin then
    for k, v in pairs(pfUIDropdownMixin) do f[k] = v end
  end
  for k, v in pairs(DropdownMethods) do f[k] = v end

  f:SetScript("OnClick", function(self)
    if self:IsMenuOpen() then closeMenu() else self:OpenMenu() end
  end)
  f:HookScript("OnEnter", function(self) if self.OnButtonStateChanged then self:OnButtonStateChanged() end end)
  f:HookScript("OnLeave", function(self) if self.OnButtonStateChanged then self:OnButtonStateChanged() end end)
  if f.OnLoad then pcall(f.OnLoad, f) end
  return f
end

-- ------------------------------------------------------------- MenuUtil & friends
if _G.MenuUtil == nil then _G.MenuUtil = {} end  -- never re-assign a Blizzard global: that taints it
if not MenuUtil.CreateContextMenu then
  MenuUtil.CreateContextMenu = function(owner, generator)
    open(owner, generator, nil, 0, true)
  end
  note("MenuUtil.CreateContextMenu")
end
-- the retail menu manager, as far as pfUI uses it (config window, master loot)
if not MenuUtil.CreateRootMenuDescription then
  MenuUtil.CreateRootMenuDescription = function() return new("root") end
end
if _G.Menu == nil then
  local manager = {}
  function manager:CloseMenus() closeMenu() end
  function manager:OpenMenu(owner, description, anchor)
    local point
    if anchor and anchor.Get then point = { anchor:Get() } end
    open(owner, description, nil, 0, false, point)
    local menu = {}
    state.menu = menu
    function menu:SetClosedCallback(fn) self.closed = fn end
    function menu:Close() closeMenu() end
    return menu
  end
  _G.Menu = {
    GetManager = function() return manager end,
    PopulateDescription = function(generator, owner, description)
      local ok, err = pcall(generator, owner, description)
      if not ok then geterrorhandler()(err) end
    end,
  }
  note("Menu.GetManager / PopulateDescription")
end

if not _G.MenuResponse then
  _G.MenuResponse = { Open = 1, Refresh = 2, Close = 3, CloseAll = 4 }
end

-- no-op mouse propagation setters (used on dropdown children etc.)
for _, t in ipairs({ "Frame", "Button", "CheckButton", "StatusBar", "Slider", "EditBox", "ScrollFrame" }) do
  local ok, f = pcall(compat.probe, t)
  local idx = ok and f and getmetatable(f) and getmetatable(f).__index
  if type(idx) == "table" then
    if not idx.SetPropagateMouseMotion then idx.SetPropagateMouseMotion = function() end end
    if not idx.SetPropagateMouseClicks then idx.SetPropagateMouseClicks = function() end end
  end
end
note("DropdownButton (pfUIDropdownTemplate) via compat.BuildDropdown")
