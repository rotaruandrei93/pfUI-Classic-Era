-- load pfUI environment
setfenv(1, pfUI:GetEnvironment())

-- [ GetHighlightColor ]
-- The colour of hover and selection borders (buttons, tabs, drop downs, check boxes): the gold of
-- button text by default, or the class colour (General > Appearance > Highlight Color).
function pfUI.api.GetHighlightColor()
  if pfUI_config and pfUI_config.appearance and pfUI_config.appearance.border
    and pfUI_config.appearance.border.highlight == "class" then
    return PFUI_CLASS_COLORS[UnitClassBase("player")]:GetRGB()
  end
  local c = _G.NORMAL_FONT_COLOR
  if c then return c.r, c.g, c.b end
  return 1, .82, 0
end

do -- statusbars
  -- native StatusBar methods the bar overrides
  local statusbar = CreateFrame("StatusBar")
  local SetValue, SetMinMaxValues = statusbar.SetValue, statusbar.SetMinMaxValues
  local SetOrientation, SetFrameLevel = statusbar.SetOrientation, statusbar.SetFrameLevel

  -- SmoothStatusBarMixin animates the bar through SetValue, so this is the
  -- shown value; SetSmoothedValue sets the target
  local handlers = {
    ["SetValue"] = function(self, val)
      local smin, smax = self:GetMinMaxValues()
      val = Clamp(val, smin, smax)
      SetValue(self, val)

      -- the background fills the missing part, all of an empty range
      self.bg:SetValue(smax > smin and (smax - val) / (smax - smin) or 1)
    end,

    -- the fill keeps its share of the bar, so a new range doesn't make it
    -- jump before the smoothed value moves on from there
    ["SetMinMaxValues"] = function(self, smin, smax)
      local oldmin, oldmax = self:GetMinMaxValues()
      local share = oldmax > oldmin and (self:GetValue() - oldmin) / (oldmax - oldmin) or 0
      SetMinMaxValues(self, smin, smax)
      self:SetValue(smin + share * (smax - smin))
    end,

    ["SetStatusBarBackgroundColor"] = function(self, r, g, b, a)
      self.bg:SetColorFill(r, g, b, a)
    end,

    ["SetOrientation"] = function(self, orientation)
      SetOrientation(self, orientation)
      self.bg:SetOrientation(orientation)
    end,

    -- the background stays one level below the fill, under anything else
    -- drawn on the fill's frame
    ["SetFrameLevel"] = function(self, level)
      SetFrameLevel(self, level)
      self.bg:SetFrameLevel(level - 1)
    end,
  }

  function pfUI.api.CreateStatusBar(name, parent)
    local f = CreateFrame("StatusBar", name, parent)
    SetMinMaxValues(f, 0, 100)
    SetValue(f, 0)

    f.bg = CreateFrame("StatusBar", nil, f)
    f.bg:SetFrameLevel(f:GetFrameLevel() - 1)
    f.bg:SetAllPoints(f)
    f.bg:SetReverseFill(true)
    f.bg:SetMinMaxValues(0, 1)
    f.bg:SetValue(1)

    return Mixin(f, SmoothStatusBarMixin, handlers)
  end
end

-- [ pfUIMenuStyleMixin ]
-- Style for ClassicAPI's menus: pfUI's backdrop behind the entries. A dropdown
-- takes it as its menuMixin, and a context menu takes it from the menuMixin
-- field of its owner.
_G.pfUIMenuStyleMixin = CreateFromMixins(MenuStyleMixin)

-- Menus share pooled frames that clear their backdrop on release, so the
-- backdrop goes on the frame itself.
function pfUIMenuStyleMixin:Generate()
  CreateBackdrop(self, nil, true)
end

do
  local inset = { left = 4, top = 4, right = 4, bottom = 4 }
  function pfUIMenuStyleMixin:GetInset()
    return inset
  end

  -- room for a submenu arrow or a color swatch, as in the stock styles
  local padding = { width = 10, height = 0 }
  function pfUIMenuStyleMixin:GetChildExtentPadding()
    return padding
  end
end

-- [ CreateMenuDivider ]
-- Adds a divider to a pfUIMenuStyleMixin menu: a 1px line in the border
-- color in place of the stock divider art. The style itself cannot do this,
-- as menu entries draw their own art.
-- 'description'  [table]   the menu description to add the divider to
-- returns:       [table]   the divider's element description
do
  local function SkinDivider(frame)
    frame.divider:SetHeight(1)
    frame.divider:SetColorTexture(GetStringColor(pfUI_config.appearance.border.color))
  end

  function pfUI.api.CreateMenuDivider(description)
    local divider = description:CreateDivider()
    divider:AddInitializer(SkinDivider)
    return divider
  end
end

-- [ pfUIDropdownTemplate ]
-- Mixin of the template in ui-widgets.xml: a dropdown that shows its selection
-- as text, with pfUI's arrow box at the right.
_G.pfUIDropdownMixin = CreateFromMixins(ButtonStateBehaviorMixin, DropdownSelectionTextMixin)

function pfUIDropdownMixin:OnLoad()
  self.Text:SetFont(pfUI.font_default, pfUI_config.global.font_size - 1, "OUTLINE")
  CreateBackdrop(self.Arrow, nil, true)
  self.Arrow.Icon:SetTexture(pfUI.media["img:down"])
  self.Arrow.Icon:SetVertexColor(.8, .8, .8)
  self.Arrow.Icon:SetAlpha(.8)

  ButtonStateBehaviorMixin.OnLoad(self)
  DropdownSelectionTextMixin.OnLoad(self)
end

-- the arrow box takes the class color while the cursor is over the dropdown
function pfUIDropdownMixin:OnButtonStateChanged()
  if self:IsOver() then
    self.Arrow:SetBackdropBorderColor(pfUI.api.GetHighlightColor())
  else
    self.Arrow:SetBackdropBorderColor(GetStringColor(pfUI_config.appearance.border.color))
  end
end

-- [ pfUIScrollingEditBoxTemplate ]
-- Mixin of the template in ui-widgets.xml: ClassicAPI's scrolling edit box
-- with pfUI's scroll bar beside it.
_G.pfUIScrollingEditBoxMixin = {}

-- 1.14 has no ScrollingEditBoxTemplate: the scroll frame and the multiline edit box are built
-- here the first time anything touches the frame.
local function EnsureEditBox(self)
  if self.editBox then return self.editBox end
  local sf = CreateFrame("ScrollFrame", nil, self)
  sf:SetPoint("TOPLEFT", self, "TOPLEFT", 0, 0)
  if self.ScrollBar then
    sf:SetPoint("BOTTOMRIGHT", self.ScrollBar, "BOTTOMLEFT", 0, 0)
  else
    sf:SetPoint("BOTTOMRIGHT", self, "BOTTOMRIGHT", 0, 0)
  end
  local eb = CreateFrame("EditBox", nil, sf)
  eb:SetMultiLine(true)
  eb:SetAutoFocus(false)
  eb:SetMaxLetters(0)
  eb:SetFontObject(GameFontNormal)
  eb:SetTextInsets(5, 5, 5, 5)
  eb:SetWidth(math.max(1, sf:GetWidth() or 1))
  eb:SetHeight(math.max(1, sf:GetHeight() or 1))
  sf:SetScrollChild(eb)
  sf:SetScript("OnSizeChanged", pfScript("OnSizeChanged", function()
    eb:SetWidth(math.max(1, sf:GetWidth() or 1))
  end))
  -- keep the caret in view
  eb:SetScript("OnCursorChanged", pfScript("OnCursorChanged", function(_, x, y, w, h)
    if not y or not h then return end
    local top = -y
    local off, view = sf:GetVerticalScroll(), sf:GetHeight()
    if top < off then
      sf:SetVerticalScroll(top)
    elseif top + h > off + view then
      sf:SetVerticalScroll(top + h - view)
    end
  end))
  eb:SetScript("OnEscapePressed", pfScript("OnEscapePressed", function()
    eb:ClearFocus()
    local cb = self.callbacks and self.callbacks.OnEscapePressed
    if cb then cb[1](cb[2]) end
  end))
  if self.ScrollBar and ScrollUtil and ScrollUtil.InitScrollFrameWithScrollBar then
    ScrollUtil.InitScrollFrameWithScrollBar(sf, self.ScrollBar)
  end
  self.scrollFrame, self.editBox = sf, eb
  -- stands in for the ScrollBox of the retail widget
  self.scrollBoxShim = {
    ScrollToEnd = function() sf:UpdateScrollChildRect(); sf:SetVerticalScroll(sf:GetVerticalScrollRange() or 0) end,
    ScrollToBegin = function() sf:SetVerticalScroll(0) end,
    FullUpdate = function() sf:UpdateScrollChildRect() end,
  }
  return eb
end

function pfUIScrollingEditBoxMixin:InitScrollBar() EnsureEditBox(self) end
function pfUIScrollingEditBoxMixin:GetEditBox() return EnsureEditBox(self) end
function pfUIScrollingEditBoxMixin:GetScrollBox() EnsureEditBox(self); return self.scrollBoxShim end
function pfUIScrollingEditBoxMixin:SetText(t) EnsureEditBox(self):SetText(t or "") end
function pfUIScrollingEditBoxMixin:GetText() return EnsureEditBox(self):GetText() end
function pfUIScrollingEditBoxMixin:SetTextInsets(...) EnsureEditBox(self):SetTextInsets(...) end
function pfUIScrollingEditBoxMixin:SetFocus() EnsureEditBox(self):SetFocus() end
function pfUIScrollingEditBoxMixin:ClearFocus() EnsureEditBox(self):ClearFocus() end
function pfUIScrollingEditBoxMixin:HighlightText(...) EnsureEditBox(self):HighlightText(...) end
function pfUIScrollingEditBoxMixin:SetCursorPosition(p) EnsureEditBox(self):SetCursorPosition(p) end
function pfUIScrollingEditBoxMixin:GetCursorPosition() return EnsureEditBox(self):GetCursorPosition() end
function pfUIScrollingEditBoxMixin:SetFontObject(fo) EnsureEditBox(self):SetFontObject(fo) end
function pfUIScrollingEditBoxMixin:RegisterCallback(event, func, owner)
  self.callbacks = self.callbacks or {}
  self.callbacks[event] = { func, owner }
end

-- The edit box takes its font from a font object and sets that object again
-- on every SetText, so a font path goes through a font object of the frame's own.
function pfUIScrollingEditBoxMixin:SetFont(font, size, flags)
  if not self.font then
    self.font = CreateFont((self:GetName() or tostring(self)) .. "Font")
    EnsureEditBox(self).fontName = self.font
  end
  self.font:SetFont(font, size, flags)
  self:SetFontObject(self.font)
end

-- [ CreateTextBox ]
-- Creates and returns a default pfUI skinned EditBox
function pfUI.api.CreateTextBox(name, parent)
  local f = CreateFrame("EditBox", name, parent)
  f:SetScript("OnEscapePressed", pfScript("OnEscapePressed", function() this:ClearFocus() end))
  f:SetAutoFocus(false)
  f:SetTextInsets(5, 5, 5, 5)
  f:SetFontObject(GameFontNormal)
  CreateBackdrop(f, nil, true)
  return f
end

