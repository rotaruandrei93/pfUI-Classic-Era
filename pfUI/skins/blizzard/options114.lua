-- (pfUI environment for the shared helper below, like api/*.lua)
setfenv(1, pfUI:GetEnvironment())

-- 1.14 windows that have no pfUI skin of their own: the game's option windows (Interface, Video,
-- Sound), Key Bindings, the AddOn list and Looking For Group. Their controls get pfUI's look
-- through SkinControls, again whenever a window opens (addons add option panels later).
local function SkinOptionsLike(frame, alpha)
  if not frame then return end
  local name = frame:GetName()
  StripTextures(frame)
  if frame.SetBackdrop then frame:SetBackdrop(nil) end
  CreateBackdrop(frame, nil, nil, alpha or .85)
  CreateBackdropShadow(frame)
  local header = _G[name .. "Header"] or frame.Header
  if header and header.SetAlpha and header:GetObjectType() == "Texture" then header:SetAlpha(0) end
  local headertext = _G[name .. "HeaderText"]
  if headertext then
    headertext:ClearAllPoints()
    headertext:SetPoint("TOP", frame, "TOP", 0, -8)
  end
  for _, key in ipairs({ "CategoryFrame", "Categories", "PanelContainer", "AddOns" }) do
    local part = _G[name .. key]
    if part then
      StripTextures(part)
      if part.SetBackdrop then part:SetBackdrop(nil) end
      CreateBackdrop(part, nil, true, .5)
      local bar = _G[part:GetName() .. "ListScrollBar"]
      if bar then SkinScrollbar(bar) end
    end
  end
  for i = 1, 3 do
    if _G[name .. "Tab" .. i] then SkinTab(_G[name .. "Tab" .. i]) end
  end
  SkinControls(frame)
  frame:HookScript("OnShow", pfScript("OnShow", function() SkinControls(frame) end))
end

pfUI:RegisterSkin("Options (1.14)", function ()
  if not pfUI_Compat114 then return end
  for _, name in ipairs({ "InterfaceOptionsFrame", "VideoOptionsFrame", "AudioOptionsFrame" }) do
    SkinOptionsLike(_G[name])
  end
end)

pfUI:RegisterSkin("Key Bindings (1.14)", function ()
  if not pfUI_Compat114 then return end
  HookAddon("Blizzard_BindingUI", function()
    local frame = _G.KeyBindingFrame
    if not frame then return end
    StripTextures(frame)
    if frame.SetBackdrop then frame:SetBackdrop(nil) end
    if frame.header then StripTextures(frame.header) end
    CreateBackdrop(frame, nil, nil, .85)
    CreateBackdropShadow(frame)
    for _, key in ipairs({ "categoryList", "bindingsContainer" }) do
      local part = frame[key]
      if part then
        StripTextures(part)
        if part.SetBackdrop then part:SetBackdrop(nil) end
        CreateBackdrop(part, nil, true, .5)
      end
    end
    for _, key in ipairs({ "scrollBorderTop", "scrollBorderMiddle", "scrollBorderBottom", "scrollFrameScrollBarBackground" }) do
      if frame[key] then frame[key]:SetAlpha(0) end
    end
    local bar = frame.scrollFrame and (frame.scrollFrame.ScrollBar or _G[frame.scrollFrame:GetName() .. "ScrollBar"])
    if bar then SkinScrollbar(bar) end
    SkinControls(frame)
    frame:HookScript("OnShow", pfScript("OnShow", function() SkinControls(frame) end))
  end)
end)

pfUI:RegisterSkin("AddOn List (1.14)", function ()
  if not pfUI_Compat114 or not _G.AddonList then return end
  SkinButtonFrame(AddonList)
  if _G.AddonListScrollFrame then StripTextures(_G.AddonListScrollFrame) end
  local bar = _G.AddonListScrollFrameScrollBar
  if bar then SkinScrollbar(bar) end
  SkinControls(AddonList)

  -- the bottom buttons: a small gap between them (Blizzard butts them together behind dividers)
  local gap = 4
  if AddonList.DisableAllButton and AddonList.EnableAllButton then
    AddonList.DisableAllButton:ClearAllPoints()
    AddonList.DisableAllButton:SetPoint("LEFT", AddonList.EnableAllButton, "RIGHT", gap, 0)
  end
  if AddonList.OkayButton and AddonList.CancelButton then
    AddonList.OkayButton:ClearAllPoints()
    AddonList.OkayButton:SetPoint("RIGHT", AddonList.CancelButton, "LEFT", -gap, 0)
  end

  -- "Load out of date AddOns": a normal sized box with its label beside it
  local force = _G.AddonListForceLoad
  if force then
    force:SetSize(24, 24)
    for _, region in ipairs({ force:GetRegions() }) do
      if region:GetObjectType() == "FontString" then
        region:ClearAllPoints()
        region:SetPoint("LEFT", force, "RIGHT", 4, 0)
      end
    end
  end

  -- the character drop down is made without a width: give it one, the text left of the arrow
  local fitted
  local function FitCharacterDropDown()
    local drop = _G.AddonCharacterDropDown
    if not drop or fitted then return end
    fitted = true
    if not drop.backdrop then SkinDropDown(drop) end
    -- (sizes set directly: UIDropDownMenu_SetWidth would also write its flag onto the frame)
    drop:SetWidth(170)
    local text = _G.AddonCharacterDropDownText
    if text then text:SetWidth(120) end
    FitDropDownText(drop, 0)
  end
  FitCharacterDropDown()
  AddonList:HookScript("OnShow", pfScript("OnShow", function()
    SkinControls(AddonList)
    FitCharacterDropDown()
  end))
end)

pfUI:RegisterSkin("Looking For Group (1.14)", function ()
  if not pfUI_Compat114 then return end
  HookAddon("Blizzard_LookingForGroupUI", function()
    local frame = _G.LFGParentFrame
    if not frame then return end
    -- the 1.12-style art frame: the window sits inside its texture
    SkinWindow(frame, 10, 12, 32, 74, .85)
    -- Blizzard sets the background again whenever a tab opens (LFGFrame / LFMFrame art) and draws
    -- the player's portrait into the icon: both are blanked for good (KillTexture)
    for _, name in ipairs({ "LFGParentFrameBackground", "LFGParentFrameIcon" }) do
      if _G[name] then KillTexture(_G[name]) end
    end
    -- (the close button has no name on 1.14)
    local close = GetCloseButton(frame)
    if close then SkinCloseButton(close, frame.backdrop, -6, -6) end
    for i = 1, 3 do
      if _G["LFGParentFrameTab" .. i] then SkinTab(_G["LFGParentFrameTab" .. i]) end
    end
    -- (Blizzard overlaps the two tabs by 16 px)
    LayoutTabRow(frame, _G.LFGParentFrameTab1, _G.LFGParentFrameTab2, _G.LFGParentFrameTab3)
    for _, name in ipairs({ "LFMFrame", "LFGFrame" }) do
      if _G[name] then StripTextures(_G[name]) end
    end
    if _G.LFMFrameInset then StripTextures(_G.LFMFrameInset); CreateBackdrop(_G.LFMFrameInset, nil, true, .5) end
    -- the buttons at the bottom keep one margin from the window's edges (Blizzard puts "List Self"
    -- 3 px from the right edge of pfUI's window); a button inside a window, so no protected change
    local margin, bottom = 8, 74 + 8
    local function Place(name, point, x)
      local b = _G[name]
      if b then b:ClearAllPoints(); b:SetPoint(point, frame, point, x, bottom) end
    end
    Place("LFGFrameClearAllButton", "BOTTOMLEFT", 10 + margin)
    Place("LFGFramePostButton", "BOTTOMRIGHT", -(32 + margin))
    Place("LFMFrameGroupInviteButton", "BOTTOMRIGHT", -(32 + margin))

    -- the "Looking for Group" drop downs end where the comment box ends, instead of 80 px short of
    -- it: their frames are widened (a widget call; Blizzard's own UIDropDownMenu_SetWidth would
    -- write its fields from pfUI's code and taint the drop down code)
    local function WidenDropDowns()
      local comment = _G.LFGComment
      local target = comment and (rawget(comment, "backdrop") or comment)
      local right = target and target:GetRight()
      if not right then return end
      -- (and short of the activity pictures beside them)
      local ring = _G.LFGSearchBg1
      local ringLeft = ring and ring:GetLeft()
      if ringLeft then right = math.min(right, ringLeft + 4) end
      for i = 1, 3 do
        for _, name in ipairs({ "LFGFrameTypeDropDown" .. i, "LFGFrameActivityDropDown" .. i }) do
          local dd = _G[name]
          local box = dd and rawget(dd, "backdrop")
          local boxRight = box and box:GetRight()
          if boxRight and math.abs(right - boxRight) > 1 then
            dd:SetWidth(dd:GetWidth() + (right - boxRight) / dd:GetEffectiveScale() * target:GetEffectiveScale())
          end
        end
      end
    end
    frame:HookScript("OnShow", pfScript("OnShow", WidenDropDowns))
    -- column headers: pfUI boxes, as the Who list's
    for i = 1, 4 do
      local h = _G["LFMFrameColumnHeader" .. i]
      if h then StripTextures(h); CreateBackdrop(h, nil, true, .5) end
    end
    -- the activity pictures beside the type / activity drop downs: Blizzard draws them as discs in
    -- ring backgrounds (stripped above); here they are square, cut out of the picture's middle, in a
    -- pfUI frame that shows only while there is a picture (Blizzard sets them on every change)
    if _G.LFGFrame and LFGFrame.ActivityIcon then
      local frames = {}
      for i, icon in ipairs(LFGFrame.ActivityIcon) do
        icon:SetTexCoord(.16, .84, .16, .84)
        icon:SetSize(44, 44)
        local ring = _G["LFGSearchBg" .. i]
        if ring then icon:ClearAllPoints(); icon:SetPoint("CENTER", ring, "CENTER", 0, 0) end
        local holder = CreateFrame("Frame", nil, LFGFrame)
        holder:SetAllPoints(icon)
        CreateBackdrop(holder, nil, true, 0)
        holder:Hide()
        frames[i] = holder
      end
      -- (the picture's own SetTexture is hooked: every change Blizzard makes goes through it)
      for i, icon in ipairs(LFGFrame.ActivityIcon) do
        hooksecurefunc(icon, "SetTexture", function(_, tex)
          if frames[i] then frames[i]:SetShown(tex ~= nil and tex ~= "" and tex ~= 0) end
        end)
      end
    end
    local bar = _G.LFMListScrollFrameScrollBar
    if bar then StripTextures(_G.LFMListScrollFrame); SkinScrollbar(bar) end
    SkinControls(frame)
    frame:HookScript("OnShow", pfScript("OnShow", function() SkinControls(frame) end))
  end)
end)
