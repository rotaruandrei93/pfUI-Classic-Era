-- Dragon art around the unit frames of elite, rare and world boss units
-- (from pfUI-eliteoverlay, by Shagu; artwork by GaMu-ChAn).
-- Gold dragons for elites (tinted: gold elite, white rare elite, red world boss), silver for rares.
pfUI:RegisterModule("eliteoverlay", function ()
  local path = "Interface\\AddOns\\pfUI\\img\\eliteoverlay\\"
  local looks = {
    worldboss = { "GOLD", .85, .15, .15 },
    rareelite = { "GOLD", 1, 1, 1 },
    elite     = { "GOLD", .75, .6, 0 },
    rare      = { "GRAY", .8, .8, .8 },
  }

  local function Update(unit)
    local position = C.unitframes.eliteoverlay
    local unitstr = (unit.label or "") .. (unit.id or "")
    local look = unitstr ~= "" and position ~= "off" and UnitExists(unitstr) and looks[UnitClassification(unitstr)]

    if not look then
      if unit.dragon then unit.dragon:Hide() end
      return
    end

    local pos = string.upper(position)
    local size = unit:GetWidth() / 1.5
    local key = pos .. look[1] .. look[2] .. size
    if not unit.dragon then
      unit.dragon = CreateFrame("Frame", nil, unit)
      unit.dragon:SetAllPoints(unit)
      unit.dragon:SetFrameLevel(unit:GetFrameLevel() + 8)
      unit.dragon.top = unit.dragon:CreateTexture(nil, "OVERLAY")
      unit.dragon.bottom = unit.dragon:CreateTexture(nil, "OVERLAY")
    end

    if unit.dragon.key ~= key then
      unit.dragon.key = key
      local invert = position == "right" and 1 or -1
      local top, bottom = unit.dragon.top, unit.dragon.bottom
      top:ClearAllPoints()
      top:SetSize(size, size)
      top:SetPoint("TOP" .. pos, unit, "TOP" .. pos, invert * size / 5, size / 7)
      bottom:ClearAllPoints()
      bottom:SetSize(size, size)
      bottom:SetPoint("BOTTOM" .. pos, unit, "BOTTOM" .. pos, invert * size / 5.2, -size / 2.98)
      top:SetTexture(path .. "TOP_" .. look[1] .. "_" .. pos)
      bottom:SetTexture(path .. "BOTTOM_" .. look[1] .. "_" .. pos)
      top:SetVertexColor(look[2], look[3], look[4], 1)
      bottom:SetVertexColor(look[2], look[3], look[4], 1)
    end
    unit.dragon:Show()
  end

  -- runs after each refresh of a unit frame (pfUI's own function, wrapped)
  local RefreshUnit = pfUI.uf.RefreshUnit
  function pfUI.uf:RefreshUnit(unit, component)
    RefreshUnit(self, unit, component)
    if unit and not unit.preview then Update(unit) end
  end

  pfUI.eliteoverlay = { UpdateConfig = function()
    for _, frame in ipairs(pfUI.uf.frames or {}) do
      if frame.dragon then frame.dragon.key = nil end
      Update(frame)
    end
  end }
end)