-- [ EnableModelControls ]
-- Gives a modelframe the controls of 4.3.4's ModelWithControlsTemplate:
-- left-drag turns it, the mouse wheel zooms toward the face and right-drag
-- pans it. Zoom and pan reset each time the frame is shown.
-- 'frame'    [frame]         the modelframe that should be used
do
  local ZOOM_STEP, MAX_ZOOM = .15, .7

  -- 4.3.4's pan speed and bounds for each player model (ModelFrames.lua)
  local PAN_SETTINGS = {
    HumanMale      = { panMaxLeft = -.4, panMaxRight = .4, panMaxTop = 1.2, panMaxBottom = -.3, panValue = 38 },
    HumanFemale    = { panMaxLeft = -.3, panMaxRight = .3, panMaxTop = 1.2, panMaxBottom = -.2, panValue = 45 },
    OrcMale        = { panMaxLeft = -.7, panMaxRight = .8, panMaxTop = 1.2, panMaxBottom = -.3, panValue = 30 },
    OrcFemale      = { panMaxLeft = -.4, panMaxRight = .3, panMaxTop = 1.2, panMaxBottom = -.3, panValue = 37 },
    DwarfMale      = { panMaxLeft = -.4, panMaxRight = .6, panMaxTop = .9,  panMaxBottom = -.2, panValue = 44 },
    DwarfFemale    = { panMaxLeft = -.3, panMaxRight = .3, panMaxTop = .9,  panMaxBottom = -.2, panValue = 47 },
    NightElfMale   = { panMaxLeft = -.5, panMaxRight = .5, panMaxTop = 1.5, panMaxBottom = -.4, panValue = 30 },
    NightElfFemale = { panMaxLeft = -.4, panMaxRight = .4, panMaxTop = 1.4, panMaxBottom = -.4, panValue = 33 },
    ScourgeMale    = { panMaxLeft = -.4, panMaxRight = .4, panMaxTop = 1.1, panMaxBottom = -.3, panValue = 35 },
    ScourgeFemale  = { panMaxLeft = -.3, panMaxRight = .4, panMaxTop = 1.1, panMaxBottom = -.3, panValue = 36 },
    TaurenMale     = { panMaxLeft = -.7, panMaxRight = .9, panMaxTop = 1.1, panMaxBottom = -.5, panValue = 31 },
    TaurenFemale   = { panMaxLeft = -.5, panMaxRight = .6, panMaxTop = 1.3, panMaxBottom = -.4, panValue = 32 },
    GnomeMale      = { panMaxLeft = -.3, panMaxRight = .3, panMaxTop = .5,  panMaxBottom = -.2, panValue = 52 },
    GnomeFemale    = { panMaxLeft = -.3, panMaxRight = .3, panMaxTop = .5,  panMaxBottom = -.2, panValue = 60 },
    TrollMale      = { panMaxLeft = -.5, panMaxRight = .6, panMaxTop = 1.3, panMaxBottom = -.4, panValue = 27 },
    TrollFemale    = { panMaxLeft = -.4, panMaxRight = .4, panMaxTop = 1.5, panMaxBottom = -.4, panValue = 31 },
    GoblinMale     = { panMaxLeft = -.3, panMaxRight = .4, panMaxTop = .7,  panMaxBottom = -.2, panValue = 43 },
    GoblinFemale   = { panMaxLeft = -.3, panMaxRight = .3, panMaxTop = .7,  panMaxBottom = -.3, panValue = 43 },
    BloodElfMale   = { panMaxLeft = -.5, panMaxRight = .4, panMaxTop = 1.3, panMaxBottom = -.3, panValue = 36 },
    BloodElfFemale = { panMaxLeft = -.3, panMaxRight = .2, panMaxTop = 1.2, panMaxBottom = -.3, panValue = 38 },
  }

  -- the state of each frame's controls is pfUI's own (a table here), not fields on the frame: on
  -- 1.14 Blizzard's model code keeps its own `panning`, `rotation`, `zoom` on the same frames
  local state = setmetatable({}, { __mode = "k" })

  local function OnUpdate()
    local s = state[this]
    if not s then return end
    if s.rotating then
      local x = GetCursorPosition()
      s.rotation = s.rotation + (x - s.cursorX) * .025
      s.cursorX = x
      this:SetRotation(s.rotation, false)
    elseif s.panning then
      local settings = s.panning
      local x, y = GetCursorPosition()
      local scale = UIParent:GetEffectiveScale()
      local modelScale = this:GetModelScale()
      -- moves the model with the cursor at any zoom (4.3.4's formula)
      local ratio = settings.panValue * 2 ^ ((1 + s.zoom) * 2) * scale / modelScale
      local bound = scale * modelScale
      this:SetPosition(s.panX,
        Clamp(s.panY + (x - s.cursorX) / ratio, settings.panMaxLeft * bound, settings.panMaxRight * bound),
        Clamp(s.panZ + (y - s.cursorY) / ratio, settings.panMaxBottom * bound, settings.panMaxTop * bound))
    end
  end

  local function OnMouseDown()
    local s = state[this]
    s.cursorX, s.cursorY = GetCursorPosition()
    if arg1 == "LeftButton" then
      s.rotating = true
      s.rotation = this.GetFacing and this:GetFacing() or s.rotation or 0
    elseif arg1 == "RightButton" then
      local _, race = UnitRace("player")
      s.panning = PAN_SETTINGS[race .. (UnitSex("player") == 2 and "Male" or "Female")]
      s.panX, s.panY, s.panZ = this:GetPosition()
    end
  end

  local function OnMouseUp()
    local s = state[this]
    s.rotating, s.panning = nil, nil
  end

  local function OnMouseWheel()
    local s = state[this]
    s.zoom = Clamp(s.zoom + arg1 * ZOOM_STEP, 0, MAX_ZOOM)
    this:SetPortraitZoom(s.zoom)
  end

  local function OnShow()
    local s = state[this]
    s.zoom = 0
    this:SetPortraitZoom(0)
    this:SetPosition(0, 0, 0)
  end

  function pfUI.api.EnableModelControls(frame)
    if not frame or state[frame] then return end
    -- 1.14: a model with Blizzard's own controls keeps them (pfUI's on top would turn it twice and
    -- fight over the camera). Blizzard's character and inspect models turn with a drag but have no
    -- wheel zoom on 1.14.2 (no OnMouseWheel): only pfUI's zoom is added to those (reported in game:
    -- zoom was gone since build 49)
    if pfUI_Compat114 and frame:GetScript("OnMouseDown") then
      if frame:GetScript("OnMouseWheel") then return end
      state[frame] = { zoom = 0, rotation = 0 }
      frame:EnableMouseWheel(true)
      frame:HookScript("OnMouseWheel", pfScript("OnMouseWheel", OnMouseWheel))
      frame:HookScript("OnShow", pfScript("OnShow", function()
        local s = state[this]
        s.zoom = 0
        this:SetPortraitZoom(0)
      end))
      return
    end
    state[frame] = { zoom = 0, rotation = 0 }
    frame:EnableMouse(true)
    frame:EnableMouseWheel(true)
    frame:HookScript("OnUpdate", pfScript("OnUpdate", OnUpdate))
    frame:HookScript("OnMouseDown", pfScript("OnMouseDown", OnMouseDown))
    frame:HookScript("OnMouseUp", pfScript("OnMouseUp", OnMouseUp))
    frame:HookScript("OnMouseWheel", pfScript("OnMouseWheel", OnMouseWheel))
    frame:HookScript("OnShow", pfScript("OnShow", OnShow))
  end
end

local function SetHighlightEnter()
  if this.locked then return end
  (this.backdrop or this):SetBackdropBorderColor(this.cr,this.cg,this.cb,(this.ca or 1))
end

local function SetHighlightLeave()
  if this.locked then return end
  (this.backdrop or this):SetBackdropBorderColor(this.rr,this.rg,this.rb,(this.ra or 1))
end

function pfUI.api.SetHighlight(frame, cr, cg, cb)
  if not frame then return end
  if not cr or not cg or not cb then
    cr, cg, cb = pfUI.api.GetHighlightColor()
  end

  frame.cr, frame.cg, frame.cb = cr, cg, cb, ca
  frame.rr, frame.rg, frame.rb, frame.ra = GetStringColor(pfUI_config.appearance.border.color)

  if not frame.pfEnterLeave then
    frame:HookScript("OnEnter", pfScript("OnEnter", SetHighlightEnter), LE_SCRIPT_BINDING_TYPE_INTRINSIC_POSTCALL)
    frame:HookScript("OnLeave", pfScript("OnLeave", SetHighlightLeave), LE_SCRIPT_BINDING_TYPE_INTRINSIC_POSTCALL)
    frame.pfEnterLeave = true
  end
end

function pfUI.api.HandleIcon(frame, icon)
  if not frame or not icon then return end

  SetAllPointsOffset(icon, frame, 3)
  icon:SetTexCoord(.08, .92, .08, .92)
end

