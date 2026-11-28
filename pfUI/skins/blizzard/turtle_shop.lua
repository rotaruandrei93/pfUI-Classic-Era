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
  -- new picture); the round item icons, 3D models, names and prices stay as they are.
  -- The box is a frame of pfUI's behind the card, and what pfUI keeps about a card or a picture is
  -- kept here, not on the shop's frames: the box was built into the card itself before (the
  -- backdrop functions mixed into it), and the shop's round item icons then never showed.
  local CROP = { .05, .95, .04, .96 }
  local skinned = setmetatable({}, { __mode = "k" })   -- card -> its pictures
  local Classify
  local coords = setmetatable({}, { __mode = "k" })    -- picture -> the part of the file the shop shows
  local cropping = setmetatable({}, { __mode = "k" })
  local function Size(f)
    -- (sizes from the corners: a texture anchored on all sides can report no width of its own)
    local l, r, t, b = f:GetLeft(), f:GetRight(), f:GetTop(), f:GetBottom()
    if l and r and t and b then return r - l, t - b end
    return f:GetWidth() or 0, f:GetHeight() or 0
  end
  local function CardSized(region, entry)
    local w, h = Size(region)
    local ew, eh = Size(entry)
    return ew > 0 and eh > 0 and w >= ew * .8 and h >= eh * .6
  end
  -- the shop shows only part of each picture file (its own texture coordinates): the crop is taken
  -- inside that part, not of the whole file (which squeezed the picture into the card's left side)
  local function FitPicture(tex, entry, fromShop)
    if cropping[tex] then return end
    cropping[tex] = true
    if fromShop or not coords[tex] then
      local ulx, uly, llx, lly, urx, ury = tex:GetTexCoord()
      coords[tex] = { ulx or 0, urx or 1, uly or 0, lly or 1 }
    end
    local c = coords[tex]
    local w, h = c[2] - c[1], c[4] - c[3]
    tex:SetTexCoord(c[1] + w * CROP[1], c[1] + w * CROP[2], c[3] + h * CROP[3], c[3] + h * CROP[4])
    tex:ClearAllPoints()
    tex:SetPoint("TOPLEFT", entry, "TOPLEFT", 3, -3)
    tex:SetPoint("BOTTOMRIGHT", entry, "BOTTOMRIGHT", -3, 3)
    cropping[tex] = nil
  end
  -- The card's own art is told apart by size, not by draw layer: the shop moves its round item
  -- icon and ring between layers, and a skin that hid the card's "background" layers hid the icons
  -- with them (they never showed). Only pieces as tall as the card go (its brown art, in slices,
  -- and the gold hover box); a picture as large as the card (ARTWORK) is kept and fitted; anything
  -- smaller (icon, ring, badges, texts) is left alone. Sizes can be unknown before the first
  -- layout: a piece is looked at again each time the shop opens until its size is known.
  local handled = setmetatable({}, { __mode = "k" })
  local function CardTall(region, entry)
    local _, h = Size(region)
    local _, eh = Size(entry)
    return eh > 0 and h >= eh * .9
  end
  -- the card's own art is hidden; a picture shows (only what was hidden here is shown again: the
  -- shop's own hidden pieces keep their state)
  local hiddenArt = setmetatable({}, { __mode = "k" })
  function Classify(tex)
    local file = tex:GetTexture()
    if type(file) == "string" and strfind(strlower(file), "shopframe\\item_", 1, true) then
      hiddenArt[tex] = true
      tex:SetAlpha(0)
    elseif hiddenArt[tex] then
      hiddenArt[tex] = nil
      tex:SetAlpha(1)
    end
  end
  local function SkinEntry(entry)
    local pictures = skinned[entry]
    if not pictures then
      pictures = {}
      skinned[entry] = pictures
      -- (not a control: the window's control skin leaves the card alone)
      SkipControls(entry)
      -- (one box for every card: a frame of pfUI's, one level below the card)
      local box = CreateFrame("Frame", nil, entry)
      box:SetFrameLevel(math.max(0, entry:GetFrameLevel() - 1))
      box:SetAllPoints(entry)
      CreateBackdrop(box, nil, true, .9)
      -- hover: the box's border in the highlight colour, as on pfUI's buttons
      entry:HookScript("OnEnter", pfScript("OnEnter", function()
        box:SetBackdropBorderColor(GetHighlightColor())
      end))
      entry:HookScript("OnLeave", pfScript("OnLeave", function()
        box:SetBackdropBorderColor(GetStringColor(pfUI_config.appearance.border.color))
      end))
    end
    local _, eh = Size(entry)
    if eh > 0 then
      for _, region in ipairs({ entry:GetRegions() }) do
        if not handled[region] and region.GetObjectType and region:GetObjectType() == "Texture" then
          local _, h = Size(region)
          if h > 0 then
            handled[region] = true
            if CardTall(region, entry) then
              local layer = region:GetDrawLayer()
              if layer == "HIGHLIGHT" or layer == "BORDER" then
                region:SetAlpha(0)
              else
                -- a picture (the Skins page's previews: a whole-card picture, also in the card's
                -- background) or the card's own brown art (Interface\ShopFrame\item_*); the same
                -- texture can show either as pages change, so it's told apart on each new picture
                table.insert(pictures, region)
                hooksecurefunc(region, "SetTexture", function(self) Classify(self); FitPicture(self, entry) end)
                hooksecurefunc(region, "SetTexCoord", function(self) FitPicture(self, entry, true) end)
                Classify(region)
              end
            end
          end
        end
      end
    end
    for _, tex in ipairs(pictures) do FitPicture(tex, entry) end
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
    ShopFrameSearchBox:SetHeight(20)
    ShopFrameSearchBox:SetTextInsets(6, 6, 0, 0)
    -- the field above its box (a box on the field's own level could cover the blinking cursor)
    if ShopFrameSearchBox.backdrop then
      ShopFrameSearchBox:SetFrameLevel(ShopFrameSearchBox.backdrop:GetFrameLevel() + 2)
    end
    -- the grey "Search" hint only while the box is empty (it stayed behind typed text)
    local function Hint()
      local empty = (ShopFrameSearchBox:GetText() or "") == ""
      for _, region in ipairs({ ShopFrameSearchBox:GetRegions() }) do
        if region.GetObjectType and region:GetObjectType() == "FontString" then
          region:SetAlpha(empty and 1 or 0)
        end
      end
    end
    ShopFrameSearchBox:HookScript("OnTextChanged", pfScript("OnTextChanged", Hint))
    ShopFrameSearchBox:HookScript("OnShow", pfScript("OnShow", Hint))
  end

  -- ============================================================
  --  AutoDress checkbox
  -- ============================================================
  if _G.ShopFrameAutoDress then SkinCheckbox(ShopFrameAutoDress) end

  -- ============================================================
  --  Buttons
  -- ============================================================
  if _G.ShopFrameClaimButton then SkinButton(ShopFrameClaimButton) end
  if _G.ShopFramePreviousButton then SkinArrowButton(ShopFramePreviousButton, "left", 18) end
  if _G.ShopFrameNextButton then SkinArrowButton(ShopFrameNextButton, "right", 18) end

  -- ============================================================
  --  Layout: the search box on the "Auto Preview" line, from after the check box to the
  --  cards' right edge, one line high; the page arrows' right edge on the cards' right edge
  --  (they sat on the window's edge). Done when the window shows, once its parts have a size.
  -- ============================================================
  local searchPlaced
  local function Layout()
    -- (placed from pfUI's window box, which depends on nothing of the shop's: the shop places
    -- its "Auto Preview" check box from the search box, so the search box can't be placed from
    -- the check box; the check box follows it)
    local last = _G.ShopFrameEntryFrame4
    local right = last and last:GetRight()
    local search = _G.ShopFrameSearchBox
    local box = ShopFrame.backdrop
    local boxright, boxtop = box and box:GetRight(), box and box:GetTop()
    local cy = search and select(2, search:GetCenter())
    if search and right and boxright and boxtop and cy and not searchPlaced then
      searchPlaced = true
      search:ClearAllPoints()
      search:SetPoint("RIGHT", box, "TOPRIGHT", right - boxright, cy - boxtop)
      search:SetWidth(180)
    end
    local nextb, prevb = _G.ShopFrameNextButton, _G.ShopFramePreviousButton
    local bottomcard = _G.ShopFrameEntryFrame8
    local cardright = bottomcard and bottomcard:GetRight()
    if nextb and cardright and nextb:GetRight() then
      local delta = cardright - nextb:GetRight()
      if math.abs(delta) > .5 then
        for _, b in ipairs({ nextb, prevb }) do
          local point, rel, relpoint, x, y = b:GetPoint(1)
          -- (a button placed from the other one moves with it)
          if point and rel ~= nextb and rel ~= prevb then
            b:SetPoint(point, rel, relpoint, (x or 0) + delta, y or 0)
          end
        end
      end
    end
  end
  ShopFrame:HookScript("OnShow", pfScript("OnShow", Layout))

  -- ============================================================
  --  Category buttons: pfUI's box in place of the brown bar and its gold frame, the round icons
  --  kept; the chosen category's box border in the highlight colour (the shop shows a gold
  --  frame on it: whichever bar-sized picture only that button shows), hover the same.
  -- ============================================================
  local categories = {}
  local function CategoryButtons()
    local scroll = _G.ShopFrameCategoriesScrollFrame
    local child = scroll and scroll.GetScrollChild and scroll:GetScrollChild()
    if not child then return end
    for _, b in ipairs({ child:GetChildren() }) do
      if not categories[b] and b.GetObjectType and b:GetObjectType() == "Button" then
        local w, h = b:GetWidth() or 0, b:GetHeight() or 0
        if w > 0 and h > 0 then
          local bars = {}
          for _, region in ipairs({ b:GetRegions() }) do
            local rw, rh = region:GetWidth() or 0, region:GetHeight() or 0
            -- the bar (as wide as the button) and its narrow end pieces (as tall as the button,
            -- much narrower than tall: the red marks on the right); the round icon is neither
            if region.GetObjectType and region:GetObjectType() == "Texture"
              and (rw >= w * .7 or (rh >= h * .7 and rw > 0 and rw < rh * .6)) then
              table.insert(bars, region)
              region:SetAlpha(0)
            end
          end
          local box = CreateFrame("Frame", nil, b)
          box:SetFrameLevel(math.max(0, b:GetFrameLevel() - 1))
          box:SetAllPoints(b)
          CreateBackdrop(box, nil, true, .9)
          local entry = { box = box, bars = bars }
          categories[b] = entry
          SkipControls(b)
          b:HookScript("OnEnter", pfScript("OnEnter", function() entry.hover = true end))
          b:HookScript("OnLeave", pfScript("OnLeave", function() entry.hover = nil end))
        end
      end
    end
  end
  -- the gold frame's picture is the one bar-sized picture that not every button shows
  local function ShowChosen()
    local shownBy = {}
    local count = 0
    for _, entry in pairs(categories) do
      count = count + 1
      for _, t in ipairs(entry.bars) do
        if t:IsShown() then
          local file = tostring(t:GetTexture())
          shownBy[file] = (shownBy[file] or 0) + 1
        end
      end
    end
    local hr, hg, hb = GetHighlightColor()
    local nr, ng, nb, na = GetStringColor(pfUI_config.appearance.border.color)
    for _, entry in pairs(categories) do
      local chosen
      for _, t in ipairs(entry.bars) do
        if t:IsShown() and t:GetDrawLayer() ~= "HIGHLIGHT" and count > 1 and shownBy[tostring(t:GetTexture())] < count then chosen = true end
      end
      if chosen or entry.hover then
        entry.box:SetBackdropBorderColor(hr, hg, hb, 1)
      else
        entry.box:SetBackdropBorderColor(nr, ng, nb, na)
      end
    end
  end
  local watch = CreateFrame("Frame", nil, ShopFrame)
  watch:SetScript("OnUpdate", pfScript("OnUpdate", function()
    if (this.tick or 0) > GetTime() then return end
    this.tick = GetTime() + .1
    CategoryButtons()
    ShowChosen()
  end))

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
    -- (the cards are the card skin's above, not controls)
    for i = 1, 8 do SkipControls(_G["ShopFrameEntryFrame" .. i]) end
    SkinWindowArt(ShopFrame)
    ShopFrame:HookScript("OnShow", pfScript("OnShow", function() SkinWindowArt(ShopFrame) end))
  end
  end

  WhenExists("ShopFrame", Skin)
end)
