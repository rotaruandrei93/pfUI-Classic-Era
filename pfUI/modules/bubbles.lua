pfUI:RegisterModule("bubbles", function ()

  local alpha = tonumber(C.chat.bubbles.alpha)

  pfUI.bubbles = Mixin(CreateFrame("Frame", "pfChatBubbles", UIParent), DirtiableMixin)
  pfUI.bubbles:RegisterEvent("CHAT_MSG_SAY")
  pfUI.bubbles:RegisterEvent("CHAT_MSG_YELL")
  pfUI.bubbles:RegisterEvent("CHAT_MSG_PARTY")
  pfUI.bubbles:RegisterEvent("CHAT_MSG_PARTY_LEADER")
  pfUI.bubbles:RegisterEvent("CHAT_MSG_MONSTER_SAY")
  pfUI.bubbles:RegisterEvent("CHAT_MSG_MONSTER_YELL")
  pfUI.bubbles:RegisterEvent("CHAT_MSG_MONSTER_PARTY")

  function pfUI.bubbles:ProcessBubble(f)
    -- (a bubble without a text of its own is left as Blizzard draws it)
    if not f.text then return end
    f.text:Hide()
    f.text:SetFont(pfUI.font_default, tonumber(C.global.font_size) * UIParent:GetScale(), "OUTLINE")
    local r,g,b,a = f.text:GetTextColor()
    f.frame.text:SetText(f.text:GetText())
    f.frame.text:SetTextColor(r,g,b,a)
    -- the border in the chat's colour when chosen, else the bubble border colour (black by default,
    -- like pfUI's other frames); the background in its colour at the bubble transparency. Read at
    -- each bubble, so a change in the settings shows on the next one.
    if C.chat.bubbles.borders == "1" then
      f.frame.backdrop:SetBackdropBorderColor(r,g,b,a)
    else
      f.frame.backdrop:SetBackdropBorderColor(GetStringColor(C.chat.bubbles.bordercolor))
    end
    local br, bg, bb = GetStringColor(C.chat.bubbles.background)
    f.frame.backdrop:SetBackdropColor(br, bg, bb, tonumber(C.chat.bubbles.alpha) or .75)

    -- the box fits pfUI's text, not the game's bubble (sized for its larger font): the text on one
    -- line up to the maximum width, wrapped past it, and the padding around it
    local text = f.frame.text
    local pad = tonumber(C.chat.bubbles.padding) or 6
    local maxwidth = tonumber(C.chat.bubbles.maxwidth) or 300
    text:ClearAllPoints()
    text:SetPoint("CENTER", f.frame, "CENTER", 0, 0)
    text:SetWidth(maxwidth)
    text:SetWidth(math.min(text:GetStringWidth() + 2, maxwidth))
    f.frame.backdrop:ClearAllPoints()
    f.frame.backdrop:SetPoint("TOPLEFT", text, "TOPLEFT", -pad, pad)
    f.frame.backdrop:SetPoint("BOTTOMRIGHT", text, "BOTTOMRIGHT", pad, -pad)
  end

  function pfUI.bubbles:ScanBubbles()
    for _, f in ipairs(C_ChatBubbles.GetAllChatBubbles() or {}) do
        if not f.frame then
          -- the text and art are on the bubble itself on 1.12; 1.14 keeps them in a frame inside
          -- it (its .String and a backdrop): both are searched, the art is made invisible
          local function Scan(frame)
            for _, object in pairs({ frame:GetRegions() }) do
              if object:GetObjectType() == "Texture" then
                object:SetAlpha(0)
              elseif object:GetObjectType() == 'FontString' then
                f.text = f.text or object
              end
            end
          end
          Scan(f)
          for _, child in pairs({ f:GetChildren() }) do
            Scan(child)
            if child.String then f.text = child.String; f.inner = child end
            -- a 1.14 bubble's border is a NineSlice / backdrop of that inner frame
            if child.NineSlice then child.NineSlice:SetAlpha(0) end
            if child.SetBackdropColor then child:SetBackdropColor(0, 0, 0, 0); child:SetBackdropBorderColor(0, 0, 0, 0) end
          end

          f.frame = CreateFrame("Frame", nil, f)
          f.frame:SetScale(UIParent:GetScale())
          -- (1.14: the inner frame is the bubble's shape, sized around its text)
          f.frame:SetAllPoints(f.inner or f)

          f.frame.text = f.frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
          f.frame.text:SetFont(pfUI.font_default, C.global.font_size, "OUTLINE")
          f.frame.text:SetJustifyH("CENTER")
          f.frame.text:SetJustifyV("CENTER")
          f.frame.text:SetWordWrap(true)

          CreateBackdrop(f.frame, nil, nil, alpha)
          CreateBackdropShadow(f.frame)

          pfUI.bubbles:ProcessBubble(f)

          f:SetScript("OnShow", pfScript("OnShow", function()
            pfUI.bubbles:ProcessBubble(this)
          end))
        end
    end
  end

  -- Bubble frames are attached to WorldFrame after the chat event fires, so
  -- the scan waits a frame, and runs once for all of that frame's messages.
  pfUI.bubbles:SetDirtyMethod(pfUI.bubbles.ScanBubbles)
  pfUI.bubbles:SetScript("OnEvent", pfScript("OnEvent", pfUI.bubbles.MarkDirty))
end)