-- [ Skin Button ]
-- Applies pfUI skin to buttons:
-- 'button'            [frame/string]  the button that should be skinned.
-- 'cr'                [int]           mouseover color (red), defaults to classcolor.
-- 'cg'                [int]           mouseover color (green), defaults to classcolor.
-- 'cb'                [int]           mouseover color (blue), defaults to classcolor.
-- 'icon'              [texture]       the button icon that should be skinned.
-- 'disableHighlight'  [bool]          disable mouseover highlight.
function pfUI.api.SkinButton(button, cr, cg, cb, icon, disableHighlight)
  local b = _G[button]
  if not b then b = button end
  if not b then return end
  if not cr or not cg or not cb then
    cr, cg, cb = pfUI.api.GetHighlightColor()
  end
  -- art first, backdrop second: on 1.14 the backdrop's fill is a texture called "Center" on the
  -- button itself, and hiding the art afterwards made every skinned button transparent
  if not icon then pfUI.api.HideButtonArt(b) end
  -- a text button (UIPanelButtonTemplate: Left / Middle / Right) has no other art of its own:
  -- extra textures are decoration Blizzard put on it, like the auction house's dividers between
  -- Bid / Buyout / Close (unnamed, outside the button). Before the backdrop: its textures become
  -- the button's regions too on 1.14.
  if not icon and b.Left and b.Middle and b.Right then
    local keep = { [b:GetNormalTexture() or 0] = true, [b:GetPushedTexture() or 0] = true,
      [b:GetHighlightTexture() or 0] = true, [b:GetDisabledTexture() or 0] = true }
    for _, region in ipairs({ b:GetRegions() }) do
      if region.GetObjectType and region:GetObjectType() == "Texture" and not keep[region] then region:SetAlpha(0) end
    end
  end
  pfUI.api.CreateBackdrop(b, nil, true)
  if b.backdropInfo and type(b.Center) == "table" and b.Center.SetAlpha then b.Center:SetAlpha(1) end
  -- 1.14 MagicButtons (the button rows at the bottom of windows) draw a divider between buttons
  for _, key in ipairs({ "LeftSeparator", "RightSeparator" }) do
    local sep = b[key]
    if type(sep) == "table" and sep.SetAlpha then sep:SetAlpha(0) end
  end
  b:SetNormalTexture("")
  b:SetHighlightTexture("")
  b:SetPushedTexture("")
  b:SetDisabledTexture("")

  if b.SetCheckedTexture and b:GetCheckedTexture() then
    b:GetCheckedTexture():SetColorTexture(cr, cg, cb, .25)
  end

  if not disableHighlight then
    SetHighlight(b, cr, cg, cb)
  end

  if icon then
    HandleIcon(b, icon)
    b:SetPushedTexture(nil)
  end

  b:SetFont(pfUI.font_default, pfUI_config.global.font_size, "OUTLINE")

  -- a disabled button looks disabled: its text grey while the game has it off (Continue on a quest
  -- whose items are missing looked clickable), its own colour again when it is turned back on
  local text = b.GetFontString and b:GetFontString()
  if text and b.IsEnabled then
    local tr, tg, tb, ta = text:GetTextColor()
    -- (read off a button that is off already, that is the grey: the normal colour is then white)
    if not b:IsEnabled() then tr, tg, tb, ta = 1, 1, 1, 1 end
    local function ShowState()
      if b:IsEnabled() then text:SetTextColor(tr, tg, tb, ta) else text:SetTextColor(.5, .5, .5, 1) end
    end
    Reapply(b, "Disable", ShowState)
    Reapply(b, "Enable", ShowState)
    Reapply(b, "SetEnabled", ShowState)
    ShowState()
  end

  -- the highlight follows Lock/UnlockHighlight (Blizzard's calls included) through hooks:
  -- replacing the methods would taint every Blizzard button skinned here
  Reapply(b, "LockHighlight", function()
    b:SetBackdropBorderColor(cr,cg,cb,1)
    b.locked = true
  end)

  Reapply(b, "UnlockHighlight", function()
    if not MouseIsOverHitRect(b) then
      b:SetBackdropBorderColor(GetStringColor(pfUI_config.appearance.border.color))
    end
    b.locked = false
  end)
end

-- [ SkinTooltip ]
-- A tooltip in pfUI's look: 1.14's own border (a NineSlice or a backdrop) hidden, now and at each
-- show, and pfUI's backdrop and shadow. Once per tooltip.
-- 'tooltip'    [frame]         the tooltip (GameTooltipTemplate)
local skinnedTooltips = setmetatable({}, { __mode = "k" })
local function HideTooltipBorder(t)
  if t.NineSlice and t.NineSlice.SetAlpha then t.NineSlice:SetAlpha(0) end
  if t.SetBackdrop and t.GetBackdrop and t:GetBackdrop() then t:SetBackdrop(nil) end
end
function pfUI.api.SkinTooltip(tooltip)
  if not tooltip or skinnedTooltips[tooltip] then return end
  skinnedTooltips[tooltip] = true
  HideTooltipBorder(tooltip)
  pfUI.api.CreateBackdrop(tooltip, nil, nil, tonumber(pfUI_config.tooltip.alpha))
  pfUI.api.CreateBackdropShadow(tooltip)
  tooltip:HookScript("OnShow", pfScript("OnShow", function() HideTooltipBorder(tooltip) end))
end

-- [ HidePortrait ]
-- Hides a window's round portrait, whatever 1.14 calls it: a <name>Portrait texture, .portrait,
-- .PortraitContainer or .PortraitFrame. Blizzard sets a new picture on each show; it stays
-- invisible (alpha 0, nothing replaced).
function pfUI.api.HidePortrait(frame)
  if not frame then return end
  local name = frame.GetName and frame:GetName()
  for _, part in ipairs({ name and _G[name .. "Portrait"], name and _G[name .. "PortraitFrame"],
    frame.portrait, frame.PortraitContainer, frame.PortraitFrame }) do
    if type(part) == "table" and part.SetAlpha then part:SetAlpha(0) end
  end
end

-- [ Skin Button Frame ]
-- The 1.14 windows built on ButtonFrameTemplate / PortraitFrameTemplate (Chat Channels, Time
-- Manager, Communities, ...): their art (NineSlice border, portrait, title background, inset) is
-- made see-through, the window gets pfUI's backdrop and its close button pfUI's look.
-- Blizzard re-shows parts of that art; it stays invisible since only its alpha is changed.
-- 'frame'      [frame]         the window
-- 'alpha'      [number]        backdrop alpha (default .75)
-- return:      [frame]         the window's backdrop
local skinnedButtonFrames = setmetatable({}, { __mode = "k" })
function pfUI.api.SkinButtonFrame(frame, alpha)
  if not frame or skinnedButtonFrames[frame] then return frame and frame.backdrop end
  skinnedButtonFrames[frame] = true
  local name = frame.GetName and frame:GetName()

  local function Clear(f)
    if type(f) ~= "table" or not f.GetRegions then return end
    for _, region in ipairs({ f:GetRegions() }) do
      if region.GetObjectType and region:GetObjectType() == "Texture" then region:SetAlpha(0) end
    end
    if f.NineSlice and f.NineSlice.SetAlpha then f.NineSlice:SetAlpha(0) end
  end

  -- the art first: on 1.14 pfUI's backdrop textures become regions of the frame as well
  Clear(frame)
  for _, key in ipairs({ "NineSlice", "Bg", "TopTileStreaks", "Icon", "portrait", "PortraitContainer",
    "PortraitFrame", "TitleBg", "TopBorder" }) do
    local child = frame[key]
    if type(child) == "table" and child.SetAlpha then child:SetAlpha(0) end
  end
  pfUI.api.HidePortrait(frame)
  local inset = frame.Inset or (name and _G[name .. "Inset"])
  if inset then Clear(inset) end

  CreateBackdrop(frame, nil, nil, alpha or .75)
  CreateBackdropShadow(frame)
  if frame.backdrop then
    frame.backdrop:SetPoint("TOPLEFT", 0, 0)
    frame.backdrop:SetPoint("BOTTOMRIGHT", 0, 0)
  end

  local close = frame.CloseButton or (name and _G[name .. "CloseButton"])
  if close then SkinCloseButton(close, frame.backdrop or frame, -6, -6) end
  -- the title: Blizzard's template sets it off to the right, beside the portrait pfUI hides
  local title = frame.TitleText or (frame.TitleContainer and frame.TitleContainer.TitleText) or (name and _G[name .. "TitleText"])
  if title and title.ClearAllPoints then
    title:ClearAllPoints()
    title:SetPoint("TOP", frame, "TOP", 0, -6)
  end
  return frame.backdrop
end

-- [ LayoutTabRow ]
-- The skinned tabs of a window in one row below its backdrop, a small gap between them (Blizzard
-- overlaps its tabs, which its slanted art hides; pfUI's boxes would show it).
-- 'window'   the window (its .backdrop is used when it has one)
-- '...'      the tabs, left to right
function pfUI.api.LayoutTabRow(window, ...)
  local rawborder, border = GetBorderSize()
  local bpad = rawborder > 1 and border - GetPerfectPixel() or GetPerfectPixel()
  local anchor = window.backdrop or window
  local last
  for i = 1, select("#", ...) do
    local tab = select(i, ...)
    if tab then
      tab:ClearAllPoints()
      if last then
        tab:SetPoint("LEFT", last, "RIGHT", border * 2 + 1, 0)
      else
        tab:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", bpad, -(border + (border == 1 and 1 or 2)))
      end
      last = tab
    end
  end
end

-- [ GetCloseButton ]
local closeArt
local foundClose = setmetatable({}, { __mode = "k" })
-- A window's close button: its CloseButton key, the one named after it, or (1.14 makes some
-- without a name, e.g. Looking For Group) the child button with Blizzard's close button art.
function pfUI.api.GetCloseButton(frame)
  if not frame then return nil end
  local name = frame.GetName and frame:GetName()
  local close = frame.CloseButton or (name and _G[name .. "CloseButton"])
  if close then return close end
  -- (remembered: once skinned, the art that identified it is gone)
  if foundClose[frame] then return foundClose[frame] end
  -- what the close button art reads as on this client (a path or a file ID): from a hidden
  -- button pfUI makes once from Blizzard's template
  if closeArt == nil then
    local probe = CreateFrame("Button", nil, UIParent, "UIPanelCloseButton")
    probe:Hide()
    local tex = probe:GetNormalTexture()
    closeArt = tex and tex:GetTexture() or false
  end
  if not closeArt then return nil end
  for _, child in ipairs({ frame:GetChildren() }) do
    if child.GetObjectType and child:GetObjectType() == "Button" and child.GetNormalTexture then
      local tex = child:GetNormalTexture()
      if tex and tex.GetTexture and tex:GetTexture() == closeArt then
        foundClose[frame] = child
        return child
      end
    end
  end
end

-- [ SkinWindowArt ]
-- The art 1.14 adds inside its rebuilt windows (mail, merchant, trade, auction house), found by
-- structure, not by file (1.14 reports the art set in XML as file numbers): InsetFrameTemplate
-- frames (named ...Inset: marble and a carved border) and money frame backgrounds
-- (...MoneyBg) go, and the window's controls get pfUI's look (SkinControls). Safe to call again.
-- 'window'     [frame]         the window
local skinnedInsets = setmetatable({}, { __mode = "k" })
function pfUI.api.SkinWindowArt(window, depth)
  depth = depth or 0
  if not window or depth > 8 or not window.GetChildren then return end
  for _, child in ipairs({ window:GetChildren() }) do
    local name = child.GetName and child:GetName() or ""
    if (name:find("Inset$") or name:find("MoneyBg$")) and not skinnedInsets[child] then
      skinnedInsets[child] = true
      for _, region in ipairs({ child:GetRegions() }) do
        if region.GetObjectType and region:GetObjectType() == "Texture" then region:SetAlpha(0) end
      end
      if child.NineSlice and child.NineSlice.SetAlpha then child.NineSlice:SetAlpha(0) end
      -- (no box of its own: what sits in the inset, item rows and money boxes, has one, and a
      -- box around them drew frames inside frames)
    end
    pfUI.api.SkinWindowArt(child, depth + 1)
  end
  if depth == 0 then pfUI.api.SkinControls(window) end
end

-- [ Skin Window ]
-- A Blizzard window's pfUI backdrop. The 1.12 windows' art has transparent margins, so their
-- backdrop sits 'left', 'top', 'right', 'bottom' px inside the frame (and so does the hit rect).
-- On 1.14 several windows (Mail, Merchant, Trade, ...) are built on ButtonFrameTemplate, which has
-- no margins: those get the shared ButtonFrameTemplate skin, the backdrop on the frame itself.
-- returns the backdrop
-- ('hide': the 1.12 path hides the art instead of clearing it, see StripTextures)
function pfUI.api.SkinWindow(frame, left, top, right, bottom, alpha, hide)
  if not frame then return end
  if pfUI_Compat114 and (frame.NineSlice or frame.PortraitContainer or frame.Inset or frame.TitleBg) then
    return pfUI.api.SkinButtonFrame(frame, alpha or .75)
  end
  StripTextures(frame, hide)
  CreateBackdrop(frame, nil, nil, alpha or .75)
  CreateBackdropShadow(frame)
  frame.backdrop:SetPoint("TOPLEFT", left, -top)
  frame.backdrop:SetPoint("BOTTOMRIGHT", -right, bottom)
  frame:SetHitRectInsets(left, right, top, bottom)
  return frame.backdrop
end

-- [ Skin Controls ]
-- Gives the standard controls inside a panel pfUI's look: check boxes, sliders, drop downs,
-- panel buttons and scroll bars, found by walking its children. For panels that Blizzard or other
-- addons fill (the options windows, key bindings, ...). Each control is styled once; protected
-- frames are left alone; call it again when a panel may have grown.
-- 'frame'      [frame]         the panel
local skinnedControls = setmetatable({}, { __mode = "k" })
-- a frame SkinControls leaves alone, its children too (skinned by its own skin: the shop's cards,
-- whose piece names looked like a drop down's to the search)
function pfUI.api.SkipControls(frame) if frame then skinnedControls[frame] = "skip" end end
function pfUI.api.SkinControls(frame, depth)
  depth = depth or 0
  if not frame or depth > 8 or not frame.GetChildren then return end
  for _, child in ipairs({ frame:GetChildren() }) do
    if not skinnedControls[child] and not (child.IsForbidden and child:IsForbidden())
      and not (child.IsProtected and child:IsProtected()) then
      local name = child:GetName()
      local kind = child:GetObjectType()
      local done = true
      -- a control pfUI already styled (a tab, a drop down, a check box: they carry a pfUI box) is
      -- left as it is: styling it again draws a second border around it
      if rawget(child, "backdrop") then
        -- (nothing to do)
      -- a Blizzard group box (OptionsBoxTemplate: the tooltip's rounded border around "Display",
      -- "Graphics Quality", ...): its border and fill turn transparent, a pfUI box takes their place
      elseif kind == "Frame" and type(rawget(child, "backdropInfo")) == "table"
        and type(child.backdropInfo.edgeFile) == "string" and not child.backdropInfo.edgeFile:find("pfUI")
        and not child.backdropInfo.edgeFile:upper():find("WHITE8X8") and child.SetBackdropBorderColor then
        child:SetBackdropBorderColor(0, 0, 0, 0)
        child:SetBackdropColor(0, 0, 0, 0)
        CreateBackdrop(child, nil, nil, .35)
      -- the same box drawn the 1.14.2 way: TooltipBackdropTemplate's NineSlice border (the option
      -- panels' "Display" box, Key Bindings' list, ...)
      elseif kind == "Frame" and type(rawget(child, "NineSlice")) == "table" and type(rawget(child, "layoutType")) == "string" then
        child.NineSlice:SetAlpha(0)
        CreateBackdrop(child, nil, nil, .35)
      -- a UIDropDownMenuTemplate frame (Frame or Button) has its arrow button and text as named children
      elseif (kind == "Frame" or kind == "Button") and name and _G[name .. "Button"] and _G[name .. "Text"]
        and (_G[name .. "Left"] or child.Left) then
        SkinDropDown(child)
      elseif kind == "CheckButton" and child.GetCheckedTexture and child:GetCheckedTexture()
        and (child:GetWidth() or 0) <= 40 then
        SkinCheckbox(child)
      elseif kind == "Slider" and name and name:find("ScrollBar$") then
        SkinScrollbar(child)
      elseif kind == "Slider" then
        SkinSlider(child)
      -- UIPanelButtonTemplate: its Left / Middle / Right art pieces (parent keys on 1.14, names on 1.12)
      elseif kind == "Button" and (child.Left or (name and _G[name .. "Left"]))
        and (child.Middle or (name and _G[name .. "Middle"])) and (child.Right or (name and _G[name .. "Right"])) then
        SkinButton(child)
      -- InputBoxTemplate: its Left / Middle / Right border slices (Common-Input-Border; parent keys
      -- on 1.14, names on 1.12) give way to a pfUI box
      elseif kind == "EditBox" and (child.Left or (name and _G[name .. "Left"]))
        and (child.Middle or (name and _G[name .. "Middle"])) and (child.Right or (name and _G[name .. "Right"])) then
        pfUI.api.HideButtonArt(child)
        -- the box reaches 5 px left of the text, as Blizzard's art does (the edit box's own area
        -- starts where the text starts)
        pfUI.api.CreateBackdrop(child)
        child.backdrop:ClearAllPoints()
        child.backdrop:SetPoint("TOPLEFT", child, "TOPLEFT", -5, 1)
        child.backdrop:SetPoint("BOTTOMRIGHT", child, "BOTTOMRIGHT", 1, -1)
      else
        done = false
      end
      if done then skinnedControls[child] = true end
      pfUI.api.SkinControls(child, depth + 1)
    end
  end
