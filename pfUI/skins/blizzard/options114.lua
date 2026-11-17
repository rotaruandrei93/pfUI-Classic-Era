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
  AddonList:HookScript("OnShow", pfScript("OnShow", function() SkinControls(AddonList) end))
end)

pfUI:RegisterSkin("Looking For Group (1.14)", function ()
  if not pfUI_Compat114 then return end
  HookAddon("Blizzard_LookingForGroupUI", function()
    local frame = _G.LFGParentFrame
    if not frame then return end
    StripTextures(frame)
    CreateBackdrop(frame, nil, nil, .85)
    CreateBackdropShadow(frame)
    -- the 1.12-style art frame: the window sits inside its texture
    frame.backdrop:SetPoint("TOPLEFT", 10, -12)
    frame.backdrop:SetPoint("BOTTOMRIGHT", -32, 74)
    local close = _G.LFGParentFrameCloseButton
    if close then SkinCloseButton(close, frame.backdrop, -6, -6) end
    for i = 1, 3 do
      if _G["LFGParentFrameTab" .. i] then SkinTab(_G["LFGParentFrameTab" .. i]) end
    end
    for _, name in ipairs({ "LFMFrame", "LFGFrame" }) do
      if _G[name] then StripTextures(_G[name]) end
    end
    if _G.LFMFrameInset then StripTextures(_G.LFMFrameInset); CreateBackdrop(_G.LFMFrameInset, nil, true, .5) end
    for i = 1, 4 do
      local h = _G["LFMFrameColumnHeader" .. i]
      if h then StripTextures(h) end
    end
    local bar = _G.LFMListScrollFrameScrollBar
    if bar then StripTextures(_G.LFMListScrollFrame); SkinScrollbar(bar) end
    SkinControls(frame)
    frame:HookScript("OnShow", pfScript("OnShow", function() SkinControls(frame) end))
  end)
end)
