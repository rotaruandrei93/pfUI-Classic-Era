pfUI:RegisterModule("gryphons", function ()
  pfUI.gryphons = {
    frames = {
      -- named, so unlock mode can move them (from pfUI-CustomMedia, by Mr_Rosh)
      left = CreateFrame("Frame", "pfGryphonLeft", UIParent),
      right = CreateFrame("Frame", "pfGryphonRight", UIParent),
    }
  }

  pfUI.gryphons.textures = {
    ["None"] = nil,
    ["Gryphon"] = "Interface\\MainMenuBar\\UI-MainMenuBar-EndCap-Dwarf",
    ["Lion"] = "Interface\\MainMenuBar\\UI-MainMenuBar-EndCap-Human",
    -- the pfUI-CustomMedia set (by Mr_Rosh, MIT)
    ["Gryphon Dragonflight"] = "Interface\\AddOns\\pfUI\\img\\custommedia\\gryphons\\GryphonDragonflight",
    ["Gryphon Forever"] = "Interface\\AddOns\\pfUI\\img\\custommedia\\gryphons\\GryphonForever",
    ["Gryphon Forever Mono"] = "Interface\\AddOns\\pfUI\\img\\custommedia\\gryphons\\GryphonForeverMono",
    ["Lion Dragonflight"] = "Interface\\AddOns\\pfUI\\img\\custommedia\\gryphons\\LionDragonflight",
    ["Lion Forever"] = "Interface\\AddOns\\pfUI\\img\\custommedia\\gryphons\\LionForever",
    ["Lion Forever Mono"] = "Interface\\AddOns\\pfUI\\img\\custommedia\\gryphons\\LionForeverMono",
    ["Winged Lion"] = "Interface\\AddOns\\pfUI\\img\\custommedia\\gryphons\\wingedlion",
    ["Dragon Dragonflight"] = "Interface\\AddOns\\pfUI\\img\\custommedia\\gryphons\\DragonDragonflight",
    ["Dragon Forever"] = "Interface\\AddOns\\pfUI\\img\\custommedia\\gryphons\\DragonForever",
    ["Dragon Forever Mono"] = "Interface\\AddOns\\pfUI\\img\\custommedia\\gryphons\\DragonForeverMono",
    ["Diablo 1"] = "Interface\\AddOns\\pfUI\\img\\custommedia\\gryphons\\diablo1",
    ["Diablo 2"] = "Interface\\AddOns\\pfUI\\img\\custommedia\\gryphons\\diablo2",
    ["Diablo 3"] = "Interface\\AddOns\\pfUI\\img\\custommedia\\gryphons\\diablo3",
    ["Diablo 4"] = "Interface\\AddOns\\pfUI\\img\\custommedia\\gryphons\\diablo4",
    ["Dwarf"] = "Interface\\AddOns\\pfUI\\img\\custommedia\\gryphons\\dwarf",
    ["Ghoul"] = "Interface\\AddOns\\pfUI\\img\\custommedia\\gryphons\\ghoul",
    ["Gnome"] = "Interface\\AddOns\\pfUI\\img\\custommedia\\gryphons\\gnome",
    ["Human"] = "Interface\\AddOns\\pfUI\\img\\custommedia\\gryphons\\human",
    ["Leaf"] = "Interface\\AddOns\\pfUI\\img\\custommedia\\gryphons\\Leaf",
    ["Murloc"] = "Interface\\AddOns\\pfUI\\img\\custommedia\\gryphons\\murloc",
    ["Murloc 2"] = "Interface\\AddOns\\pfUI\\img\\custommedia\\gryphons\\murloc2",
    ["Night Elf"] = "Interface\\AddOns\\pfUI\\img\\custommedia\\gryphons\\nightelf",
    ["Octopus"] = "Interface\\AddOns\\pfUI\\img\\custommedia\\gryphons\\octopus",
    ["Orc"] = "Interface\\AddOns\\pfUI\\img\\custommedia\\gryphons\\orc",
    ["Skull"] = "Interface\\AddOns\\pfUI\\img\\custommedia\\gryphons\\skull",
    ["Skull 2"] = "Interface\\AddOns\\pfUI\\img\\custommedia\\gryphons\\skull2",
    ["Squid"] = "Interface\\AddOns\\pfUI\\img\\custommedia\\gryphons\\SquidModDefault",
    ["Tauren"] = "Interface\\AddOns\\pfUI\\img\\custommedia\\gryphons\\tauren",
    ["Troll"] = "Interface\\AddOns\\pfUI\\img\\custommedia\\gryphons\\troll",
    ["Turtle"] = "Interface\\AddOns\\pfUI\\img\\custommedia\\gryphons\\turtle",
  }

  pfUI.gryphons.UpdateConfig = function()
    for position, frame in pairs(pfUI.gryphons.frames) do
      -- "No Anchor" (or a bar that is not there) is not a frame: the screen is the anchor then
      local anchor = _G[C.bars.gryphons["anchor_"..position]] or UIParent
      local texture = pfUI.gryphons.textures[C.bars.gryphons.texture]
      local r, g, b, a = GetStringColor(C.bars.gryphons.color)
      local size = tonumber(C.bars.gryphons.size) or 50
      local offset_h = tonumber(C.bars.gryphons.offset_h) or 0
      local offset_v = tonumber(C.bars.gryphons.offset_v) or 0
      local relative = "BOTTOM"..string.upper(position)

      frame:SetParent(anchor)
      frame:SetWidth(size)
      frame:SetHeight(size)
      frame:ClearAllPoints()
      frame:SetPoint(relative, anchor, relative, (position == "right" and -1 or 1) * offset_h, offset_v)
      -- a position set in unlock mode wins over the anchor
      UpdateMovable(frame, true)
      frame:SetFrameLevel(128)

      frame.texture = frame.texture or frame:CreateTexture(nil, "OVERLAY")
      frame.texture:SetTexture(texture)
      frame.texture:SetVertexColor(r, g, b, a)
      frame.texture:SetAllPoints()

      if position == "right" then
        frame.texture:SetTexCoord(1, 0, 0, 1)
      end

      frame:SetShown(texture)
    end
  end

  pfUI.gryphons.UpdateConfig()
end)