end

-- [ Skin Collapse Button ]
-- Applies pfUI skin to collapse/expand buttons:
-- 'button'   [frame/string]  the button that should be skinned. It can be
--                            unnamed, as the pooled rows of a ScrollBox are.
-- (the +/- box is kept here, not on the button: a field on a Blizzard row replaced the game's
-- own one of that name, and RavenCraft's recipe list stopped filling halfway)
local collapseIcons = setmetatable({}, { __mode = "k" })
function pfUI.api.GetCollapseIcon(button) return collapseIcons[button] end
function pfUI.api.SkinCollapseButton(button, all)
  local b = _G[button]
  if not b then b = button end
  if not b then return end
  local name = b:GetName() and b:GetName() .. "CollapseButton"
  local size = 10

  local icon = collapseIcons[b] or (name and _G[name]) or CreateFrame("Button", name, b)
  local fresh = not collapseIcons[b]
  collapseIcons[b] = icon
  if all then size = 14 end
  icon:SetSize(size, size)
  if pfUI_Compat114 then
    -- inside its row whatever the border size: centred, a border's width in from the left (with
    -- thick borders, 2 px up reached into the row above)
    local _, border = GetBorderSize()
    icon:SetPoint("LEFT", border + 1, 0)
  else
    icon:SetPoint("LEFT", 2, 2)
  end
  if not fresh then return icon end
  CreateBackdrop(icon)
  icon:EnableMouse(false)
  icon.text = icon:CreateFontString(nil, "OVERLAY")
  icon.text:SetFontObject(GameFontWhite)
  icon.text:SetPoint("CENTER", -1, 0)
  -- Blizzard sets a plus or minus texture on every update: show the matching text instead
  local function UpdateCollapse(self, tex)
    local normal = self:GetNormalTexture()
    if normal then normal:SetAlpha(0) end
    if type(tex) ~= "string" or tex == "" then
      icon:Hide()
    else
      icon.text:SetText(strfind(tex, "MinusButton") and "-" or "+")
      icon:Show()
    end
  end
  local current = b:GetNormalTexture() and b:GetNormalTexture():GetTexture()
  UpdateCollapse(b, type(current) == "string" and current or nil)
  Reapply(b, "SetNormalTexture", UpdateCollapse)

  local highlight = b:GetName() and _G[b:GetName().."Highlight"]
  if highlight then KillTexture(highlight) end
  return icon
end

-- [ Skin Rotate Button]
-- Applies pfUI skin to rotation buttons like in character pane:
-- 'button'     [frame/string]  the button that should be skinned.
function pfUI.api.SkinRotateButton(button)
  pfUI.api.CreateBackdrop(button)

  local cr, cg, cb = pfUI.api.GetHighlightColor()

  local btnW, btnH = button:GetSize()
  button:SetSize(btnW - 18, btnH - 18)

  button:GetNormalTexture():SetTexCoord(0.3, 0.29, 0.3, 0.65, 0.69, 0.29, 0.69, 0.65)
  button:GetPushedTexture():SetTexCoord(0.3, 0.29, 0.3, 0.65, 0.69, 0.29, 0.69, 0.65)

  button:GetHighlightTexture():SetColorTexture(cr, cg, cb, .25)

  button:GetPushedTexture():SetAllPoints(button:GetNormalTexture())
  button:GetHighlightTexture():SetAllPoints(button:GetNormalTexture())
end

-- [ Skin Close Button ]
-- Applies pfUI close skin to buttons and can also be positioned
-- 'button'      [frame]    the button that should be skinned.
-- 'parentFrame' [frame]    will anchor to the top right of the parent.
-- 'offsetX'     [integer]  offsets the button horizontally
-- 'offsetY'     [integer]  offsets the button vertically
function pfUI.api.SkinCloseButton(button, parentFrame, offsetX, offsetY)
  if not button then return end

  SkinButton(button, 1, .25, .25)

  button:SetSize(15, 15)

  if parentFrame then
    button:ClearAllPoints()
    button:SetPoint("TOPRIGHT", parentFrame, "TOPRIGHT", offsetX, offsetY)
  end

  button.texture = button:CreateTexture("pfQuestionDialogCloseTex")
  button.texture:SetTexture(pfUI.media["img:close"])
  button.texture:ClearAllPoints()
  button.texture:SetAllPoints(button)
  button.texture:SetVertexColor(1,.25,.25,1)
end

-- self: Blizzard buttons reached through a parentKey are not wrapped, so `this` is not set for them
local function ArrowButtonOnEnable(self)
  self = self or this
  if self and self.icon then self.icon:SetVertexColor(.8,.8,.8,1) end
end

local function ArrowButtonOnDisable(self)
  self = self or this
  if self and self.icon then self.icon:SetVertexColor(.2,.2,.2,1) end
end

function pfUI.api.SkinArrowButton(button, dir, size)
  if not button then return end

  SkinButton(button)

  button:SetHitRectInsets(-3,-3,-3,-3)

  button:SetNormalTexture(nil)
  button:SetPushedTexture(nil)
  button:SetHighlightTexture(nil)
  button:SetDisabledTexture(nil)
  -- 1.14 scroll buttons keep their state art in keyed textures
  for _, key in ipairs({ "Normal", "Pushed", "Disabled", "Highlight" }) do
    local tex = button[key]
    if type(tex) == "table" and tex.SetAlpha then tex:SetAlpha(0) end
  end

  if size then
    button:SetSize(size, size)
  end

  if not button.icon then
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetAlpha(.8)
    SetAllPointsOffset(button.icon, button, 3)
  end

  button.icon:SetTexture(pfUI.media["img:"..dir])

  -- the icon dims while the button is disabled
  if not button.pfArrowHooked then
    button:HookScript("OnEnable", pfScript("OnEnable", ArrowButtonOnEnable))
    button:HookScript("OnDisable", pfScript("OnDisable", ArrowButtonOnDisable))
    button.pfArrowHooked = true
  end

  if button:IsEnabled() then
    button.icon:SetVertexColor(.8,.8,.8,1)
  else
    button.icon:SetVertexColor(.2,.2,.2,1)
  end
end

