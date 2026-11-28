pfUI:RegisterModule("map", function ()
  table.insert(UISpecialFrames, "WorldMapFrame")

  local function UpdateTooltipScale()
    -- load scale data
    local tooltipscale = tonumber(C.appearance.worldmap.tooltipsize)
    local scale = WorldMapFrame:GetScale()

    -- apply tooltip scale
    if tooltipscale > 0 then
      WorldMapTooltip:SetScale(tooltipscale/scale)
    else
      WorldMapTooltip:SetScale(1)
    end
  end

  -- the map to the player's zone: 1.12's SetMapToCurrentZone, or (1.14 has none) the zone's map ID
  local originalZoneSwitch
  local function SwitchToCurrentZone()
    if C_Map and C_Map.GetBestMapForUnit and WorldMapFrame.SetMapID then
      local id = C_Map.GetBestMapForUnit("player")
      if id then WorldMapFrame:SetMapID(id) end
    elseif originalZoneSwitch then
      originalZoneSwitch()
    end
  end

  -- hook SetMapToCurrentZone to allow suppression
  -- (1.12 only: on 1.14 it is Blizzard's, and replacing a Blizzard global taints its callers)
  if not pfUI_Compat114 then
    local pfOrigSetMapToCurrentZone = _G.SetMapToCurrentZone
    originalZoneSwitch = pfOrigSetMapToCurrentZone
    _G.SetMapToCurrentZone = function()
      if C.appearance.worldmap.autozoneswitch == "0" and WorldMapFrame:IsShown() then return end
      pfOrigSetMapToCurrentZone()
    end
  end

  -- register config update handler
  pfUI.map = { UpdateConfig = UpdateTooltipScale }

  -- 1.14: ToggleWorldMap is Blizzard's (M key, minimap button) and already just toggles the
  -- frame; replacing it would taint the map
  if not pfUI_Compat114 then
    function _G.ToggleWorldMap()
      WorldMapFrame:SetShown(not WorldMapFrame:IsShown())
    end
  end

  C.position["WorldMapFrame"] = C.position["WorldMapFrame"] or { alpha = 1.0, scale = pfUI_Compat114 and 0.65 or 0.7 }
  C.position["WorldMapFrame"].parent = nil
  -- 1.14: 0.65 by default, the smallest the top row fits (0.7 was reported too big); a map still at
  -- the old default goes down once
  if pfUI_Compat114 and not C.position["WorldMapFrame"].size065 then
    if C.position["WorldMapFrame"].scale == 0.7 or C.position["WorldMapFrame"].scale == 0.6 then C.position["WorldMapFrame"].scale = 0.65 end
    C.position["WorldMapFrame"].size06 = nil
    C.position["WorldMapFrame"].size065 = true
  end
  local alpha = C.position["WorldMapFrame"].alpha
  local scale = C.position["WorldMapFrame"].scale

  -- 1.14: the map ignores its parent's scale and its canvas does its cursor maths without the
  -- frame's scale, so a scaled map put the cursor in the wrong place. Instead of replacing the
  -- canvas' GetCursorPosition (a Blizzard function), the map keeps scale 1 and is resized; its
  -- canvas is anchored to the frame's edges and refits on OnFrameSizeChanged, Blizzard's own call
  -- after a resize. The scale setting stays a number, saved by pfUI itself.
  local resizeMap = pfUI_Compat114 and WorldMapFrame.OnFrameSizeChanged and true
  -- the canvas sits 11 px in from the sides, 70 from the top and 30 from the bottom; it is sized
  -- to the map art's shape (1002 x 668 at full size), or the art leaves an empty strip beside it
  local baseW, baseH = WorldMapFrame:GetSize()
  local artW, artH = baseW - 22, baseH - 100
  -- the smallest map that holds the top row (Switch to current zone, Continent, Zone, Zoom Out,
  -- about 670 px) and the largest the screen holds
  local function MinScale() return math.min(1, (672 - 22) / artW) end
  local function MaxScale()
    local w, h = UIParent:GetWidth() or 0, UIParent:GetHeight() or 0
    if w <= 0 or h <= 0 then return 2 end
    return math.max(MinScale(), math.min((w - 40 - 22) / artW, (h - 40 - 100) / artH))
  end
  local function ApplyScale(s)
    scale = s or scale or .85
    if resizeMap then scale = math.max(MinScale(), math.min(MaxScale(), scale)) end
    -- 1.14 (build 61): resized again (build 51 kept Blizzard's full size, which was too big in the
    -- game). Its canvas works out the cursor with the frame's scale taken as 1 (raw
    -- GetCursorPosition / the canvas' own scale against Child:GetLeft()), so the map keeps scale 1
    -- and is resized; the canvas then sets its zoom levels from its new size (OnCanvasSizeChanged,
    -- now and on the next frame, once the game has laid the frame out). The area outline was
    -- reported off at a resized map in build 50: to be checked again in the game.
    if resizeMap then
      WorldMapFrame:SetScale(1)
      WorldMapFrame:SetSize(22 + artW * scale, 100 + artH * scale)
      WorldMapFrame:OnFrameSizeChanged()
      -- again on the next frame: the canvas reads its own size, which follows the frame's only
      -- once the game has laid the frame out; read at once it can still be the old one, and the
      -- area highlight (placed from it) then came out at the old scale
      RunNextFrame(function() WorldMapFrame:OnFrameSizeChanged() end)
    else
      WorldMapFrame:SetScale(scale)
    end
  end
  local function SaveMap(frame)
    if resizeMap then
      SaveMovable(frame)
      C.position["WorldMapFrame"].scale = scale
    else
      SaveMovable(frame, true)
    end
  end

  -- the hooks go on once, however often the loader runs: turtle-wow.lua also
  -- calls it, outside of an event
  local hooked

  local pfMapLoader = CreateFrame("Frame")
  pfMapLoader:RegisterEvent("PLAYER_ENTERING_WORLD")
  pfMapLoader:SetScript("OnEvent", pfScript("OnEvent", function()
    -- do not load if other map addon is loaded
    if Cartographer then return end
    if METAMAP_TITLE then return end

    -- (1.14: the map is not one of Blizzard's managed panels; adding it to UIPanelWindows would
    -- put an addon-made entry into Blizzard's panel layout)
    if not pfUI_Compat114 then UIPanelWindows["WorldMapFrame"] = { area = "center" } end

    WorldMapFrame:SetMovable(true)
    WorldMapFrame:EnableMouse(true)
    WorldMapFrame:RegisterForDrag("LeftButton")

    if not hooked then
      hooked = true
      local groupPinsSized

      WorldMapFrame:HookScript("OnShow", pfScript("OnShow", function()
        -- customize
        this:EnableKeyboard(false)
        this:EnableMouseWheel(1)

        -- set back to default scale
        ApplyScale(scale or .85)

        -- always switch to current zone when opening the map (1.14's map does that itself)
        if not pfUI_Compat114 then SwitchToCurrentZone() end

        -- (1.14: party and raid members' icons are 16 like the player's arrow, but fill their square
        -- with a bright ring and looked huge; made smaller through the provider's own
        -- SetUnitPinSize, as Blizzard's battlefield map does, once)
        if pfUI_Compat114 and not groupPinsSized and this.dataProviders then
          for provider in pairs(this.dataProviders) do
            if type(provider) == "table" and provider.SetUnitPinSize and provider.GetUnitPinSizesTable then
              provider:SetUnitPinSize("party", 11)
              provider:SetUnitPinSize("raid", 11)
              groupPinsSized = true
            end
          end
        end
      end))

      local function MapWheel(delta)
        if not delta then return end
        if IsShiftKeyDown() then
          alpha = Clamp(WorldMapFrame:GetAlpha() + delta/10, 0.1, 1.0)
          WorldMapFrame:SetAlpha(alpha)
        end

        if IsControlKeyDown() then
          local oldscale = resizeMap and scale or WorldMapFrame:GetScale()
          local point, rel, relpoint, offx, offy = WorldMapFrame:GetPoint()
          scale = Clamp(oldscale + delta/10, 0.1, 2.0)
          -- 1.14 (a resize): not smaller than the row of controls at the top needs, not larger than
          -- the screen (the video of build 62: the row spilled out, the map outgrew the screen)
          if resizeMap then scale = Clamp(scale, MinScale(), MaxScale()) end

          -- recalculate world frame position based on old and new scale
          if point == "TOPLEFT" and relpoint == "TOPLEFT" and not resizeMap then
            offx = offx*oldscale/scale
            offy = offy*oldscale/scale
            -- Anchor to the parent (3-arg SetPoint) rather than re-using the frame
            -- GetPoint handed back. Re-anchoring to `rel` throws
            -- "<unnamed> is dependent on this" as soon as anything else has anchored
            -- itself to WorldMapFrame, which aborts the whole zoom handler. The
            -- parent-relative form is also what LoadMovable/SaveMovable already
            -- assume: SaveMovable stores only xpos/ypos, with no relative frame.
            WorldMapFrame:SetPoint(point, offx, offy)
          end

          ApplyScale(scale)
          UpdateTooltipScale()
        end

        SaveMap(WorldMapFrame)
      end

      WorldMapFrame:HookScript("OnMouseWheel", pfScript("OnMouseWheel", function() MapWheel(arg1) end))
      -- 1.14: the wheel lands on the map canvas (which also zooms the map itself)
      if WorldMapFrame.ScrollContainer and WorldMapFrame.ScrollContainer.HookScript then
        WorldMapFrame.ScrollContainer:HookScript("OnMouseWheel", pfScript("OnMouseWheel", function(_, delta)
          if IsShiftKeyDown() or IsControlKeyDown() then MapWheel(delta) end
        end))
      end

      WorldMapFrame:HookScript("OnDragStart", pfScript("OnDragStart", function()
        WorldMapFrame:StartMoving()
      end))

      WorldMapFrame:HookScript("OnDragStop",pfScript("OnDragStop", function()
        WorldMapFrame:StopMovingOrSizing()
        SaveMap(this)
      end))
    end

    WorldMapFrame:SetAlpha(alpha)
    ApplyScale(scale)
    UpdateTooltipScale()

    WorldMapFrame:ClearAllPoints()
    WorldMapFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    local canvas = WorldMapFrame.ScrollContainer
    if canvas then
      -- 1.14 map (a MapCanvas): the canvas is anchored inside it. Only the black fullscreen
      -- backdrop goes (the scale is a resize, see ApplyScale).
      local blackout = WorldMapFrame.BlackoutFrame
      if blackout then
        blackout:Hide()
        blackout:SetAlpha(0)
        blackout:EnableMouse(false)
      end
    else
      local wmWidth, wmHeight = (WorldMapButton or WorldMapFrame):GetSize()
      WorldMapFrame:SetSize(wmWidth + 15, wmHeight + 55)
    end
    LoadMovable(WorldMapFrame)
    -- (LoadMovable puts the saved scale on the frame; on 1.14 that is a size)
    if resizeMap then ApplyScale(scale) end

    -- 1.14: the yellow outline of the area under the cursor (the game's MapHighlight pin). On the
    -- RavenCraft / CapyCraft client Kalimdor's outline on the world map is drawn beside it (the same
    -- without pfUI: the game's own data); it is moved onto Kalimdor's area after each of the game's
    -- refreshes. Map > "Outline The Area Under The Cursor" turns all outlines off. The pin itself is
    -- left alone: only its texture is placed or hidden.
    local KALIMDOR = 1414 -- (Kalimdor's map ID on the Classic Era client)
    -- a continent's rect on the world map from its zones: each zone's rect on the continent's map
    -- and on the world map gives the scale and offset between the two; averaged over the zones
    pfUI.map.TrueRect = pfUI.map.TrueRect or function(cont, world)
      local zones = C_Map.GetMapChildrenInfo and C_Map.GetMapChildrenInfo(cont, Enum.UIMapType.Zone)
      local sx, ox, sy, oy, n = 0, 0, 0, 0, 0
      for _, z in ipairs(zones or {}) do
        local la, lb, lc, ld = C_Map.GetMapRectOnMap(z.mapID, cont)
        local wa, wb, wc, wd = C_Map.GetMapRectOnMap(z.mapID, world)
        if la and wa and lb - la > .01 and ld - lc > .01 then
          local bx, by = (wb - wa) / (lb - la), (wd - wc) / (ld - lc)
          sx, ox = sx + bx, ox + (wa - bx * la)
          sy, oy = sy + by, oy + (wc - by * lc)
          n = n + 1
        end
      end
      if n == 0 then return C_Map.GetMapRectOnMap(cont, world) end
      sx, ox, sy, oy = sx / n, ox / n, sy / n, oy / n
      return ox, ox + sx, oy, oy + sy
    end
    -- (run after each of the game's refreshes of the outline pin; reachable for the offline test)
    pfUI.map.FixOutline = pfUI.map.FixOutline or function(self)
            if C.appearance.worldmap.outline == "0" then self.HighlightTexture:Hide() return end
            -- the world map's own outline (a continent under the cursor) is drawn beside the
            -- continent by the game itself (seen without pfUI too); there it is hidden, the zone
            -- outlines of a continent's map are right and stay
            local map = self.GetMap and self:GetMap()
            local id = map and map.GetMapID and map:GetMapID()
            local info = id and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(id)
            local world = Enum and Enum.UIMapType and info and (info.mapType == Enum.UIMapType.World or info.mapType == Enum.UIMapType.Cosmic)
            local diag = { id = id, mapType = info and info.mapType, world = world, time = GetTime() }
            pfUI.map.lastOutline = diag
            if not world then return end
            -- Kalimdor's outline is placed by the game beside Kalimdor: it goes onto the area the
            -- game gives for Kalimdor on this map (GetMapRectOnMap: the data its zones and the
            -- player arrow are placed by). Eastern Kingdoms' is right and stays as the game drew it.
            -- (Kalimdor under the cursor: the cursor inside Kalimdor's area)
            local tex = self.HighlightTexture
            if not tex:IsShown() or not C_Map.GetMapRectOnMap then return end
            -- (both values: "a and f()" keeps only f's first, which left y nil -- the cause of
            -- build 65's usage error too)
            if not map.GetNormalizedCursorPosition then return end
            local x, y = map:GetNormalizedCursorPosition()
            diag.x, diag.y, diag.shown = x, y, tex:IsShown()
            if type(x) ~= "number" or type(y) ~= "number" then return end
            -- (only on the map Kalimdor is part of: the game refuses the question for another)
            local kalimdor = C_Map.GetMapInfo(KALIMDOR)
            diag.kalimdor = kalimdor and kalimdor.name
            diag.parent = kalimdor and kalimdor.parentMapID
            if not kalimdor or kalimdor.parentMapID ~= id then return end
            -- (the game's own rect for Kalimdor on this map is the wrong one -- /pfmap on RavenCraft:
            -- -0.186 .. 0.634, where the outline is drawn. Its zones are placed right (and the player
            -- arrow): Kalimdor's true rect follows from where its zones are on both maps)
            local minX, maxX, minY, maxY = pfUI.map.TrueRect(KALIMDOR, id)
            diag.parent, diag.rect = kalimdor and kalimdor.parentMapID, { minX, maxX, minY, maxY }
            diag.gamerect = { C_Map.GetMapRectOnMap(KALIMDOR, id) }
            local p1, _, _, ox, oy = tex:GetPoint(1)
            diag.game = { p1, ox, oy, tex:GetWidth(), tex:GetHeight(), self:GetWidth(), self:GetHeight() }
            if not (minX and maxX and minY and maxY) then tex:Hide() return end
            if x < minX or x > maxX or y < minY or y > maxY then return end
            local w, h = self:GetWidth(), self:GetHeight()
            if maxX > minX and maxY > minY and w > 0 and h > 0 then
              tex:ClearAllPoints()
              tex:SetPoint("TOPLEFT", self, "TOPLEFT", minX * w, -minY * h)
              tex:SetSize((maxX - minX) * w, (maxY - minY) * h)
              diag.applied = true
            else
              tex:Hide()
            end
          end
    if pfUI_Compat114 and WorldMapFrame.EnumeratePinsByTemplate and not pfUI.map.outlineHooked then
      for pin in WorldMapFrame:EnumeratePinsByTemplate("MapHighlightPinTemplate") do
        if pin.Refresh and pin.HighlightTexture then
          pfUI.map.outlineHooked = true
          hooksecurefunc(pin, "Refresh", pfUI.map.FixOutline)
        end
      end
    end

    -- 1.14: Blizzard registers the map as a panel (with maximizePoint) and centres it on every
    -- open (ToggleWorldMap -> MaximizeUIPanel); pfUI's saved place and size go back on after that
    if pfUI_Compat114 and not pfUI.map.maximizeHooked then
      pfUI.map.maximizeHooked = true
      hooksecurefunc("MaximizeUIPanel", function(frame)
        if frame ~= WorldMapFrame then return end
        LoadMovable(WorldMapFrame)
        if resizeMap then ApplyScale(scale) end
      end)
    end

    -- skin
    WorldMapFrameCloseButton:SetPoint("TOPRIGHT", WorldMapFrame, "TOPRIGHT", 0, 0)
    CreateBackdrop(WorldMapFrame)
    CreateBackdropShadow(WorldMapFrame)

    if BlackoutWorld then BlackoutWorld:Hide() end
    StripTextures(WorldMapFrame)
    -- 1.14 draws the map border in a child frame
    if WorldMapFrame.BorderFrame then StripTextures(WorldMapFrame.BorderFrame) end

    if WorldMapZoomOutButton then SkinButton(WorldMapZoomOutButton) end
    SkinCloseButton(WorldMapFrameCloseButton, WorldMapFrame, -3, -3)

    -- "Switch to current zone" toggle (left side of titlebar)
    if not pfUI.map.autozoneswitch then
      local btn = CreateFrame("CheckButton", "pfUI_map_autozoneswitch", WorldMapFrame, "UICheckButtonTemplate")
      btn:SetNormalTexture("")
      btn:SetPushedTexture("")
      btn:SetHighlightTexture("")
      btn.text = _G["pfUI_map_autozoneswitchText"]
      CreateBackdrop(btn, nil, true)
      btn:SetSize(14, 14)
      if false then
      else
        if WorldMapContinentDropDown then
          btn:SetPoint("RIGHT", WorldMapContinentDropDown, "LEFT", -8, 2)
        else
          btn:SetPoint("TOPLEFT", WorldMapFrame, "TOPLEFT", 160, -6)
        end
        btn.text:ClearAllPoints()
        btn.text:SetPoint("RIGHT", btn, "LEFT", -4, 1)
        btn.text:SetJustifyH("RIGHT")
      end
      btn.text:SetText(T["Switch to current zone"])
      btn:SetScript("OnShow", pfScript("OnShow", function()
        this:SetChecked(C.appearance.worldmap.autozoneswitch == "1")
      end))
      btn:SetScript("OnClick", pfScript("OnClick", function()
        if this:GetChecked() then
          C.appearance.worldmap.autozoneswitch = "1"
          SwitchToCurrentZone()
        else
          C.appearance.worldmap.autozoneswitch = "0"
        end
      end))
      pfUI.map.autozoneswitch = btn
    end
    if WorldMapContinentDropDown then SkinDropDown(WorldMapContinentDropDown) end
    if WorldMapZoneDropDown then SkinDropDown(WorldMapZoneDropDown) end
    if WorldMapZoneMinimapDropDown then
      SkinDropDown(WorldMapZoneMinimapDropDown)
    end
    -- 1.14: Blizzard places the title, the drop down row, the zoom hint and the close button at
    -- fixed distances for a 1024 px wide map; a smaller map gets them inside its own edges. The
    -- drop down row starts at the left edge, and the Battle Map drop down goes to the strip below
    -- the map (beside "Switch to current zone"), as the row is too wide for a small map
    if resizeMap and not pfUI.map.laidOut then
      pfUI.map.laidOut = true
      local border = WorldMapFrame.BorderFrame
      for _, region in ipairs(border and { border:GetRegions() } or {}) do
        if region:GetObjectType() == "FontString" and region:GetText() == WORLD_MAP then
          region:ClearAllPoints()
          region:SetPoint("TOP", WorldMapFrame, "TOP", 0, -8)
        end
      end
      -- (the row as on 1.12: "Switch to current zone", Continent, Zone and Zoom Out across the top,
      -- the first drop down left of the middle; the title goes, as 1.12 had none)
      for _, region in ipairs(border and { border:GetRegions() } or {}) do
        if region:GetObjectType() == "FontString" and region:GetText() == WORLD_MAP then region:SetAlpha(0) end
      end
      if WorldMapContinentDropDown then
        WorldMapContinentDropDown:ClearAllPoints()
        WorldMapContinentDropDown:SetPoint("TOPRIGHT", WorldMapFrame, "TOP", 30, -30)
      end
      if WorldMapMagnifyingGlassButton then
        WorldMapMagnifyingGlassButton:ClearAllPoints()
        WorldMapMagnifyingGlassButton:SetPoint("TOPLEFT", WorldMapFrame.ScrollContainer, "TOPLEFT", 4, -4)
      end
      local battle = WorldMapZoneMinimapDropDown
      if battle then
        battle:ClearAllPoints()
        battle:SetPoint("BOTTOM", WorldMapFrame, "BOTTOM", 40, -3)
        for _, region in ipairs({ battle:GetRegions() }) do
          if region:GetObjectType() == "FontString" and region:GetText() == BATTLEFIELD_MINIMAP then
            region:ClearAllPoints()
            region:SetPoint("RIGHT", battle.backdrop or battle, "LEFT", -6, 0)
          end
        end
      end
    end

    if WorldMapZoneDropDown and not WorldMapZoneDropDown.pfMoved then
      -- once: this runs on every zone change
      WorldMapZoneDropDown.pfMoved = true
      local point, anchor, anchorPoint, x, y = WorldMapZoneDropDown:GetPoint()
      if point then
        WorldMapZoneDropDown:ClearAllPoints()
        WorldMapZoneDropDown:SetPoint(point, anchor, anchorPoint, x+8, y)
      end
    end

    -- coordinates
    if not WorldMapButton.coords then
      WorldMapButton.coords = CreateFrame("Frame", "pfWorldMapButtonCoords", WorldMapButton)
      WorldMapButton.coords.text = WorldMapButton.coords:CreateFontString(nil, "OVERLAY")
      if resizeMap then
        -- (as on 1.12 with pfQuest: "Cursor:" below the map on the left, "Player:" on the right)
        WorldMapButton.coords.text:SetPoint("BOTTOMLEFT", WorldMapFrame, "BOTTOMLEFT", 12, 9)
        WorldMapButton.coords.player = WorldMapButton.coords:CreateFontString(nil, "OVERLAY")
        WorldMapButton.coords.player:SetPoint("BOTTOMRIGHT", WorldMapFrame, "BOTTOMRIGHT", -12, 9)
        WorldMapButton.coords.player:SetFont(pfUI.font_default, C.global.font_size, "OUTLINE")
        WorldMapButton.coords.player:SetTextColor(1, .82, 0)
        WorldMapButton.coords.text:SetTextColor(1, .82, 0)
      else
        WorldMapButton.coords.text:SetPoint("BOTTOMRIGHT", WorldMapButton, "BOTTOMRIGHT", -10, 10)
      end
      WorldMapButton.coords.text:SetFont(pfUI.font_default, C.global.font_size, "OUTLINE")
      if not resizeMap then WorldMapButton.coords.text:SetTextColor(1, 1, 1) end
      WorldMapButton.coords.text:SetJustifyH(resizeMap and "LEFT" or "RIGHT")

      WorldMapButton.coords:SetScript("OnUpdate", pfScript("OnUpdate", function()
        -- (20 times a second, the texts only set when they change: every frame this built new
        -- texts and a new player position each time, while the map was open)
        if (this.tick or 0) > GetTime() then return end
        this.tick = GetTime() + .05
        local width, height = WorldMapButton:GetSize()
        local mx, my = WorldMapButton:GetCenter()
        local scale  = WorldMapButton:GetEffectiveScale()
        local x, y   = GetCursorPosition()

        if mx and my then
          mx = (( x / scale ) - ( mx - width / 2)) / width * 100
          my = (( my + height / 2 ) - ( y / scale )) / height * 100
        end

        -- 1.14: the map canvas knows the cursor position on the map itself
        if WorldMapFrame.GetNormalizedCursorPosition then
          local nx, ny = WorldMapFrame:GetNormalizedCursorPosition()
          if nx and ny then mx, my = nx * 100, ny * 100 end
        end

        local inside = mx and my and mx >= 0 and mx <= 100 and my >= 0 and my <= 100 and WorldMapButton:IsMouseOver()
        local function Set(fs, text)
          if fs.pfText ~= text then fs.pfText = text; fs:SetText(text) end
        end
        if resizeMap then
          Set(WorldMapButton.coords.text, inside and format("%s: %.1f / %.1f", T["Cursor"], mx, my) or (T["Cursor"] .. ": N/A"))
          local pos = C_Map and C_Map.GetPlayerMapPosition and WorldMapFrame.GetMapID and WorldMapFrame:GetMapID()
            and C_Map.GetPlayerMapPosition(WorldMapFrame:GetMapID(), "player")
          local px, py
          if pos and pos.GetXY then px, py = pos:GetXY() end
          Set(WorldMapButton.coords.player, px and px > 0 and format("%s: %.1f / %.1f", T["Player"], px * 100, py * 100) or (T["Player"] .. ": N/A"))
        elseif inside then
          Set(WorldMapButton.coords.text, format('%.1f / %.1f', mx, my))
        else
          Set(WorldMapButton.coords.text, "")
        end
      end))
    end
  end))

  pfUI.map.loader = pfMapLoader

  -- /pfmap: what the world map outline correction saw the last time the outline was drawn
  -- (hover Kalimdor on the world map, then type /pfmap)
  _G.SLASH_PFMAP1 = "/pfmap"
  _G.SlashCmdList.PFMAP = function()
    local say = function(t) DEFAULT_CHAT_FRAME:AddMessage("|cff33ffccpfmap|r " .. t) end
    say("hooked: " .. tostring(pfUI.map.outlineHooked))
    local d = pfUI.map.lastOutline
    if not d then say("no outline drawn yet (hover a continent on the world map)") return end
    local function fmt(t) if type(t) ~= "table" then return tostring(t) end local o = {} for i = 1, 7 do o[i] = type(t[i]) == "number" and format("%.3f", t[i]) or tostring(t[i]) end return table.concat(o, " ") end
    say(format("map %s type %s world %s, cursor %s %s, shown %s", tostring(d.id), tostring(d.mapType), tostring(d.world), tostring(d.x), tostring(d.y), tostring(d.shown)))
    say(format("Kalimdor %s parent %s, rect %s (game's %s)", tostring(d.kalimdor), tostring(d.parent), fmt(d.rect), fmt(d.gamerect)))
    say(format("game placed it %s, applied %s", fmt(d.game), tostring(d.applied)))
  end
end)