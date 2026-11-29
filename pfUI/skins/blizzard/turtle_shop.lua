pfUI:RegisterSkin("Turtle Shop", function ()
  -- the shop of Turtle WoW, and of servers built on the same client changes (Ravencraft: the same
  -- ShopFrame names). It can be made after pfUI loads (on first open): pfUI waits for it.
  local function Skin()

  local rawborder, border = GetBorderSize()
  local bpad = rawborder > 1 and border - GetPerfectPixel() or GetPerfectPixel()

  -- ============================================================
  --  Helper: skin the 8 entry frames
  -- ============================================================
  -- Every card the same pfUI box. The card's own art goes; previews, the round item icons, 3D
  -- models, names and prices stay as the shop draws them.
  -- The box is a frame of pfUI's behind the card, and what pfUI keeps about a card or a picture is
  -- kept here, not on the shop's frames: the box was built into the card itself before (the
  -- backdrop functions mixed into it), and the shop's round item icons then never showed.
  local skinned = setmetatable({}, { __mode = "k" })   -- card -> its pictures
  local Classify
  local function Size(f)
    -- (sizes from the corners: a texture anchored on all sides can report no width of its own)
    local l, r, t, b = f:GetLeft(), f:GetRight(), f:GetTop(), f:GetBottom()
    if l and r and t and b then return r - l, t - b end
    return f:GetWidth() or 0, f:GetHeight() or 0
  end
  local handled = setmetatable({}, { __mode = "k" })
  local function CardTall(region, entry)
    local _, h = Size(region)
    local _, eh = Size(entry)
    return eh > 0 and h >= eh * .9
  end
  -- the card's own art is hidden, a picture shows. The card's background holds either the card
  -- art (the gold / silver card) or, on the Skins page, a preview with its own frame drawn in; both
  -- are drawn the same size, so they're told apart by use: the card art is the same picture on
  -- every card of a page, each preview is its own. A background picture shown on two cards at once
  -- is card art (and stays known as such, for pages with one card), as is the art by its file name
  -- (Interface\ShopFrame\item_*). Nothing is moved or cropped. Only what was hidden here is shown
  -- again: the shop's own hidden pieces keep their state.
  local hiddenArt = setmetatable({}, { __mode = "k" })
  local artFiles = {}
  local function LearnArt()
    local uses = {}
    for i = 1, 8 do
      local card = _G["ShopFrameEntryFrame" .. i]
      local pictures = card and card:IsVisible() and skinned[card]
      for _, tex in ipairs(pictures or {}) do
        local file = tex:GetDrawLayer() == "BACKGROUND" and tex:IsShown() and tex:GetTexture()
        if file then uses[file] = (uses[file] or 0) + 1 end
      end
    end
    for file, n in pairs(uses) do
      if n >= 2 then artFiles[file] = true end
    end
  end
  function Classify(tex)
    local file = tex:GetTexture()
    local art = type(file) == "string" and strfind(strlower(file), "shopframe\\item_", 1, true)
    if not art and file and tex:GetDrawLayer() == "BACKGROUND" then art = artFiles[file] end
    if art then
      if not hiddenArt[tex] or tex:GetAlpha() > 0 then hiddenArt[tex] = true; tex:SetAlpha(0) end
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
      -- the border on a frame of its own above the card: below it, the shop's frames over the top
      -- row's top edge cut that border off; its fill stays transparent
      local edge = CreateFrame("Frame", nil, entry)
      edge:SetFrameLevel(entry:GetFrameLevel() + 2)
      edge:SetAllPoints(entry)
      CreateBackdrop(edge, nil, true, 0)
      edge:SetBackdropColor(0, 0, 0, 0)
      box:SetBackdropBorderColor(0, 0, 0, 0)
      edge:EnableMouse(false)
      -- hover: the border in the highlight colour, as on pfUI's buttons
      -- (lifted above the neighbouring cards' borders while lit: the cards touch, and the next
      -- card's border covered the lit one's edge)
      entry:HookScript("OnEnter", pfScript("OnEnter", function()
        edge:SetFrameLevel(entry:GetFrameLevel() + 4)
        edge:SetBackdropBorderColor(GetHighlightColor())
      end))
      entry:HookScript("OnLeave", pfScript("OnLeave", function()
        edge:SetFrameLevel(entry:GetFrameLevel() + 2)
        edge:SetBackdropBorderColor(GetStringColor(pfUI_config.appearance.border.color))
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
                hooksecurefunc(region, "SetTexture", function(self) Classify(self) end)
                Classify(region)
              end
            end
          end
        end
      end
    end
    for _, tex in ipairs(pictures) do Classify(tex) end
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
  -- (more room on the right than the shop's art: its cards, search box and page arrows went
  -- up to the box's edge)
  ShopFrame.backdrop:SetPoint("BOTTOMRIGHT", ShopFrame, "BOTTOMRIGHT", 2, 10)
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
    -- (only the box's frame art: its left, middle and right pieces. Clearing every picture of the
    -- box took the blinking cursor with it, and the magnifier; the box's own text insets stay,
    -- so the text starts after the magnifier)
    HideButtonArt(ShopFrameSearchBox)
    CreateBackdrop(ShopFrameSearchBox)
    ShopFrameSearchBox:SetHeight(20)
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
  local boxes = {}       -- pfUI's own boxes, not buttons
  local function CategoryButtons()
    local scroll = _G.ShopFrameCategoriesScrollFrame
    local child = scroll and scroll.GetScrollChild and scroll:GetScrollChild()
    if not child then return end
    -- (the main buttons and the sub-buttons a category opens, Fashion's Head, Back, ...: those
    -- can sit one level deeper)
    local found = {}
    local function Collect(f, depth)
      for _, c in ipairs({ f:GetChildren() }) do
        table.insert(found, c)
        if depth < 3 then Collect(c, depth + 1) end
      end
    end
    Collect(child, 1)
    -- (the sub-buttons, ShopFrameSubcategoryFrameN, sit in ShopFrameCategoriesScrollFrameChild)
    local named = _G.ShopFrameCategoriesScrollFrameChild
    if named and named ~= child then Collect(named, 1) end
    for _, b in ipairs(found) do
      local kind = b.GetObjectType and b:GetObjectType()
      local clickable = kind == "Button" or kind == "CheckButton" or (kind == "Frame" and b:IsMouseEnabled())
      if not categories[b] and not boxes[b] and clickable and (b:GetHeight() or 0) >= 16 and (b:GetHeight() or 0) <= 80 then
        local w, h = b:GetWidth() or 0, b:GetHeight() or 0
        if w > 0 and h > 0 then
          local bars = {}
          local box = CreateFrame("Frame", nil, b)
          boxes[box] = true
          box:SetFrameLevel(math.max(0, b:GetFrameLevel() - 1))
          box:SetAllPoints(b)
          CreateBackdrop(box, nil, true, .9)
          -- (a light fill while hovered or chosen, as on pfUI's buttons)
          local fill = box:CreateTexture(nil, "ARTWORK")
          fill:SetAllPoints(box)
          local fr, fg, fb = GetHighlightColor()
          fill:SetColorTexture(fr, fg, fb, .15)
          fill:Hide()
          local entry = { box = box, bars = bars, fill = fill, known = {} }
          categories[b] = entry
          SkipControls(b)
          b:HookScript("OnEnter", pfScript("OnEnter", function() entry.hover = true end))
          b:HookScript("OnLeave", pfScript("OnLeave", function() entry.hover = nil end))
        end
      end
    end
  end
  -- each tick, every button's bar-sized pictures are found again and hidden: the shop gives a
  -- button (Fashion's sub-buttons) its pictures after it is made, and new pictures kept showing.
  -- The bar is as wide as the button; its narrow end pieces are as tall as the button and much
  -- narrower than tall (the red marks on the right); the round icon is neither.
  local function HideBars()
    for b, entry in pairs(categories) do
      local w, h = b:GetWidth() or 0, b:GetHeight() or 0
      for _, region in ipairs({ b:GetRegions() }) do
        if not entry.known[region] and region.GetObjectType and region:GetObjectType() == "Texture" then
          local rw, rh = region:GetWidth() or 0, region:GetHeight() or 0
          if rw > 0 and rh > 0 then
            entry.known[region] = true
            if rw >= w * .7 or (rh >= h * .7 and rw < rh * .6) then
              table.insert(entry.bars, region)
            end
          end
        end
      end
      for _, t in ipairs(entry.bars) do
        if t:GetAlpha() > 0 then t:SetAlpha(0) end
      end
    end
  end
  -- the chosen category: the shop shows its gold frame picture (Interface\ShopFrame\cat_highlight)
  -- on that button only
  local function Chosen(entry)
    for _, t in ipairs(entry.bars) do
      local file = t:GetTexture()
      if t:IsShown() and type(file) == "string" and strfind(strlower(file), "cat_highlight", 1, true) then return true end
    end
  end
  local function ShowChosen()
    local hr, hg, hb = GetHighlightColor()
    local nr, ng, nb, na = GetStringColor(pfUI_config.appearance.border.color)
    for b, entry in pairs(categories) do
      local chosen = b:IsVisible() and Chosen(entry)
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
    local x = 2
    if f:IsVisible() and f:GetRight() and ShopFrame:GetRight() then
      x = math.max(2, f:GetRight() - ShopFrame:GetRight() + 14)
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
    LearnArt()
    for _, pictures in pairs(skinned) do
      for _, tex in ipairs(pictures) do Classify(tex) end
    end
  end

  local watch = CreateFrame("Frame", nil, ShopFrame)
  watch:SetScript("OnUpdate", pfScript("OnUpdate", function()
    -- (the cards' pictures every frame: a page's gold card art showed for a moment when the
    -- shop switched pages between two checks)
    KeepPictures()
    if (this.tick or 0) > GetTime() then return end
    this.tick = GetTime() + .1
    CategoryButtons()
    HideBars()
    ShowChosen()
    Layout()
    SkinDressUp()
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