-- [ SmoothScroll ]
-- 1.14: a Blizzard scroll frame glides to where the mouse wheel sends it, like pfUI's config
-- window (a ScrollBox), instead of jumping half its height at once. Blizzard's wheel step runs
-- unchanged; right after it (a hook) the bar is put back where it was and moved to the new spot
-- over a few frames. Wheel turns made while it moves add up. Dragging the thumb or Blizzard
-- setting the position itself stops the glide.
-- Row lists too (FauxScrollFrame: Who, Friends, guild, quest log, ...): they can only show whole
-- rows, so they step through the rows one by one over the glide instead of jumping several at once
-- (asked for in game: the Who list was jumpy). Their own handler then sets the list's row offset
-- from pfUI's glide: those lists are not secure (nothing they do is protected), so the offset that
-- carries pfUI's taint is harmless there. A protected frame is left alone.
-- 'scroll'  the ScrollFrame
-- 'bar'     its scroll bar (the Slider)
local smooth
function pfUI.api.SmoothScroll(scroll, bar)
  if not pfUI_Compat114 or not scroll or not bar then return end
  if not scroll.GetObjectType or scroll:GetObjectType() ~= "ScrollFrame" then return end
  if scroll.IsProtected and scroll:IsProtected() then return end

  if not smooth then
    smooth = { states = setmetatable({}, { __mode = "k" }), active = {} }
    smooth.driver = CreateFrame("Frame")
    smooth.driver:Hide()
    smooth.driver:SetScript("OnUpdate", pfScript("OnUpdate", function(self, elapsed)
      local busy
      for b, st in pairs(smooth.active) do
        local cur = b:GetValue() or 0
        local diff = (st.target or cur) - cur
        -- a row list's bar snaps to whole rows (its value step): a smaller move is put back at
        -- once, and the glide stalled short of the start and the end. Such a bar moves at
        -- least a row at a time.
        local rowStep = b.GetValueStep and b:GetValueStep() or 0
        local done = math.max(.5, rowStep > 0 and rowStep / 2 or 0)
        st.moving = true
        if not st.target or math.abs(diff) < done or not b:IsVisible() then
          if st.target then b:SetValue(st.target) end
          st.target = nil
          smooth.active[b] = nil
        else
          -- (about a tenth of a second to get there, slowing down at the end)
          local move = diff * math.min(1, (elapsed or 0) * 14)
          if rowStep > 0 and math.abs(move) < rowStep then
            move = math.min(math.abs(diff), rowStep) * (diff > 0 and 1 or -1)
          end
          b:SetValue(cur + move)
          busy = true
        end
        st.moving = nil
      end
      if not busy then self:Hide() end
    end))
  end
  if smooth.states[bar] then return end
  local st = { current = bar:GetValue() or 0, before = bar:GetValue() or 0 }
  smooth.states[bar] = st

  bar:HookScript("OnValueChanged", pfScript("OnValueChanged", function(_, value)
    -- (Blizzard sets the same value twice per step: the bar, then ScrollFrame_OnVerticalScroll
    -- sets it again; only a real change moves 'before')
    if value == st.current then return end
    st.before, st.current = st.current, value
    st.changedAt = GetTime()
    if not st.moving then
      -- someone else moved it (Blizzard's wheel step, a drag): keep where a glide was going,
      -- for the wheel hook below, and stop the glide
      st.pending, st.target = st.target, nil
      smooth.active[bar] = nil
    end
  end))

  scroll:HookScript("OnMouseWheel", pfScript("OnMouseWheel", function()
    -- (nothing changed this frame: the bar was already at its end)
    if st.changedAt ~= GetTime() then return end
    local now = bar:GetValue() or 0
    local step = now - st.before
    if step == 0 then return end
    local low, high = bar:GetMinMaxValues()
    -- (the glide's destination only if it was cut short by this very wheel step)
    local base = st.before
    if st.pending and st.changedAt == GetTime() then base = st.pending end
    local target = base + step
    target = math.max(low or 0, math.min(high or target, target))
    st.pending = nil
    st.moving = true
    bar:SetValue(st.before)
    st.moving = nil
    st.target = target
    smooth.active[bar] = st
    smooth.driver:Show()
  end))
end

function pfUI.api.SkinScrollbar(frame, always)
  local parent = frame:GetParent()
  local name = frame:GetName()
  local up = _G[name .. "ScrollUpButton"]
  local down = _G[name .. "ScrollDownButton"]
  local thumb = frame:GetThumbTexture()

  pfUI.api.SkinArrowButton(up, "up")
  pfUI.api.SkinArrowButton(down, "down")

  if not frame.bg then
    frame.bg = CreateFrame("Frame", nil, frame)
    frame.bg:SetPoint("TOPLEFT", up, "BOTTOMLEFT", 0, -3)
    frame.bg:SetPoint("BOTTOMRIGHT", down, "TOPRIGHT", 0, 3)
    CreateBackdrop(frame.bg, nil, true)
  end

  if not frame.thumb then
    thumb:SetTexture(nil)
    frame.thumb = frame.bg:CreateTexture(nil, "ARTWORK")
    frame.thumb:SetColorTexture(.8,.8,.8,.8)
    -- top and bottom follow Blizzard's thumb; the width is the track's (1.14's thumb texture
    -- is wider than the track, so a thumb sized from it stuck out on both sides)
    frame.thumb:SetPoint("TOP", thumb, "TOP", 0, -4)
    frame.thumb:SetPoint("BOTTOM", thumb, "BOTTOM", 0, 4)
    local function FitThumb()
      local w = frame.bg:GetWidth()
      -- (the slim 1.14 bar: the thumb fills the track inside its 1 px border, 7 px like the
      -- config window's own bar; the classic bar keeps 2 px of track either side)
      local inset = frame.pfSlim and 2 or 4
      if w and w > inset then frame.thumb:SetWidth(w - inset) end
    end
    frame.bg:HookScript("OnSizeChanged", pfScript("OnSizeChanged", FitThumb))
    FitThumb()
  end

  -- 1.14: the slim bar of pfUI's own config window: a thin track the height of the bar, a thumb in
  -- pfUI's accent colour, no arrow buttons (the wheel and dragging scroll it)
  if pfUI_Compat114 and not frame.pfSlim then
    frame.pfSlim = true
    for _, b in pairs({ up, down }) do
      if b then b:SetAlpha(0); b:EnableMouse(false) end
    end
    -- (the bar reaches where the arrows were, so its thumb goes to both ends of the list: the
    -- arrows hang above and below the bar, and the bar itself is where the thumb travels)
    local function Grow(button, sign)
      if not button or not button.GetHeight then return end
      local h = button:GetHeight() or 0
      if h <= 0 then return end
      local points = {}
      for i = 1, frame:GetNumPoints() do points[i] = { frame:GetPoint(i) } end
      local moved
      for _, p in ipairs(points) do
        if (sign > 0 and p[1]:find("^TOP")) or (sign < 0 and p[1]:find("^BOTTOM")) then
          p[5] = (p[5] or 0) + sign * h
          moved = true
        end
      end
      if moved then
        frame:ClearAllPoints()
        for _, p in ipairs(points) do frame:SetPoint(p[1], p[2], p[3], p[4], p[5]) end
      end
    end
    if up and up:GetParent() == frame then Grow(up, 1) end
    if down and down:GetParent() == frame then Grow(down, -1) end
    frame.bg:ClearAllPoints()
    frame.bg:SetPoint("TOP", frame, "TOP", 0, 0)
    frame.bg:SetPoint("BOTTOM", frame, "BOTTOM", 0, 0)
    -- the thumb as tall as the game's (its texture's padding was left out: a gap at each end)
    frame.thumb:ClearAllPoints()
    frame.thumb:SetPoint("TOP", thumb, "TOP", 0, 0)
    frame.thumb:SetPoint("BOTTOM", thumb, "BOTTOM", 0, 0)
    -- (General > Appearance > Scroll Bar Width: the thumb's width; the track is a border wider. Read
    -- when the bar is skinned)
    local width = tonumber(pfUI_config.appearance.scrollbar and pfUI_config.appearance.scrollbar.width) or 12
    frame.bg:SetWidth(width + 2)
    frame.thumb:SetWidth(width)
    local r, g, b = pfUI.api.GetHighlightColor()
    frame.thumb:SetColorTexture(r, g, b, .8)
    pfUI.api.SmoothScroll(parent, frame)
    -- the window's own track art drawn on the scroll frame itself, beside the bar (the quest, gossip,
    -- macro windows: $parentTop / Middle / Bottom, UI-Character-ScrollBar; some by key): hidden, as
    -- pfUI's track is the bar now (alpha only: Blizzard may set the textures again)
    local pname = parent and parent.GetName and parent:GetName()
    for _, key in ipairs({ "Top", "Middle", "Bottom", "ScrollBarTop", "ScrollBarMiddle", "ScrollBarBottom", "ScrollBarBackground" }) do
      local tex = (pname and _G[pname .. key]) or (parent and rawget(parent, key))
      if type(tex) == "table" and tex.GetObjectType and tex:GetObjectType() == "Texture" then tex:SetAlpha(0) end
    end
  end

  -- always show parent frame
  if always then
    RunNextFrame(function()
      parent:HookScript("OnHide", pfScript("OnHide", function() this:Show() end))
    end)
  end
end

-- [ CenterFrame ]
-- Clears points and centers a frame
-- 'frame'           [frame] the frame that should be centered.
-- 'relativeFrame'   [frame] frame that should be used for centering if not use ui parent.
function pfUI.api.CenterFrame(frame, relativeFrame)
  frame:ClearAllPoints()
  if relativeFrame then
    frame:SetPoint("CENTER", relativeFrame, "CENTER", 0, 0)
  else
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
  end
end

-- [ StripTextures ]
-- Strips all textures off a frame.
-- 'frame'     [frame]   the frame that should be stripped.
-- 'layer'     [string]  texture layer.
function pfUI.api.StripTextures(frame, hide, layer)
  if not frame then return end
  for _,v in ipairs({frame:GetRegions()}) do
    if v.SetTexture then
      local check = true
      if layer and v:GetDrawLayer() ~= layer then check = false end

      if check then
        if hide then
          v:Hide()
        else
          v:SetTexture(nil)
        end
        -- 1.14 art can come from an atlas, and the engine re-shows textures: keep them invisible
        if v.GetAtlas and v:GetAtlas() then v:SetAlpha(0) end
      end
    end
  end
  -- retail-style frames draw their border in child frames
  for _, key in ipairs({ "NineSlice", "Bg", "TopTileStreaks" }) do
    local child = frame[key]
    if type(child) == "table" and child.SetAlpha then child:SetAlpha(0) end
  end
end

-- hides the Blizzard button art (Left/Middle/Right pieces and friends) that 1.14 draws as separate textures
function pfUI.api.HideButtonArt(b)
  local name = b.GetName and b:GetName()
  for _, key in ipairs({ "Left", "Middle", "Right", "LeftDisabled", "MiddleDisabled", "RightDisabled",
    "Center", "TopLeft", "TopRight", "BottomLeft", "BottomRight", "Top", "Bottom", "Background", "Border" }) do
    local t = b[key] or (name and _G[name .. key])
    -- "Center" is the fill of a backdrop that is already on the button: leave it
    if key == "Center" and b.backdropInfo and t == b.Center then t = nil end
    if type(t) == "table" and t.GetObjectType and t:GetObjectType() == "Texture" then
      t:SetTexture(nil)
      t:SetAlpha(0)
    end
  end
end

function pfUI.api.SetAllPointsOffset(frame, parent, offset)
  frame:SetPoint("TOPLEFT", parent, "TOPLEFT", offset, -offset)
  frame:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -offset, offset)
end

function pfUI.api.SkinCheckbox(frame, size)
  if not frame then return end
  -- a radio button (UIRadioButtonTemplate) cuts its art from a sheet of four: its normal texture
  -- does not span the whole file. Its round dot gives way to a filled square in pfUI's colour.
  local normal = frame.GetNormalTexture and frame:GetNormalTexture()
  local _, _, _, _, _, _, right = normal and normal.GetTexCoord and normal:GetTexCoord()
  if right and right < .9 and frame.GetCheckedTexture and frame:GetCheckedTexture() then
    local check = frame:GetCheckedTexture()
    local r, g, b = pfUI.api.GetHighlightColor()
    check:SetColorTexture(r, g, b, .8)
    check:ClearAllPoints()
    check:SetPoint("TOPLEFT", frame, "TOPLEFT", 7, -7)
    check:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -7, 7)
  end
  frame:SetNormalTexture("")
  frame:SetPushedTexture("")
  frame:SetHighlightTexture("")
  if size then
    frame:SetSize(size, size)
  end
  CreateBackdrop(frame)
  SetAllPointsOffset(frame.backdrop, frame, 4)

  if frame.backdrop_border then
    -- make sure the blizzard border doesn't overlap the checkmark
    frame.backdrop_border:SetFrameLevel(frame.backdrop:GetFrameLevel())
  end
end

