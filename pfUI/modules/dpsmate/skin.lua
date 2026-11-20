-- pfUI's look for DPSMate's windows: the detail and compare windows, the report window, its pop-ups.
-- Each is styled the first time it opens (DPSMate builds rows and graphs in them as they open): its
-- tooltip-style box gives way to pfUI's backdrop and shadow, the controls in it get pfUI's look
-- (pfUI.api.SkinControls) and its close button pfUI's. The meter windows themselves follow the
-- "pfUI Look" switch (DPSMate -> General; modules/thirdparty.lua), the menus libs/Dewdrop-2.0
-- (module.lua's pfUI_DPSMate_Box), the settings are pfUI's own pages (settings.lua).
pfUI:RegisterModule("dpsmate_skin", function()
  if not _G.DPSMate or _G.pfUI_DPSMate_off then return end

  local skinned = setmetatable({}, { __mode = "k" })
  -- (DPSMate's top-level windows have no parent, or UIParent)

  local function CloseButtons(frame, depth)
    if depth > 3 or not frame.GetChildren then return end
    for _, child in ipairs({ frame:GetChildren() }) do
      local name = child.GetName and child:GetName()
      if child:GetObjectType() == "Button" and name and (name:find("Close") or name:find("Exit")) and not rawget(child, "backdrop") then
        pfUI.api.SkinCloseButton(child, frame, -6, -6)
      end
      CloseButtons(child, depth + 1)
    end
  end

  local function Skin(frame)
    if skinned[frame] then return end
    skinned[frame] = true
    if frame.GetBackdrop and frame:GetBackdrop() then
      frame:SetBackdrop(nil)
      CreateBackdrop(frame, nil, nil, .85)
      CreateBackdropShadow(frame)
    end
    pfUI.api.SkinControls(frame)
    CloseButtons(frame, 0)
  end

  -- the meter windows (DPSMate_<name>), the minimap button and the old options window stay as they are
  local function IsMeter(name)
    for _, val in pairs(DPSMateSettings and DPSMateSettings.windows or {}) do
      if name == "DPSMate_" .. val.name then return true end
    end
  end

  local function HookAll()
    for name, frame in pairs(_G) do
      if type(name) == "string" and name:find("^DPSMate_") and type(frame) == "table"
        and type(frame.GetObjectType) == "function" and frame:GetObjectType() == "Frame"
        and (frame:GetParent() == UIParent or frame:GetParent() == nil) and not frame.pfDPSMateSkin
        and name ~= "DPSMate_MiniMap" and name ~= "DPSMate_ConfigMenu" and not name:find("_Graph$")
        and not IsMeter(name) then
        frame.pfDPSMateSkin = true
        frame:HookScript("OnShow", pfScript("OnShow", function() Skin(this) end))
        if frame:IsShown() then Skin(frame) end
      end
    end
  end

  local login = CreateFrame("Frame")
  login:RegisterEvent("PLAYER_LOGIN")
  login:SetScript("OnEvent", pfScript("OnEvent", function()
    HookAll()
    this:UnregisterAllEvents()
  end))
  if IsLoggedIn and IsLoggedIn() then HookAll() end
end)
