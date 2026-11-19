pfUI:RegisterModule("hoverbind", function ()
  local mousebuttonmap = {
    ["LeftButton"]   = "BUTTON1",
    ["RightButton"]  = "BUTTON2",
    ["MiddleButton"] = "BUTTON3",
    ["Button4"]      = "BUTTON4",
    ["Button5"]      = "BUTTON5",
  }

  local mousewheelmap = {
    [1]  = "MOUSEWHEELUP",
    [-1] = "MOUSEWHEELDOWN",
  }

  local modifiers = {
    ["ALT"]   = "ALT-",
    ["CTRL"]  = "CTRL-",
    ["SHIFT"] = "SHIFT-"
  }

  -- We don't allow binding these keys without any modifiers
  local blockedKeys = {
    "LeftButton",
    "RightButton",
  }

  pfUI.hoverbind = CreateFrame("Frame","pfKeyBindingFrame",UIParent)
  pfUI.hoverbind:Hide()
  pfUI.hoverbind:RegisterEvent("PLAYER_REGEN_DISABLED")
  pfUI.hoverbind:EnableMouse(true)
  pfUI.hoverbind.edit = CreateFrame("Button", "pfKeyBindingFrameEdit", pfUI.hoverbind)
  pfUI.hoverbind.edit:SetFrameStrata("BACKGROUND")
  pfUI.hoverbind.edit:SetAllPoints(UIParent)
  pfUI.hoverbind.edit.tex = pfUI.hoverbind.edit:CreateTexture("pfKeyBindShade", "BACKGROUND")
  pfUI.hoverbind.edit.tex:SetAllPoints(pfUI.hoverbind.edit)
  pfUI.hoverbind.edit.tex:SetColorTexture(0,0,0,.5)
  pfUI.hoverbind.edit:SetScript("OnClick", pfScript("OnClick", function()
    pfUI.hoverbind:Hide()
  end))

  pfUI.hoverbind:SetScript("OnMouseUp",pfScript("OnMouseUp", function(...)
    pfUI.hoverbind:Hide()
  end))

  -- The mode's keyboard: a key binds to the button under the cursor, Escape away from a button
  -- leaves the mode. Handled when pressed, as the game does: on release Escape has already opened
  -- the game menu.
  pfUI.hoverbind:SetAllPoints(UIParent)
  pfUI.hoverbind:SetFrameStrata("DIALOG")
  pfUI.hoverbind:EnableMouse(false)
  pfUI.hoverbind:EnableKeyboard(true)

  pfUI.hoverbind:SetScript("OnShow", pfScript("OnShow", function()
    if pfUI.bars then
      pfUI.bars:UpdateGrid(1)
      pfUI.bars:UpdateGrid(1, "PET")
    end

    pfUI.hoverbind:RegisterActionButtons()

    pfUI.gui:Hide()
    pfUI.hoverbind.edit:Show()
    pfUI.hoverbind:ShowHoverbindFrames()

    local txt = T["|cff33ffccKeybind Mode|r\nThis mode allows you to bind keyboard shortcuts to your actionbars.\nBy hovering a button with your cursor and pressing a key, the key will be assigned to that button.\nHit Escape on a button to remove bindings.\n\nPress Escape or click on an empty area to leave the keybind mode."]
    CreateInfoBox(txt, 30,  pfUI.hoverbind.edit)
  end))

  pfUI.hoverbind:SetScript("OnHide",pfScript("OnHide", function()
    if pfUI.bars then
      pfUI.bars:UpdateGrid(0)
      pfUI.bars:UpdateGrid(0, "PET")
    end
    pfUI.hoverbind.hovered = nil
    pfUI.hoverbind:HideHoverbindFrames()
    pfUI.hoverbind.edit:Hide()
    pfUI.gui:Show()
  end))

  -- the readable name of a binding command: its BINDING_NAME_, or the spell,
  -- item or macro a direct-action command names
  local function BindingName(command)
    return _G["BINDING_NAME_" .. command]
      or command:match("^SPELL (.+)")
      or command:match("^ITEM (.+)")
      or command:match("^MACRO (.+)")
      or command
  end

  function pfUI.hoverbind:GetPrefix()
    return string.format("%s%s%s",
      (IsAltKeyDown() and modifiers.ALT or ""),
      (IsControlKeyDown() and modifiers.CTRL or ""),
      (IsShiftKeyDown() and modifiers.SHIFT or ""))
  end

  local function GetHoverbindHandler(map)
    return function()
      -- a modifier alone binds nothing (1.12 names it SHIFT, 1.14 LSHIFT / RSHIFT and so on)
      if modifiers[arg1] or (type(arg1) == "string" and arg1:match("^[LR](%u+)$") and modifiers[arg1:sub(2)]) then return end

      local prefix = pfUI.hoverbind:GetPrefix()

      -- Don't allow binding certain buttons without modifiers
      if not prefix or prefix == "" then
        for _, blockedKey in ipairs(blockedKeys) do
          if arg1 == blockedKey then return end
        end
      end

      -- the button under the cursor: the one whose cover frame the cursor entered last (kept by
      -- HoverEnter / HoverLeave below; does not depend on what the game reports as mouse focus)
      local frame = pfUI.hoverbind.hovered or pfUI.hoverbind:CoverUnderCursor()
      local binding = frame and frame.button and frame.button.bindcommand
      if arg1 == "ESCAPE" and not binding then pfUI.hoverbind:Hide() return end
      if binding then
        if arg1 == "ESCAPE" then
          -- Remove all existing bindings
          local keys = { GetBindingKey(binding) }
          for _, key in ipairs(keys) do
            SetBinding(key)
          end
          if keys[1] then
            SaveBindings(GetCurrentBindingSet())
          end
        else
          -- Create new binding
          local key = prefix .. (map and map[arg1] or arg1)
          local previous = GetBindingAction(key)
          if (SetBinding(key, binding)) then
            SaveBindings(GetCurrentBindingSet())

            if previous and previous ~= "" and previous ~= binding then
              DEFAULT_CHAT_FRAME:AddMessage("|cff33ffcc" .. key .. "|r " .. T["was unbound from"] .. " " .. BindingName(previous))
            end

            -- (pfUI's own action bars take their keys as override bindings, put on again right
            -- after this binding changes: "overridden by CLICK pfActionBar..." was not true)
            local active = GetBindingAction(key, true)
            if active ~= binding and not (active or ""):find("^CLICK pf") then
              DEFAULT_CHAT_FRAME:AddMessage("|cff33ffcc" .. key .. "|r " .. T["is currently overridden by"] .. " " .. BindingName(active))
            end
          end
        end
      end
    end
  end

  local keyHandler = GetHoverbindHandler()
  pfUI.hoverbind:SetScript("OnKeyDown", pfScript("OnKeyDown", keyHandler))
  -- the mode keeps its keys: they bind, they do not also move the character or open the game menu
  -- (pfUI's compat lets keys through frames with key scripts, as 1.12 did; not this one)
  if pfUI.hoverbind.SetPropagateKeyboardInput then pfUI.hoverbind:SetPropagateKeyboardInput(false) end
  local mouseHandler = GetHoverbindHandler(mousebuttonmap)
  local wheelHandler = GetHoverbindHandler(mousewheelmap)

  -- Run the button's own enter/leave scripts for its highlight and tooltip,
  -- as the hoverbind frame swallows the mouse events of the button.
  local function HoverEnter(self)
    pfUI.hoverbind.hovered = self
    local script = self.button:GetScript("OnEnter")
    if script then script(self.button) end
  end

  local function HoverLeave(self)
    if pfUI.hoverbind.hovered == self then pfUI.hoverbind.hovered = nil end
    local script = self.button:GetScript("OnLeave")
    if script then script(self.button) end
  end

  pfUI.hoverbind.frames = {}

  -- Covers a button with an invisible hoverbind frame, shown only while the
  -- keybind mode is active, that binds keys, mouse buttons and the mouse
  -- wheel to the button's 'bindcommand'. Otherwise the button itself would
  -- not be clickable.
  function pfUI.hoverbind:Register(button)
    local frame = CreateFrame("Frame", nil, button)
    frame:SetAllPoints(button)
    -- (keys go to the one keyboard frame of the mode, below: the game gives a key to one frame
    -- only, not to the one under the cursor)
    frame:EnableMouse(true)
    frame:EnableMouseWheel(true)
    frame:SetShown(self:IsShown())
    frame.button = button
    -- the button the cursor is on: a fill and border in the highlight colour (the button's own
    -- highlight does not show under the cover)
    local r, g, b = GetHighlightColor()
    -- (the whole button: a fill over it, a 2 px border on its edge and a glow round it; build 62's
    -- light fill and thin border were too faint over a dark button)
    frame.hl = CreateFrame("Frame", nil, frame, BackdropTemplateMixin and "BackdropTemplate" or nil)
    frame.hl:SetAllPoints(frame)
    frame.hl:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2 })
    frame.hl:SetBackdropBorderColor(r, g, b, 1)
    frame.hl.fill = frame.hl:CreateTexture(nil, "ARTWORK")
    frame.hl.fill:SetAllPoints(frame)
    frame.hl.fill:SetColorTexture(r, g, b, .45)
    frame.hl.glow = CreateFrame("Frame", nil, frame.hl, BackdropTemplateMixin and "BackdropTemplate" or nil)
    frame.hl.glow:SetPoint("TOPLEFT", frame, "TOPLEFT", -6, 6)
    frame.hl.glow:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 6, -6)
    frame.hl.glow:SetBackdrop({ edgeFile = pfUI.media["img:glow"], edgeSize = 8 })
    frame.hl.glow:SetBackdropBorderColor(r, g, b, 1)
    frame.hl:Hide()
    frame.hl:SetFrameLevel(frame:GetFrameLevel() + 2)

    frame:SetScript("OnMouseUp", pfScript("OnMouseUp", mouseHandler))
    frame:SetScript("OnMouseWheel", pfScript("OnMouseWheel", wheelHandler))
    frame:SetScript("OnEnter", pfScript("OnEnter", HoverEnter))
    frame:SetScript("OnLeave", pfScript("OnLeave", HoverLeave))

    table.insert(self.frames, frame)
  end

  -- the action bars might not exist yet when this module is loaded
  function pfUI.hoverbind:RegisterActionButtons()
    if self.actionbuttons or not pfUI.bars then return end
    self.actionbuttons = true

    for i=1,12 do
      for j=1,12 do
        local button = pfUI.bars[i][j]
        if button then self:Register(button) end
      end
    end
  end

  -- the cover the cursor is over, by position: does not need the cover to have had the mouse
  -- (in the game a frame above the covers, or a button raised after they were made, can keep
  -- OnEnter from them; reported on 1.14: keys bound nothing while hovering a button)
  function pfUI.hoverbind:CoverUnderCursor()
    for _, frame in ipairs(self.frames) do
      if frame:IsVisible() and frame:IsMouseOver() then return frame end
    end
  end

  function pfUI.hoverbind:ShowHoverbindFrames()
    for _, frame in ipairs(pfUI.hoverbind.frames) do
      -- above the button's own parts (cooldown, texts), which can be raised after the cover is made
      frame:SetFrameLevel(frame.button:GetFrameLevel() + 10)
      if frame.hl then frame.hl:SetFrameLevel(frame:GetFrameLevel() + 2) end
      frame:Show()
    end
  end

  function pfUI.hoverbind:HideHoverbindFrames()
    for _, frame in ipairs(pfUI.hoverbind.frames) do
      frame:Hide()
    end
  end

  -- the highlight follows the cursor by position, as the keys do (CoverUnderCursor): in the game
  -- the covers' OnEnter did not come (build 61 lit the button there: no highlight showed)
  local lit, wait = nil, 0
  pfUI.hoverbind:SetScript("OnUpdate", pfScript("OnUpdate", function(self, elapsed)
    wait = wait - (elapsed or 0)
    if wait > 0 then return end
    wait = .03
    local frame = self:CoverUnderCursor()
    if frame == lit then return end
    if lit and lit.hl then lit.hl:Hide() end
    lit = frame
    if lit and lit.hl then lit.hl:Show() end
  end))
  pfUI.hoverbind:HookScript("OnHide", pfScript("OnHide", function()
    if lit and lit.hl then lit.hl:Hide() end
    lit = nil
  end))

  pfUI.hoverbind:SetScript("OnEvent",pfScript("OnEvent", function()
    -- disable hoverbind so player gets back control of their keyboard to fight
    pfUI.hoverbind:Hide()
  end))
end)
