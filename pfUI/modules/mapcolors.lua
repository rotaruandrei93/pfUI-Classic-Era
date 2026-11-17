-- adds class colored circles on world and battlefield map
pfUI:RegisterModule("mapcolors", function ()
  if pfUI_Compat114 then
    -- 1.14: no per-member map buttons. The world and battlefield maps draw the group on one
    -- UnitPositionFrame pin, which has Blizzard's own appearance API: class colours stay set,
    -- the textures Blizzard puts back on show and on every roster change, so pfUI's circles are
    -- set again after that. The names in the map tooltip keep Blizzard's colour.
    local styled = setmetatable({}, { __mode = "k" })
    local function Textures(pin)
      pin:SetPinTexture("party", pfUI.media["img:circleparty"])
      pin:SetPinTexture("raid", pfUI.media["img:circleraid"])
    end
    local function StyleMap(map)
      if not map or not map.EnumeratePinsByTemplate then return end
      for pin in map:EnumeratePinsByTemplate("GroupMembersPinTemplate") do
        if not styled[pin] and pin.SetUseClassColor and pin.UpdateAppearanceData then
          styled[pin] = true
          pin:SetUseClassColor("party", true)
          pin:SetUseClassColor("raid", true)
          hooksecurefunc(pin, "UpdateAppearanceData", Textures)
          Textures(pin)
        end
      end
    end
    if WorldMapFrame then
      WorldMapFrame:HookScript("OnShow", pfScript("OnShow", function() StyleMap(WorldMapFrame) end))
      StyleMap(WorldMapFrame)
    end
    HookAddon("Blizzard_BattlefieldMap", function()
      local map = _G.BattlefieldMapFrame
      if not map then return end
      map:HookScript("OnShow", pfScript("OnShow", function() StyleMap(map) end))
      StyleMap(map)
    end)
    return
  end

  local button_cache = {}

  local function Initialize(unit_button_name)
    local texture_size = tonumber(C.appearance.worldmap.groupcircles)
    for i=1, MAX_PARTY_MEMBERS do
      local frame_name = unit_button_name.."Party"..i
      local frame = _G[frame_name]
      if not frame then break end -- 1.14 has no per-member map buttons
      frame.icon = _G[frame_name.."Icon"]
      frame.icon:SetTexture(pfUI.media["img:circleparty"])
      frame.icon:SetVertexColor(.5, 1, .5)
      SetAllPointsOffset(frame.icon, frame, texture_size, -texture_size)
      -- populate cache to default values
      button_cache[frame_name] = {
        r = .5, g = 1, b = .5
      }
    end

    for i=1, MAX_RAID_MEMBERS do
      local frame_name = unit_button_name.."Raid"..i
      local frame = _G[frame_name]
      if not frame then break end -- 1.14 has no per-member map buttons
      frame.icon = _G[frame_name.."Icon"]
      frame.icon:SetTexture(pfUI.media["img:circleraid"])
      frame.icon:SetVertexColor(.5, 1, .5)
      SetAllPointsOffset(frame.icon, frame, texture_size, -texture_size)
      -- populate cache to default values
      button_cache[frame_name] = {
        inParty = false,
        r = .5, g = 1, b = .5
      }
    end
  end

  local function GetTextureColor(frame)
    if UnitExists(frame.unit) then
      local _, r, g, b = GetUnitColor(frame.unit)
      return r, g, b
    else
      return .5, 1, .5
    end
  end

  local function UpdateTexture(frame, inParty)
    if inParty then
      frame.icon:SetTexture(pfUI.media["img:circleparty"])
    else
      frame.icon:SetTexture(pfUI.media["img:circleraid"])
    end
  end

  local function UpdateUnitFrames(unit_button_name)
    if IsInRaid() then
      for i=1, MAX_RAID_MEMBERS do
        local frame_name = unit_button_name.."Raid"..i
        local frame = _G[frame_name]
        local cache = button_cache[frame_name]
        if frame.unit then
          local inParty = UnitInParty(frame.unit)
          if inParty ~= cache.inParty then
            cache.inParty = inParty
            UpdateTexture(frame, cache.inParty)
          end
          local r, g, b = GetTextureColor(frame)
          if r ~= cache.r or g ~= cache.g or b ~= cache.b then
            cache.r, cache.g, cache.b = r, g, b
            frame.icon:SetVertexColor(cache.r, cache.g, cache.b)
          end
        end
      end
    elseif IsInGroup() then
      for i=1, MAX_PARTY_MEMBERS do
        local frame_name = unit_button_name.."Party"..i
        local frame = _G[frame_name]
        local cache = button_cache[frame_name]
        if frame.unit then
          local r, g, b = GetTextureColor(frame)
          if r ~= cache.r or g ~= cache.g or b ~= cache.b then
            cache.r, cache.g, cache.b = r, g, b
            frame.icon:SetVertexColor(cache.r, cache.g, cache.b)
          end
        end
      end
    end
  end

  local function ColorizeName(frame)
    local class = UnitClassBase(frame.unit)
    local color = PFUI_CLASS_COLORS[class]
    frame.name = frame.name or UnitName(frame.unit)
    frame.name = '|c'..color.colorStr..frame.name..'|r'
  end

  local function UpdateUnitColors(unit_button_name, tooltip)
    local tooltipText = ""
    if unit_button_name == 'WorldMap' then
      -- check player
      if WorldMapPlayer:IsMouseOver() then
        ColorizeName(WorldMapPlayer)
        tooltipText = WorldMapPlayer.name
      end
    end

    -- check party
    for i=1, MAX_PARTY_MEMBERS do
      local frame = _G[unit_button_name.."Party"..i]
      if frame:IsVisible() and frame:IsMouseOver() then
        ColorizeName(frame)
        tooltipText = tooltipText.."\n"..frame.name
      end
    end

    --check Raid
    for i=1, MAX_RAID_MEMBERS do
      local frame = _G[unit_button_name.."Raid"..i]
      if frame:IsVisible() and frame:IsMouseOver() then
        ColorizeName(frame)
        tooltipText = tooltipText.."\n"..frame.name
      end
    end

    tooltip:SetText(tooltipText)
    tooltip:Show()
  end

  -- WorldMap
  Initialize('WorldMap')
  hooksecurefunc('WorldMapButton_OnUpdate', function()
    if ( this.tick or .5) > GetTime() then return else this.tick = GetTime() + .5 end
    UpdateUnitFrames('WorldMap')
  end)

  if C.appearance.worldmap.colornames == "1" then
    hooksecurefunc('WorldMapUnit_OnEnter', function()
      if ( this.tick or .5) > GetTime() then return else this.tick = GetTime() + .5 end
      UpdateUnitColors('WorldMap', WorldMapTooltip)
    end)
  end

  -- BattlefieldMinimap
  HookAddon("Blizzard_BattlefieldMinimap", function()
    Initialize('BattlefieldMinimap')

    hooksecurefunc('BattlefieldMinimap_OnUpdate', function()
      if ( this.tick or .5) > GetTime() then return else this.tick = GetTime() + .5 end
      UpdateUnitFrames('BattlefieldMinimap')
    end)

    if C.appearance.worldmap.colornames == "1" then
      hooksecurefunc('BattlefieldMinimapUnit_OnEnter', function()
        if ( this.tick or .5) > GetTime() then return else this.tick = GetTime() + .5 end
        UpdateUnitColors('BattlefieldMinimap', GameTooltip)
      end)
    end
  end)
end)
