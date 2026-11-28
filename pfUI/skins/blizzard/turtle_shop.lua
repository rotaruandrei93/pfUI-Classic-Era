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
  -- (8 px more room on the right than the shop's art: its cards, search box and page arrows went
  -- up to the box's edge)
  ShopFrame.backdrop:SetPoint("BOTTOMRIGHT", ShopFrame, "BOTTOMRIGHT", -6, 10)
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
    -- (only the hint: on 1.14 the typed text is drawn by a text piece of the box as well, and
    -- hiding every text piece hid what was typed. The hint is a piece that shows text while the
    -- box is empty; only those are hidden while there's text.)
    local hints = {}
    local function Hint()
      local typed = ShopFrameSearchBox:GetText() or ""
      for _, region in ipairs({ ShopFrameSearchBox:GetRegions() }) do
        if region.GetObjectType and region:GetObjectType() == "FontString" then
          if typed == "" and (region:GetText() or "") ~= "" then hints[region] = true end
          if hints[region] then region:SetAlpha(typed == "" and 1 or 0) end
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
    -- (checked each tick while the shop is open: the shop sizes its box again when it opens)
    local placed = search and right and search:GetRight() and math.abs(search:GetRight() - right) < .5
      and math.abs((search:GetWidth() or 0) - 180) < .5
    if search and right and boxright and boxtop and cy and not placed then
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
    -- (the main buttons and the sub-buttons a category opens, Fashion's Head, Back, ...: those
    -- can sit one level deeper)
    local found = {}
    for _, b in ipairs({ child:GetChildren() }) do
      table.insert(found, b)
      for _, sub in ipairs({ b:GetChildren() }) do table.insert(found, sub) end
    end
    for _, b in ipairs(found) do
      local kind = b.GetObjectType and b:GetObjectType()
      if not categories[b] and (kind == "Button" or kind == "CheckButton") and (b:GetHeight() or 0) >= 16 then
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
          -- (a light fill while hovered or chosen, as on pfUI's buttons)
          local fill = box:CreateTexture(nil, "ARTWORK")
          fill:SetAllPoints(box)
          local fr, fg, fb = GetHighlightColor()
          fill:SetColorTexture(fr, fg, fb, .15)
          fill:Hide()
          local entry = { box = box, bars = bars, fill = fill }
          categories[b] = entry
          SkipControls(b)
          b:HookScript("OnEnter", pfScript("OnEnter", function() entry.hover = true end))
          b:HookScript("OnLeave", pfScript("OnLeave", function() entry.hover = nil end))
        end
      end
    end
  end
  -- the gold frame is the one bar-sized picture that not every button shows; pictures are told
  -- apart by layer and size (each button can have its own picture file for the same piece)
  local function Signature(t)
    return (t:GetDrawLayer() or "") .. ":" .. math.floor((t:GetWidth() or 0) + .5) .. "x" .. math.floor((t:GetHeight() or 0) + .5)
  end
  local function ShowChosen()
    local shownBy = {}
    local count = 0
    -- (only the buttons on screen: the hidden sub-buttons of closed categories made the plain
    -- bar look rare, and every button was taken for the chosen one)
    for b, entry in pairs(categories) do
      if b:IsVisible() then count = count + 1 end
      local seen = {}
      if not b:IsVisible() then seen = nil end
      if seen then
      for _, t in ipairs(entry.bars) do
        local sig = Signature(t)
        if t:IsShown() and not seen[sig] then
          seen[sig] = true
          shownBy[sig] = (shownBy[sig] or 0) + 1
        end
      end
      end
    end
    local hr, hg, hb = GetHighlightColor()
    local nr, ng, nb, na = GetStringColor(pfUI_config.appearance.border.color)
    for _, entry in pairs(categories) do
      local chosen
      for _, t in ipairs(entry.bars) do
        local sig = Signature(t)
        if t:IsShown() and t:GetDrawLayer() ~= "HIGHLIGHT" and count > 2 and (shownBy[sig] or 0) <= count / 2 then chosen = true end
      end
      if chosen or entry.hover then
        entry.box:SetBackdropBorderColor(hr, hg, hb, 1)
      else
        entry.box:SetBackdropBorderColor(nr, ng, nb, na)
      end
      if chosen or entry.hover then entry.fill:Show() else entry.fill:Hide() end
    end
  end
  -- the shop's own tooltip (the cards' item text floated without a box): any tooltip named for the
  -- shop gets pfUI's tooltip look; looked for when the shop opens (it can be made late)
  local function ShopTooltips()
    for name, f in pairs(_G) do
      if type(name) == "string" and type(f) == "table" and type(rawget(f, 0)) == "userdata"
        and (strfind(name, "^Shop") or strfind(name, "^Raven")) and f.GetObjectType and f:GetObjectType() == "GameTooltip" then
        SkinTooltip(f)
      end
    end
  end
  ShopTooltips()
  ShopFrame:HookScript("OnShow", pfScript("OnShow", ShopTooltips))

  -- the item preview window next to the shop (made when first used)
  -- (it opens inside the shop's window, which grows for it: no box of its own, the window's box
  -- reaches around it while it shows; a box of its own drew a window in the window)
  local dressSkinned
  local function SkinDressUp()
    local f = _G.ShopDressUpFrame
    if not f then return end
    if not dressSkinned then
      dressSkinned = true
      StripTextures(f, true)
      if f.SetBackdrop and f.GetBackdrop and f:GetBackdrop() then f:SetBackdrop(nil) end
      if type(rawget(f, "NineSlice")) == "table" then f.NineSlice:SetAlpha(0) end
      if _G.ShopDressUpFrameUndressButton then SkinButton(ShopDressUpFrameUndressButton) end
      if _G.ShopDressUpFrameResetButton   then SkinButton(ShopDressUpFrameResetButton)   end
      if _G.ShopDressUpFrameCloseButton   then SkinCloseButton(ShopDressUpFrameCloseButton, f, -6, -6) end
      SkinWindowArt(f)
    end
    -- the window's box: to the preview's right edge while it shows, else the shop's own
    local box = ShopFrame.backdrop
    local x = -6
    if f:IsVisible() and f:GetRight() and ShopFrame:GetRight() then
      x = math.max(-6, f:GetRight() - ShopFrame:GetRight() + 6)
    end
    if box and box.pfReach ~= x then
      box.pfReach = x
      box:SetPoint("BOTTOMRIGHT", ShopFrame, "BOTTOMRIGHT", x, 10)
    end
  end

  -- each card's whole-card pictures told apart again while the shop is open: the shop swaps the
  -- Skins page's previews in without a call pfUI's hooks see, and a preview that replaced the
  -- card's art stayed hidden as card art (the page was empty)
  local function KeepPictures()
    for _, pictures in pairs(skinned) do
      for _, tex in ipairs(pictures) do Classify(tex) end
    end
  end

  local watch = CreateFrame("Frame", nil, ShopFrame)
  watch:SetScript("OnUpdate", pfScript("OnUpdate", function()
    if (this.tick or 0) > GetTime() then return end
    this.tick = GetTime() + .1
    CategoryButtons()
    ShowChosen()
    Layout()
    SkinDressUp()
    KeepPictures()
  end))

  -- ============================================================
  --  Entry frames
  -- ============================================================
  SkinEntryFrames()

  ShopFrame:HookScript("OnShow", pfScript("OnShow", SkinEntryFrames))

  -- ============================================================
  --  ShopDressUpFrame
  -- ============================================================
  SkinDressUp()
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