-- [ FitDropDownText ]
-- Small skinned drop downs (a few characters wide: the alarm clock's hour, minute, AM/PM) put
-- Blizzard's text under pfUI's arrow box. This widens the drop down by 'extra' px and lays the
-- text between its left edge and the arrow, again after each time Blizzard sizes or justifies it.
-- 'frame'  a drop down already skinned with SkinDropDown
-- 'extra'  px added to the width Blizzard gives it (default 10)
local fitDropDowns
function pfUI.api.FitDropDownText(frame, extra)
  if not frame or not frame.backdrop then return end
  fitDropDowns = fitDropDowns or setmetatable({}, { __mode = "k" })
  local name = frame:GetName()
  local text = frame.Text or (name and _G[name .. "Text"])
  local button = frame.Button or (name and _G[name .. "Button"])
  if not text or not button then return end
  local function Fit()
    if fitDropDowns.busy then return end
    fitDropDowns.busy = true
    frame:SetWidth((frame.pfBaseWidth or frame:GetWidth()) + (extra or 10))
    text:ClearAllPoints()
    text:SetPoint("LEFT", frame.backdrop, "LEFT", 4, 0)
    text:SetPoint("RIGHT", button.backdrop or button, "LEFT", -2, 0)
    text:SetJustifyH("CENTER")
    fitDropDowns.busy = nil
  end
  frame.pfBaseWidth = frame:GetWidth()
  fitDropDowns[frame] = Fit
  if not fitDropDowns.hooked then
    fitDropDowns.hooked = true
    hooksecurefunc("UIDropDownMenu_SetWidth", function(f)
      if fitDropDowns[f] then f.pfBaseWidth = f:GetWidth(); fitDropDowns[f]() end
    end)
    hooksecurefunc("UIDropDownMenu_JustifyText", function(f) if fitDropDowns[f] then fitDropDowns[f]() end end)
  end
  Fit()
end

function pfUI.api.SkinDropDown(frame, cr, cg, cb, useSmall)
  if not frame then return end
  StripTextures(frame)
  CreateBackdrop(frame)
  frame.backdrop:SetPoint("TOPLEFT", 15, -1)
  frame.backdrop:SetPoint("BOTTOMRIGHT", -15, 6)

  -- drop downs made by parentKey only (1.14 Communities) have no global name: use the
  -- template's .Button key there
  local name = frame:GetName()
  local button = name and _G[name .. "Button"] or frame.Button
  if not button then return end
  button:SetNormalTexture(nil)
  button:SetPushedTexture(nil)
  button:SetHighlightTexture(nil)
  button:SetDisabledTexture(nil)
  button:SetAllPoints(frame.backdrop)

  CreateBackdrop(button)

  button.backdrop:ClearAllPoints()
  button.backdrop:SetSize(18, 18)
  button.backdrop:SetPoint("RIGHT", frame.backdrop, "RIGHT", -2, 0)

  if not button.icon then
    button.icon = button:CreateTexture(nil, "OVERLAY")
    button.icon:SetTexture(pfUI.media["img:down"])
    button.icon:SetVertexColor(1,.9,.1)
    button.icon:SetAlpha(.8)
    SetAllPointsOffset(button.icon, button.backdrop, 5)
  end

  if not cr or not cg or not cb then
    cr, cg, cb = pfUI.api.GetHighlightColor()
  end

  SetHighlight(button, cr, cg, cb)

  -- (1.14: not measured. Opening a Blizzard drop down from addon code taints DropDownList1,
  -- which the unit menus share.)
  if not useSmall and not pfUI_Compat114 then
    -- fix small width
    button:Click() -- open list
    local list_width = DropDownList1:GetWidth()
    if frame:GetWidth() < list_width then
      UIDropDownMenu_SetWidth(list_width, frame)
    end
    CloseDropDownMenus()
  end

  -- (1.12: the open list is made as wide as the box. 1.14: Blizzard sizes it to its entries; a
  -- list stretched from pfUI's code left empty space, its highlight past the entries, and resizing
  -- the shared DropDownList1 from addon code taints it)
  if not pfUI_Compat114 then
    button:HookScript("OnClick", pfScript("OnClick", function()
      local DropDownListWidth = DropDownList1:GetWidth()
      local DropDownFrameWidth = frame.backdrop:GetUnscaledWidth()
      if DropDownListWidth < DropDownFrameWidth then
        local diff = DropDownFrameWidth - DropDownListWidth
        DropDownList1:SetWidth(DropDownList1:GetWidth() + diff)
        for i=1, UIDROPDOWNMENU_MAXBUTTONS do
          _G["DropDownList1Button" .. i]:SetWidth(_G["DropDownList1Button" .. i]:GetWidth() + diff)
        end
      end

      DropDownList1:SetPoint("TOPLEFT", frame.backdrop, "BOTTOMLEFT", 0, -4)
    end))
  end

  frame.button = button
end

-- Tabs: a pfUI backdrop, the text centred and the width fitted to it. 1.14's PanelTemplates move a
-- tab's text 3 px down when it is selected and 2 px up when not, so after Blizzard selects or
-- deselects a skinned tab its text goes back to the centre and the selected one gets a highlighted
-- border instead. The width is set after Blizzard's own OnShow (a hook: replacing the OnShow of a
-- Blizzard tab would drop Blizzard's handler and taint it).
local skinnedTabs = setmetatable({}, { __mode = "k" })
local tabHooks
local function TabText(tab)
  local name = tab.GetName and tab:GetName()
  return tab.Text or (name and _G[name .. "Text"]) or (tab.GetFontString and tab:GetFontString())
end
local function TabLayout(tab, selected)
  local fs = TabText(tab)
  if fs then
    fs:ClearAllPoints()
    fs:SetPoint("CENTER", tab, "CENTER", 0, 0)
  end
  if tab.backdrop then
    if selected then
      local cr, cg, cb = pfUI.api.GetHighlightColor()
      tab.backdrop:SetBackdropBorderColor(cr, cg, cb, 1)
    else
      tab.backdrop:SetBackdropBorderColor(GetStringColor(pfUI_config.appearance.border.color))
    end
  end
end
-- selected = the tab the window's PanelTemplates record (a tab is disabled both when selected
-- and when unavailable, like Guild without a guild)
local function TabSelected(tab)
  local parent = tab.GetParent and tab:GetParent()
  local id = tab.GetID and tab:GetID()
  return parent and parent.selectedTab ~= nil and id ~= nil and parent.selectedTab == id or false
end
local function TabWidth(tab)
  -- a disabled tab (no guild) reports no text width on 1.14: measure the font string too
  local width = tab.GetTextWidth and tab:GetTextWidth() or 0
  local fs = TabText(tab)
  if fs then
    width = math.max(width, fs:GetStringWidth() or 0, fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth() or 0)
  end
  tab:SetWidth(math.max(width + 20, 50))
  TabLayout(tab, TabSelected(tab))
end

function pfUI.api.SkinTab(frame, fixed)
  if not frame then return end
  frame:SetHeight(20)
  StripTextures(frame)
  CreateBackdrop(frame)

  if pfUI_Compat114 then
    skinnedTabs[frame] = fixed and "fixed" or "auto"
    if not tabHooks and _G.PanelTemplates_SelectTab then
      tabHooks = true
      hooksecurefunc("PanelTemplates_SelectTab", function(tab) if skinnedTabs[tab] then TabLayout(tab, true) end end)
      hooksecurefunc("PanelTemplates_DeselectTab", function(tab) if skinnedTabs[tab] then TabLayout(tab, false) end end)
      -- Blizzard sizes tabs again on other occasions (a window showing all its tabs, a new text)
      if _G.PanelTemplates_TabResize then
        hooksecurefunc("PanelTemplates_TabResize", function(tab) if skinnedTabs[tab] == "auto" then TabWidth(tab) end end)
      end
    end
    if not fixed then
      frame:HookScript("OnShow", pfScript("OnShow", function() TabWidth(this) end))
      if frame:IsShown() then TabWidth(frame) end
    else
      TabLayout(frame, TabSelected(frame))
    end
    return
  end

  if not fixed then
    frame:SetScript("OnShow", pfScript("OnShow", function()
      -- a disabled tab (no guild) reports no text width on 1.14: measure the font string too
      local width = this:GetTextWidth() or 0
      local fs = this.GetFontString and this:GetFontString()
      if fs then
        width = math.max(width, fs:GetStringWidth() or 0, fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth() or 0)
      end
      this:SetWidth(width + 20)
      if this.GetFontString and this:GetFontString() then
        this:GetFontString():SetPoint("CENTER", 0, 0)
      end
    end))
  end
end

-- Places a window's first skinned tab under the window, the left edge of the tab's backdrop on the
-- left edge of the window's backdrop. Measured from the drawn edges each time the tab shows, so it
-- holds whatever border size, scale or later resize the tab gets.
function pfUI.api.AlignFirstTab(tab, backdrop, gap)
  if not tab or not backdrop then return end
  local function align()
    local x = 0
    local tl, bl = tab:GetLeft(), tab.backdrop and tab.backdrop:GetLeft()
    if tl and bl then x = tl - bl end
    tab:ClearAllPoints()
    tab:SetPoint("TOPLEFT", backdrop, "BOTTOMLEFT", x, -(gap or 0))
  end
  align()
  tab:HookScript("OnShow", pfScript("OnShow", align))
end

