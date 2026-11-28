pfUI:RegisterSkin("Turtle Shop", function ()
  -- the shop of Turtle WoW, and of servers built on the same client changes (Ravencraft: the same
  -- ShopFrame names). It can be made after pfUI loads (on first open): pfUI waits for it.
  local function Skin()

  local rawborder, border = GetBorderSize()
  local bpad = rawborder > 1 and border - GetPerfectPixel() or GetPerfectPixel()

  -- ============================================================
  --  Helper: skin the 8 entry frames
  -- ============================================================
  -- Every card the same pfUI box (reported: some cards were black boxes, others the item's picture
  -- with its own grey rounded frame drawn in). The card's own frame art goes; a picture as large as
  -- the card stays inside the box, its drawn-in frame cropped away (again each time the shop sets a
  -- new picture); 3D models stay as they are, on the same box.
  local CROP = { .05, .95, .04, .96 }
  local function IsPicture(region, entry)
    if not (region.GetObjectType and region:GetObjectType() == "Texture") then return end
    if region == rawget(entry, "pfCardBox") then return end
    -- (sizes from the corners: a texture anchored on all sides can report no width of its own)
    local function Size(f)
      local l, r, t, b = f:GetLeft(), f:GetRight(), f:GetTop(), f:GetBottom()
      if l and r and t and b then return r - l, t - b end
      return f:GetWidth() or 0, f:GetHeight() or 0
    end
    local w, h = Size(region)
    local ew, eh = Size(entry)
    return ew > 0 and eh > 0 and w >= ew * .8 and h >= eh * .6
  end
  -- the shop shows only part of each picture file (its own texture coordinates): the crop is taken
  -- inside that part, not of the whole file (which squeezed the picture into the card's left side)
  local function FitPicture(tex, entry, fromShop)
    if rawget(tex, "pfCropping") then return end
    tex.pfCropping = true
    if fromShop or not rawget(tex, "pfCoords") then
      local ulx, uly, llx, lly, urx, ury = tex:GetTexCoord()
      tex.pfCoords = { ulx or 0, urx or 1, uly or 0, lly or 1 }
    end
    local c = tex.pfCoords
    local w, h = c[2] - c[1], c[4] - c[3]
    tex:SetTexCoord(c[1] + w * CROP[1], c[1] + w * CROP[2], c[3] + h * CROP[3], c[3] + h * CROP[4])
    tex:ClearAllPoints()
    tex:SetPoint("TOPLEFT", entry, "TOPLEFT", 3, -3)
    tex:SetPoint("BOTTOMRIGHT", entry, "BOTTOMRIGHT", -3, 3)
    tex.pfCropping = nil
  end
  local function SkinEntry(entry)
    if not entry._pfSkinned then
      entry._pfSkinned = true
      -- (one box for every card: pfUI's, behind everything on the card)
      CreateBackdrop(entry, nil, true, .9)
      local holders = { entry }
      for _, child in ipairs({ entry:GetChildren() }) do
        if not (child.GetObjectType and (child:GetObjectType() == "Model" or child:GetObjectType() == "PlayerModel"
          or child:GetObjectType() == "DressUpModel")) then
          table.insert(holders, child)
        end
      end
      entry.pfPictures = {}
      for _, holder in ipairs(holders) do
        for _, region in ipairs({ holder:GetRegions() }) do
          if region.GetObjectType and region:GetObjectType() == "Texture" then
            local layer = region:GetDrawLayer()
            if layer == "HIGHLIGHT" and holder == entry then
              -- (RavenCraft: the card's hover art is a gold box over the whole card, picture and
              -- model hidden under it; the box's border lights up instead, below)
              region:SetAlpha(0)
            elseif IsPicture(region, entry) and layer ~= "BORDER" then
              table.insert(entry.pfPictures, region)
              hooksecurefunc(region, "SetTexture", function(self) FitPicture(self, entry) end)
              hooksecurefunc(region, "SetTexCoord", function(self) FitPicture(self, entry, true) end)
            elseif layer == "BORDER" or (layer == "BACKGROUND" and IsPicture(region, entry) == false) then
              region:SetAlpha(0)
            end
          end
        end
      end
      -- (the card's frame art: BORDER textures, and backdrops or nine-slices of its own)
      for _, region in ipairs({ entry:GetRegions() }) do
        if region.GetDrawLayer and region:GetDrawLayer() == "BORDER" then region:SetAlpha(0) end
      end
      if type(rawget(entry, "NineSlice")) == "table" then entry.NineSlice:SetAlpha(0) end
      -- hover: the box's border in the highlight colour, as on pfUI's buttons
      local box = rawget(entry, "backdrop") or entry
      if box.SetBackdropBorderColor then
        entry:HookScript("OnEnter", pfScript("OnEnter", function()
          box:SetBackdropBorderColor(GetHighlightColor())
        end))
        entry:HookScript("OnLeave", pfScript("OnLeave", function()
          box:SetBackdropBorderColor(GetStringColor(pfUI_config.appearance.border.color))
        end))
      end
    end
    for _, tex in ipairs(entry.pfPictures or {}) do FitPicture(tex, entry) end
  end
  local function SkinEntryFrames()
    for i = 1, 8 do
      local entry = _G["ShopFrameEntryFrame" .. i]
      if entry then SkinEntry(entry) end
    end
  end

  -- ============================================================
  --  ShopFrame main window
  -- ============================================================
  StripTextures(ShopFrame, true)
  CreateBackdrop(ShopFrame, nil, nil, .75)
  CreateBackdropShadow(ShopFrame)

  ShopFrame.backdrop:SetPoint("TOPLEFT",     ShopFrame, "TOPLEFT",     14, -10)
  ShopFrame.backdrop:SetPoint("BOTTOMRIGHT", ShopFrame, "BOTTOMRIGHT", -14, 10)
  EnableMovable(ShopFrame)

  if _G.ShopFrameCloseButton then SkinCloseButton(ShopFrameCloseButton, ShopFrame.backdrop, -6, -6) end
  if _G.ShopFramePortrait then KillTexture(ShopFramePortrait) end

  if _G.ShopFrameTitleText then
    ShopFrameTitleText:ClearAllPoints()
    ShopFrameTitleText:SetPoint("TOP", ShopFrame.backdrop, "TOP", 0, -10)
  end

  -- ============================================================
  --  Category scrollframe
  -- ============================================================
  if _G.ShopFrameCategoriesScrollFrame then
    StripTextures(ShopFrameCategoriesScrollFrame)
    CreateBackdrop(ShopFrameCategoriesScrollFrame)
    if _G.ShopFrameCategoriesScrollFrameScrollBar then SkinScrollbar(ShopFrameCategoriesScrollFrameScrollBar, true) end
  end

  -- ============================================================
  --  Search editbox
  -- ============================================================
  if _G.ShopFrameSearchBox then
    StripTextures(ShopFrameSearchBox)
    CreateBackdrop(ShopFrameSearchBox)
  end

  -- ============================================================
  --  AutoDress checkbox
  -- ============================================================
  if _G.ShopFrameAutoDress then SkinCheckbox(ShopFrameAutoDress) end

  -- ============================================================
  --  Buttons
  -- ============================================================
  if _G.ShopFrameClaimButton then SkinButton(ShopFrameClaimButton) end
  if _G.ShopFramePreviousButton then CreateBackdrop(ShopFramePreviousButton, nil, true) end
  if _G.ShopFrameNextButton then CreateBackdrop(ShopFrameNextButton, nil, true) end

  -- ============================================================
  --  Entry frames
  -- ============================================================
  SkinEntryFrames()

  ShopFrame:HookScript("OnShow", pfScript("OnShow", SkinEntryFrames))

  -- ============================================================
  --  ShopDressUpFrame
  -- ============================================================
  if ShopDressUpFrame then
    StripTextures(ShopDressUpFrame, true)
    CreateBackdrop(ShopDressUpFrame, nil, nil, .75)
    CreateBackdropShadow(ShopDressUpFrame)

    if ShopDressUpFrameUndressButton then SkinButton(ShopDressUpFrameUndressButton) end
    if ShopDressUpFrameResetButton   then SkinButton(ShopDressUpFrameResetButton)   end
    if ShopDressUpFrameCloseButton   then
      SkinCloseButton(ShopDressUpFrameCloseButton, ShopDressUpFrame.backdrop, -6, -6)
    end
  end
  -- the rest of the window's controls (category buttons, check boxes, edit boxes, insets)
  if pfUI_Compat114 then
    SkinWindowArt(ShopFrame)
    ShopFrame:HookScript("OnShow", pfScript("OnShow", function() SkinWindowArt(ShopFrame) end))
  end
  end

  WhenExists("ShopFrame", Skin)
end)
