-- Skins for other addons (from pfUI-addonskinner, by dein0s, RoadBlock and jrc13245; this set is
-- Roby_Brok's OctoWoW fork). Each skin gives one addon's windows pfUI's look and runs only once
-- that addon is loaded; each can be switched off on its own (Thirdparty > Addon Skins).
--
-- The skins were written for the 1.12 versions of those addons. On 1.14 an addon of the same name
-- can be built differently, so a skin can fail on it. Each skin therefore runs in a protected call:
-- one failing skin must not stop the others or pfUI. The error is not hidden: it is printed in
-- chat once, with the skin's name and where to switch it off, and kept in pfUI's load log
-- (/pfcompat log).

-- the registry is there when the skin files load (below in addonskins.xml); the module applies them
pfUI.addonskinner = pfUI.addonskinner or { skins = {}, list = {}, done = {}, api = {} }

function pfUI.addonskinner:RegisterSkin(addon, fn)
  if self.skins[addon] then return end
  self.skins[addon] = fn
  table.insert(self.list, addon)
end

-- a skin that applied everything it can removes itself (some skins call this)
function pfUI.addonskinner:UnregisterSkin(addon)
  self.skins[addon] = nil
end

-- [ SkinActionButton ] a button with an icon: pfUI's border, the icon cut to its middle.
-- (third-party buttons: the skin's own texture setters keep the look)
function pfUI.addonskinner.api.SkinActionButton(frame)
  local btn = type(frame) == "string" and _G[frame] or frame
  if type(btn) ~= "table" or not btn.GetName then return end
  local name = btn:GetName() or ""

  if btn.SetNormalTexture then btn:SetNormalTexture("") end
  local icon = _G[name .. "Icon"] or _G[name .. "_Icon"] or btn.icon or btn.Icon
  if icon then
    icon:SetAllPoints(btn)
    icon:SetTexCoord(.08, .92, .08, .92)
  end
  for _, get in pairs({ "GetHighlightTexture", "GetPushedTexture", "GetCheckedTexture" }) do
    local tex = btn[get] and btn[get](btn)
    if tex then
      tex:SetAllPoints(btn)
      tex:SetTexCoord(.08, .92, .08, .92)
    end
  end
  pfUI.api.CreateBackdrop(btn)
end

pfUI:RegisterModule("addonskinner", function ()
  local skinner = pfUI.addonskinner
  local config = C.addonskinner
  config.disabled = config.disabled or {}
  local prefix = "|cff33ffccpf|rUI Addon Skins: "

  local function Apply(addon)
    local fn = skinner.skins[addon]
    if not fn or skinner.done[addon] or config.disabled[addon] == "1" then return end
    skinner.done[addon] = true
    setfenv(fn, pfUI:GetEnvironment())
    local ok, err = pcall(fn)
    if pfUI.loadlog then
      pfUI.loadlog.order[#pfUI.loadlog.order + 1] = "addonskin:" .. addon
      pfUI.loadlog.status["addonskin:" .. addon] = ok and "ok" or tostring(err)
    end
    if not ok then
      DEFAULT_CHAT_FRAME:AddMessage(prefix .. ("the %s skin failed (%s). It can be switched off in Thirdparty > Addon Skins."):format(addon, tostring(err)))
    elseif config.notifications == "1" then
      DEFAULT_CHAT_FRAME:AddMessage(prefix .. addon .. " skinned")
    end
  end

  local function ApplyLoaded()
    for _, addon in ipairs(skinner.list) do
      if IsAddOnLoaded(addon) then Apply(addon) end
    end
  end

  local frame = CreateFrame("Frame")
  frame:RegisterEvent("PLAYER_LOGIN")
  frame:RegisterEvent("ADDON_LOADED")
  frame:SetScript("OnEvent", pfScript("OnEvent", function(_, event, addon)
    if event == "ADDON_LOADED" then
      if IsLoggedIn() then Apply(addon) end
    else
      ApplyLoaded()
    end
  end))
  -- addons that loaded before pfUI's modules ran
  if IsLoggedIn() then ApplyLoaded() end
end)
