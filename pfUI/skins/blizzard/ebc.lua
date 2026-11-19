pfUI:RegisterSkin("Everlook Broadcasting", function ()
  -- (Turtle WoW, and servers with the same radio: made after pfUI loads on some)
  WhenExists("EBC_Minimap", function()

  -- Minimap button border
  -- (1.14 reports a texture set from a file as its file ID, not its path: the ring is found by
  -- its shape too, the OVERLAY texture far larger than the button, as minimap button rings are)
  local function IsBorder(region)
    local tex = region:GetTexture()
    if type(tex) == "string" and strlower(gsub(tex, "/", "\\")) == "interface\\minimap\\minimap-trackingborder" then
      return true
    end
    return region.GetDrawLayer and region:GetDrawLayer() == "OVERLAY"
      and (region:GetWidth() or 0) >= 50 and (region:GetWidth() or 0) > (EBC_Minimap:GetWidth() or 0) * 1.4
  end
  for _, region in ipairs({ EBC_Minimap:GetRegions() }) do
    if region.GetTexture and IsBorder(region) then
      region:SetTexture(nil)
    end
  end

  end)

  -- the drop down panel: made on the radio's first open, after the minimap button (it stayed
  -- Blizzard-looking when skinned with the button only)
  WhenExists("EBCMinimapDropdown", function()
    local dd = EBCMinimapDropdown
    StripTextures(dd)
    -- (a backdrop of its own, or a NineSlice, besides textures)
    if dd.SetBackdrop and dd.GetBackdrop and dd:GetBackdrop() then dd:SetBackdrop(nil) end
    if type(rawget(dd, "NineSlice")) == "table" then dd.NineSlice:SetAlpha(0) end
    CreateBackdrop(dd, nil, nil, .75)
    CreateBackdropShadow(dd)

    for i = 1, 2 do
      local cb = _G["EBCMinimapDropdownCheckButton" .. i]
      if cb then SkinCheckbox(cb) end
    end
    if _G.EBCMinimapDropdownSlider then SkinSlider(EBCMinimapDropdownSlider) end

    -- "Join the Radio Discord!": three plain textures (a red panel button) and a text
    local discord = _G.EBCDiscordBtn
    if discord then
      StripTextures(discord)
      SkinButton(discord)
      -- its "Press Ctrl+C to copy the URL" window is the radio's own, made on the first click:
      -- found right after the click (a shown window holding an edit box with the address)
      local skinned = setmetatable({}, { __mode = "k" })
      local function SkinCopyWindow()
        for _, f in ipairs({ UIParent:GetChildren() }) do
          if f:IsShown() and not skinned[f] and f ~= dd then
            for _, child in ipairs({ f:GetChildren() }) do
              local text = child.GetObjectType and child:GetObjectType() == "EditBox" and child:GetText()
              if text and text:find("http", 1, true) then
                skinned[f] = true
                StripTextures(f)
                if f.SetBackdrop and f.GetBackdrop and f:GetBackdrop() then f:SetBackdrop(nil) end
                if type(rawget(f, "NineSlice")) == "table" then f.NineSlice:SetAlpha(0) end
                if type(rawget(f, "Border")) == "table" and f.Border.SetAlpha then f.Border:SetAlpha(0) end
                CreateBackdrop(f, nil, nil, .9)
                CreateBackdropShadow(f)
                SkinControls(f)
                break
              end
            end
          end
        end
      end
      discord:HookScript("OnClick", pfScript("OnClick", function() RunNextFrame(SkinCopyWindow) end))
    end
    -- the rest of the panel's controls
    SkinControls(dd)
  end)
end)