function pfUI.api.SkinSlider(frame)
  local orientation = frame:GetOrientation()
  local thumb = frame:GetThumbTexture()

  CreateBackdrop(frame, nil, true)
  thumb:SetColorTexture(1, .82, 0)

  for i,region in ipairs({frame:GetRegions()}) do
    local point, anchor, anchorPoint, x, y
    if region:GetObjectType() == 'FontString' then
      point, anchor, anchorPoint, x, y = region:GetPoint()
    end
    -- (a label without a point, as other addons' sliders can have, keeps its place)
    if point and anchorPoint then
      if orientation == 'VERTICAL' then
        if string.find(anchorPoint, "TOP") then -- top text
          region:ClearAllPoints()
          region:SetPoint("BOTTOM", anchor, "TOP", 0, 4)
        elseif string.find(anchorPoint, "BOTTOM") then -- bottom text
          region:ClearAllPoints()
          region:SetPoint("TOP", anchor, "BOTTOM", 0, -4)
        end
        if anchor and anchor.SetHeight then anchor:SetHeight(anchor:GetHeight() - 4) end
      else
        if string.find(anchorPoint, 'BOTTOM') then
          region:SetPoint(point, anchor, anchorPoint, x, y - 6)
        elseif string.find(anchorPoint, 'TOP') then
          region:SetPoint(point, anchor, anchorPoint, x, y + 2)
        end
      end
    end
  end

  if orientation == 'VERTICAL' then
    frame:SetWidth(10)
    thumb:SetHeight(22)
    thumb:SetWidth(frame:GetWidth())
  else
    frame:SetHeight(10)
    thumb:SetHeight(frame:GetHeight())
    thumb:SetWidth(17)
  end
end

-- [ Question Dialog ]
-- Shows the pfUI user dialog popup. A call while it is shown closes it.
-- 'text'       [string]        text that will be displayed.
-- 'yes'        [function]      function that is triggered on 'Okay' button.
-- 'no'         [function]      function that is triggered on 'Cancel' button.
--                              either can be { caption, function }.
-- 'editbox'    [bool]          if set, a inputfield will be shown. it can be.
--                              accessed with "this:GetParent().input".
-- 'onclose'    [function]      runs once the dialog has closed.
do
  local padding = 15
  local question

  local function QuestionOnHide()
    -- onclose may show the next question in this frame, so it runs once
    -- the hide is over
    if this.onclose then
      RunNextFrame(this.onclose)
      this.onclose = nil
    end
  end

  -- the answer runs with 'this' on its button, where it finds the input
  local function AnswerOnClick()
    if this.answer then this.answer() end
    this:GetParent():Hide()
  end

  local function CreateQuestion()
    local _, border = GetBorderSize()

    local f = CreateFrame("Frame", nil, UIParent)
    f:SetFrameStrata("TOOLTIP")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", pfScript("OnDragStart", function() this:StartMoving() end))
    f:SetScript("OnDragStop", pfScript("OnDragStop", function() this:StopMovingOrSizing() end))
    f:SetScript("OnHide", pfScript("OnHide", QuestionOnHide))
    f:Hide()

    CreateBackdrop(f, nil, nil, .85)
    CreateBackdropShadow(f)

    f.text = f:CreateFontString(nil, "LOW", "GameFontWhite")
    f.text:SetPoint("TOP", 0, -padding)

    f.input = CreateFrame("EditBox", nil, f)
    CreateBackdrop(f.input)
    f.input:SetTextColor(.2,1,.8,1)
    f.input:SetJustifyH("CENTER")
    f.input:SetPoint("TOPLEFT", f.text, "BOTTOMLEFT", border, -padding)
    f.input:SetPoint("TOPRIGHT", f.text, "BOTTOMRIGHT", -border, -padding)
    f.input:SetHeight(20)
    f.input:SetFontObject(GameFontNormal)
    f.input:SetScript("OnEscapePressed", pfScript("OnEscapePressed", function() this:ClearFocus() end))
    f.input:SetAutoFocus(true)

    f.yes = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    SkinButton(f.yes)
    f.yes:SetSize(100, 22)
    f.yes:SetScript("OnClick", pfScript("OnClick", AnswerOnClick))

    f.no = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    SkinButton(f.no)
    f.no:SetSize(100, 22)
    f.no:SetScript("OnClick", pfScript("OnClick", AnswerOnClick))

    f.close = CreateFrame("Button", nil, f)
    f.close:SetPoint("TOPRIGHT", -border, -border)
    CreateBackdrop(f.close)
    f.close:SetSize(10, 10)
    f.close.texture = f.close:CreateTexture()
    f.close.texture:SetTexture(pfUI.media["img:close"])
    f.close.texture:SetAllPoints(f.close)
    f.close.texture:SetVertexColor(1,.25,.25,1)
    f.close:SetScript("OnEnter", pfScript("OnEnter", function()
      this.backdrop:SetBackdropBorderColor(1,.25,.25,1)
    end))
    f.close:SetScript("OnLeave", pfScript("OnLeave", function()
      CreateBackdrop(this)
    end))
    f.close:SetScript("OnClick", pfScript("OnClick", function()
      this:GetParent():Hide()
    end))

    return f
  end

  function pfUI.api.CreateQuestionDialog(text, yes, no, editbox, onclose)
    question = question or CreateQuestion()

    -- do not allow multiple instances of question dialogs
    if question:IsShown() then
      question:Hide()
      return
    end

    local yescap, nocap = YES, NO
    if type(yes) == "table" then yescap, yes = yes[1], yes[2] end
    if type(no) == "table" then nocap, no = no[1], no[2] end

    question.onclose = onclose
    question.yes.answer = yes
    question.yes:SetText(yescap)
    question.no.answer = no
    question.no:SetText(nocap)

    -- the dialog is as wide as the longest line of text, and at least 200
    question.text:SetText(text or T["Are you sure?"])
    local width = math.max(200, question.text:GetUnboundedStringWidth())
    question.text:SetWidth(width)
    question:SetWidth(width + 2*padding)

    -- the buttons go below the input field when it is shown
    local _, border = GetBorderSize()
    local above = editbox and question.input or question.text
    question.input:SetShown(editbox)
    question.input:SetText("")
    question.yes:ClearAllPoints()
    question.yes:SetPoint("TOPRIGHT", above, "BOTTOM", -3*border, -padding)
    question.no:ClearAllPoints()
    question.no:SetPoint("TOPLEFT", above, "BOTTOM", 3*border, -padding)

    local height = padding + question.text:GetStringHeight() + padding + question.no:GetHeight() + padding
    if editbox then height = height + question.input:GetHeight() + padding end
    question:SetHeight(height)

    question:ClearAllPoints()
    question:SetPoint("CENTER", 0, 0)
    question:Show()
  end
end


-- [ Question Dialog ]
-- Creates a pfUI infobox popup window:
-- 'text'       [string]        text that will be displayed.
-- 'time'       [number]        time in seconds till the popup will be faded
-- 'parent'     [frame]         frame which will be used as parent for the dialog (defaults to UIParent)
-- 'height'     [number]        manual height of the popup (defaults to 100)
function pfUI.api.CreateInfoBox(text, time, parent, height)
  if not text then return end
  if not time then time = 5 end
  if not parent then parent = UIParent end
  if not height then height = 100 end

  local infobox = pfInfoBox
  if not infobox then
    infobox = CreateFrame("Button", "pfInfoBox", UIParent)
    infobox:Hide()

    infobox.fade = infobox:CreateAnimationGroup()
    local fade = infobox.fade:CreateAnimation("Alpha")
    fade:SetChange(-1)
    fade:SetDuration(.3)
    infobox.fade:SetScript("OnFinished", pfScript("OnFinished", function()
      infobox:Hide()
      infobox:SetAlpha(1)
    end))

    infobox:SetScript("OnUpdate", pfScript("OnUpdate", function()
      if infobox.duration:HasExpired() then
        if not infobox.fade:IsPlaying() then infobox.fade:Play() end
      elseif MouseIsOverHitRect(this) then
        this:SetAlpha(max(0.4, this:GetAlpha() - .1))
      else
        this:SetAlpha(min(1, this:GetAlpha() + .1))
      end
    end))

    infobox:SetScript("OnClick", pfScript("OnClick", function()
      this:Hide()
    end))

    infobox.text = infobox:CreateFontString("Status", "HIGH", "GameFontNormal")
    infobox.text:ClearAllPoints()
    infobox.text:SetFontObject(GameFontWhite)

    infobox.timeout = CreateFrame("StatusBar", nil, infobox)
    infobox.timeout:SetStatusBarTexture(pfUI.media["img:bar"])
    infobox.timeout:SetStatusBarColor(.3,1,.8,1)
    infobox.duration = C_DurationUtil.CreateDuration()
    infobox.timeout:SetTimerDuration(infobox.duration, Enum.StatusBarInterpolation.Immediate, Enum.StatusBarTimerDirection.RemainingTime)

    infobox:ClearAllPoints()
    infobox.text:SetAllPoints(infobox)
    infobox.text:SetFont(pfUI.font_default, 14, "OUTLINE")

    pfUI.api.CreateBackdrop(infobox)
    infobox:SetPoint("TOP", 0, -25)

    infobox.timeout:ClearAllPoints()
    infobox.timeout:SetPoint("TOPLEFT", infobox, "TOPLEFT", 3, -3)
    infobox.timeout:SetPoint("TOPRIGHT", infobox, "TOPRIGHT", -3, 3)
    infobox.timeout:SetHeight(2)
  end

  infobox.text:SetText(text)
  infobox.duration:SetTimeFromStart(GetTime(), time)

  infobox:SetSize(infobox.text:GetStringWidth() + 50, height)
  infobox:SetParent(parent)

  infobox:SetFrameStrata("FULLSCREEN_DIALOG")
  infobox.fade:Stop()
  infobox:Show()
end

function pfUI.api.SkinMoneyInputFrame(frame)
  local gold_editbox = _G[frame:GetName().."Gold"]
  StripTextures(gold_editbox, true, "BACKGROUND")
  CreateBackdrop(gold_editbox, nil, true)
  -- (1.14: the icon is the box's .texture; its file reads as a number there, so the search by
  -- name below is the 1.12 way)
  local goldIcon = rawget(gold_editbox, "texture") or GetNoNameObject(gold_editbox, "Texture", nil, "MoneyIcons")
  goldIcon:Show()
  goldIcon:ClearAllPoints()
  goldIcon:SetPoint("LEFT", gold_editbox, "RIGHT", 2, 0)

  local silver_editbox = _G[frame:GetName().."Silver"]
  StripTextures(silver_editbox, true, "BACKGROUND")
  CreateBackdrop(silver_editbox, nil, true)
  silver_editbox:ClearAllPoints()
  silver_editbox:SetPoint("LEFT", goldIcon, "RIGHT", 2, 0)
  -- (1.14: the icon is the box's .texture; its file reads as a number there, so the search by
  -- name below is the 1.12 way)
  local silverIcon = rawget(silver_editbox, "texture") or GetNoNameObject(silver_editbox, "Texture", nil, "MoneyIcons")
  silverIcon:Show()
  silverIcon:ClearAllPoints()
  silverIcon:SetPoint("LEFT", silver_editbox, "RIGHT", 2, 0)

  local copper_editbox = _G[frame:GetName().."Copper"]
  StripTextures(copper_editbox, true, "BACKGROUND")
  CreateBackdrop(copper_editbox, nil, true)
  copper_editbox:ClearAllPoints()
  copper_editbox:SetPoint("LEFT", silverIcon, "RIGHT", 2, 0)
  -- (1.14: the icon is the box's .texture; its file reads as a number there, so the search by
  -- name below is the 1.12 way)
  local copperIcon = rawget(copper_editbox, "texture") or GetNoNameObject(copper_editbox, "Texture", nil, "MoneyIcons")
  copperIcon:Show()
  copperIcon:ClearAllPoints()
  copperIcon:SetPoint("LEFT", copper_editbox, "RIGHT", 2, 0)
end

-- Shared icon picker widget. Builds a name field, a "currently selected"
-- preview, and a 10x8 icon grid backed by IconDataProviderMixin with an
-- All/Spells/Items filter and a name search. Used by the macro icon picker
-- and the equipment manager's name/icon popup. The widgets attach to
-- `parent`; the caller owns the surrounding frame, its OK/Cancel buttons,
-- and the save flow. Selection is tracked by texture PATH (not index) so it
-- survives filter changes -- a spell icon you picked still saves after you
-- switch the filter to "Items" and it drops out of the visible grid.
--
--   name          global-name prefix for the icon grid and editboxes
--   parent        the popup frame to attach the widgets to
--   extraType     IconDataProviderExtraType.* seed (Spellbook / Equipment)
--   nameLabelText header shown above the name field
--
-- Returns a handle:
--   .editbox                 name EditBox (caller wires enter/escape)
--   .search                  search EditBox
--   .GetIcon()               current selected texture path
--   .SetIcon(path)           set selection (nil -> question mark)
--   .Refresh()               ensure provider, redraw grid + preview
--   .SetIconAreaShown(shown) show/hide the grid, filter, search, and labels
-- Names for icons, for the icon pickers' search: 1.14 gives the pickers most icons as file numbers,
-- with no name to search by (the search found nothing). Every spell has a name and an icon, so
-- the icons are named by the spells that use them ("FROST" finds what Frost spells show). Built
-- once, a few thousand spells a frame, the first time a picker searches; 'done' runs when ready.
local iconNames, iconNamesBuilding
local iconNamesWaiting = {}
local function IconNames(done)
  if iconNames then return iconNames end
  iconNamesWaiting[done] = true
  if iconNamesBuilding then return end
  iconNamesBuilding = { id = 1, names = {} }
  local builder = CreateFrame("Frame")
  builder:SetScript("OnUpdate", pfScript("OnUpdate", function()
    local b = iconNamesBuilding
    local last = math.min(b.id + 3999, 150000)
    for id = b.id, last do
      local spell, _, icon = GetSpellInfo(id)
      if spell and icon then
        local known = b.names[icon]
        if not known then
          b.names[icon] = strupper(spell)
        elseif strlen(known) < 200 and not strfind(known, strupper(spell), 1, true) then
          b.names[icon] = known .. " " .. strupper(spell)
        end
      end
    end
    b.id = last + 1
    if b.id > 150000 then
      this:SetScript("OnUpdate", nil)
      iconNames = b.names
      iconNamesBuilding = nil
      -- every spell icon, offered by the pickers too (sorted for a steady order)
      if pfUI_Compat114 then
        local list = {}
        for icon in pairs(iconNames) do list[#list + 1] = icon end
        table.sort(list, function(a, b) return tostring(a) < tostring(b) end)
        pfUI_Compat114.extraIcons = list
      end
      for fn in pairs(iconNamesWaiting) do fn() end
      iconNamesWaiting = {}
    end
  end))
end

function pfUI.api.CreateIconPicker(name, parent, extraType, nameLabelText)
  local QUESTION_MARK = "INTERFACE\\ICONS\\INV_MISC_QUESTIONMARK"

  local ICON_GRID_COLS = 10
  local ICON_GRID_ROWS = 8
  local ICON_BTN_SIZE  = 36
  local ICON_BTN_PAD   = 6

  local provider = nil
  local selectedIconPath = QUESTION_MARK
  local currentFilter = "all"
  local searchText = ""
  local filtered = nil  -- provider indices matching the search, or nil when empty
  local RefreshIconGrid, RebuildFilter, NamesReady

  local function EnsureProvider()
    if not provider then
      provider = CreateAndInitFromMixin(IconDataProviderMixin, extraType)
      -- (the names, and the spell icons with them, start building as soon as a picker opens)
      IconNames(NamesReady)
    end
  end

  -- Normalize a texture to an uppercase basename so matching works across
  -- sources: GetMacroInfo / stored set icons return "Interface\Icons\<name>"
  -- while provider paths are uppercase-prefixed for base icons and
  -- mixed-case for spellbook extras.
  local function IconKey(path)
    if type(path) ~= "string" then return path end
    return string.gsub(string.upper(path), "^.*[\\/]", "")
  end

  parent.nameLabel = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  parent.nameLabel:SetPoint("TOPLEFT", parent, "TOPLEFT", 14, -20)
  parent.nameLabel:SetText(nameLabelText)

  parent.editbox = CreateFrame("EditBox", name.."Name", parent, "InputBoxTemplate")
  parent.editbox:SetSize(280, 20)
  parent.editbox:SetPoint("TOPLEFT", parent, "TOPLEFT", 14, -38)
  parent.editbox:SetAutoFocus(false)
  parent.editbox:SetMaxLetters(16)
  CreateBackdrop(parent.editbox)

  parent.selectedLabel = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  parent.selectedLabel:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -14, -14)
  parent.selectedLabel:SetText(ICON_SELECTION_TITLE_CURRENT)
  parent.selectedLabel:SetTextColor(1, 0.82, 0)

  parent.selectedPreview = CreateFrame("Frame", nil, parent)
  parent.selectedPreview:SetSize(42, 42)
  parent.selectedPreview:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -14, -30)
  CreateBackdrop(parent.selectedPreview)
  parent.selectedPreview.tex = parent.selectedPreview:CreateTexture(nil, "ARTWORK")
  parent.selectedPreview.tex:SetAllPoints(parent.selectedPreview)
  parent.selectedPreview.tex:SetTexCoord(.08, .92, .08, .92)

  parent.iconLabel = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  parent.iconLabel:SetPoint("TOPLEFT", parent, "TOPLEFT", 14, -86)
  parent.iconLabel:SetText(MACRO_POPUP_CHOOSE_ICON)

  -- Icon grid: the template keeps 5px around the grid and its 7px scroll bar,
  -- and the grid leaves 4px before the bar
  local gridWidth = ICON_GRID_COLS * (ICON_BTN_SIZE + ICON_BTN_PAD) - ICON_BTN_PAD
  local gridHeight = ICON_GRID_ROWS * (ICON_BTN_SIZE + ICON_BTN_PAD) - ICON_BTN_PAD
  local grid = CreateFrame("Frame", name.."Icons", parent, "pfUIScrollBoxListTemplate")
  grid:SetPoint("TOPLEFT", parent, "TOPLEFT", 9, -111)
  grid:SetSize(gridWidth + 4 + 7 + 10, gridHeight + 10)

  -- Filter dropdown: All / Spells / Items
  local function IsFilter(value)
    return currentFilter == value
  end
  local function ApplyFilter(value)
    currentFilter = value
    if provider then
      if value == "spells" then provider:SetIconTypes({ IconDataProviderIconType.Spell })
      elseif value == "items" then provider:SetIconTypes({ IconDataProviderIconType.Item })
      else provider:SetIconTypes(nil) end
      RebuildFilter()
      RefreshIconGrid()
    end
  end
  local filterDropdown = CreateFrame("DropdownButton", nil, parent, "pfUIDropdownTemplate")
  filterDropdown:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -14, -84)
  filterDropdown:SetWidth(140)
  CreateBackdrop(filterDropdown, nil, true)
  filterDropdown:SetupMenu(function(dropdown, rootDescription)
    rootDescription:CreateRadio(ICON_FILTER_ALL, IsFilter, ApplyFilter, "all")
    rootDescription:CreateRadio(ICON_FILTER_SPELL, IsFilter, ApplyFilter, "spells")
    rootDescription:CreateRadio(ICON_FILTER_ITEM, IsFilter, ApplyFilter, "items")
  end)

  -- the selected icon gets a gold border in the grid and shows in the preview
  local function UpdateSelection()
    grid.ScrollBox:ReinitializeFrames()
    parent.selectedPreview.tex:SetTexture(selectedIconPath)
  end

  local function IconOnClick()
    EnsureProvider()
    local path = provider:GetIconByIndex(this.iconIndex)
    if path then selectedIconPath = path end
    UpdateSelection()
  end

  local function IconOnEnter()
    local path = provider:GetIconByIndex(this.iconIndex)
    if type(path) == "string" then
      GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
      GameTooltip:SetText(IconKey(path), 1, 1, 1)
      GameTooltip:Show()
    end
  end

  local function InitIconButton(btn, iconIndex)
    -- one-time setup of a pooled button
    if not btn.texture then
      CreateBackdrop(btn)
      btn.texture = btn:CreateTexture(nil, "ARTWORK")
      btn.texture:SetAllPoints(btn)
      btn.texture:SetTexCoord(.08, .92, .08, .92)
      btn:SetScript("OnClick", pfScript("OnClick", IconOnClick))
      btn:SetScript("OnEnter", pfScript("OnEnter", IconOnEnter))
      btn:SetScript("OnLeave", pfScript("OnLeave", GameTooltip_Hide))
    end

    btn.iconIndex = iconIndex
    -- the provider is released when the popup closes; rows can still be refreshed after that
    EnsureProvider()
    local path = provider:GetIconByIndex(iconIndex)
    btn.texture:SetTexture(path)
    if IconKey(path) == IconKey(selectedIconPath) then
      btn.backdrop:SetBackdropBorderColor(1, 0.82, 0, 1)
    else
      btn.backdrop:SetBackdropBorderColor(GetStringColor(pfUI_config.appearance.border.color))
    end
  end

  local view = CreateScrollBoxListGridView(ICON_GRID_COLS, 0, 0, 0, 4, ICON_BTN_PAD, ICON_BTN_PAD)
  view:SetElementSize(ICON_BTN_SIZE, ICON_BTN_SIZE)
  view:SetElementInitializer("Button", InitIconButton)
  ScrollUtil.InitScrollBoxListWithScrollBar(grid.ScrollBox, grid.ScrollBar, view)

  -- (when the icon names are ready the picker's list is built again: it then holds every
  -- spell's icon as well)
  function NamesReady()
    if not parent:IsShown() then return end
    if provider then provider.icons = nil end
    RebuildFilter()
    RefreshIconGrid()
  end

  -- Rebuild the search-filtered index list (provider indices whose icon
  -- basename contains the search text); nil when the search box is empty.
  function RebuildFilter()
    EnsureProvider()
    if searchText == "" then
      filtered = nil
      return
    end
    filtered = {}
    -- (icons given as file numbers are found by the names of the spells that use them; the list
    -- is refreshed once those names are ready)
    local names = IconNames(NamesReady) or {}
    for i = 1, provider:GetNumIcons() do
      local path = provider:GetIconByIndex(i)
      if type(path) == "string" then
        if string.find(IconKey(path), searchText, 1, true) then table.insert(filtered, i) end
      elseif path and names[path] and string.find(names[path], searchText, 1, true) then
        table.insert(filtered, i)
      end
    end
  end

  -- one grid entry per provider index the filter lets through, scrolled to the
  -- top; unfiltered, a virtual range stands in for the thousands of indices
  function RefreshIconGrid()
    EnsureProvider()
    if filtered then
      grid.ScrollBox:SetDataProvider(CreateDataProvider(filtered))
    else
      grid.ScrollBox:SetDataProvider(CreateIndexRangeDataProvider(provider:GetNumIcons()))
    end
    parent.selectedPreview.tex:SetTexture(selectedIconPath)
  end

  -- Search box (bottom-left) filters the grid by icon name.
  parent.searchLabel = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  parent.searchLabel:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", 16, 18)
  parent.searchLabel:SetText(SEARCH)

  parent.search = CreateFrame("EditBox", name.."Search", parent, "InputBoxTemplate")
  parent.search:SetSize(180, 20)
  parent.search:SetPoint("LEFT", parent.searchLabel, "RIGHT", 10, 0)
  parent.search:SetAutoFocus(false)
  CreateBackdrop(parent.search)
  parent.search:SetScript("OnEscapePressed", pfScript("OnEscapePressed", function() this:ClearFocus() end))
  parent.search:SetScript("OnTextChanged", pfScript("OnTextChanged", function()
    searchText = strupper(strtrim(this:GetText()))
    RebuildFilter()
    RefreshIconGrid()
  end))

  -- Release the provider when the popup closes so its icon cache GCs, and
  -- the grid's entries that index into it.
  parent:HookScript("OnHide", pfScript("OnHide", function()
    if provider then provider:Release(); provider = nil end
    grid.ScrollBox:RemoveDataProvider()
  end))

  local handle = { editbox = parent.editbox, search = parent.search }
  function handle.GetIcon() return selectedIconPath end
  function handle.SetIcon(path) selectedIconPath = path or QUESTION_MARK end
  function handle.Refresh() RefreshIconGrid() end
  function handle.SetIconAreaShown(shown)
    grid:SetShown(shown)
    parent.iconLabel:SetShown(shown)
    parent.selectedLabel:SetShown(shown)
    parent.selectedPreview:SetShown(shown)
    filterDropdown:SetShown(shown)
    parent.searchLabel:SetShown(shown)
    parent.search:SetShown(shown)
  end
  return handle
end


-- [ AddGameMenuButton ]
-- 1.14: the game menu re-anchors its buttons and resets its height every time it opens, so
-- extra buttons at the top need the Blizzard chain (it starts at GameMenuButtonHelp) pushed
-- down on every open. Returns false on clients without that layout function.
do
  local buttons, hooked = {}, nil
  local function Layout()
    local first = _G.GameMenuButtonHelp
    local count = table.getn(buttons)
    if not first or count == 0 then return end
    for i, button in ipairs(buttons) do
      button:ClearAllPoints()
      button:SetPoint("TOP", GameMenuFrame, "TOP", 0, -10 - (i - 1) * 22)
    end
    local shift = count * 22 + 4
    first:ClearAllPoints()
    first:SetPoint("CENTER", GameMenuFrame, "TOP", 0, -42 - shift)
    GameMenuFrame:SetHeight(GameMenuFrame:GetHeight() + shift)
  end

  function pfUI.api.AddGameMenuButton(button, first)
    if not _G.GameMenuFrame_UpdateVisibleButtons or not _G.GameMenuButtonHelp then return false end
    if first then table.insert(buttons, 1, button) else table.insert(buttons, button) end
    if not hooked then
      hooked = true
      hooksecurefunc("GameMenuFrame_UpdateVisibleButtons", Layout)
    end
    return true
  end
end


-- [ GetDropDownInitMenu ]
-- The drop down that is being built: 1.12 keeps its name in UIDROPDOWNMENU_INIT_MENU, 1.14 the frame.
function pfUI.api.GetDropDownInitMenu()
  local menu = _G.UIDROPDOWNMENU_INIT_MENU
  if type(menu) == "string" then menu = _G[menu] end
  return type(menu) == "table" and menu or nil
end
