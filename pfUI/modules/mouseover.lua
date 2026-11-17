pfUI:RegisterModule("mouseover", function ()
  -- 1.14: casting from an addon command is Blizzard-only. The client's macro conditionals do it
  -- (pfUI's unit frames are secure unit buttons, so [@mouseover] covers them too).
  if pfUI_Compat114 then
    pfUI.api.RegisterSlashCommand("PFCAST", { "/pfcast", "/pfmouse" }, function(msg)
      DEFAULT_CHAT_FRAME:AddMessage("|cff33ffccpf|cffffffffUI|r: " .. T["Use the game's command in a macro:"] ..
        " |cffffcc00/cast [@mouseover,exists][@target,exists][@player] " .. (msg ~= "" and msg or "Spell") .. "|r")
    end, true)
    return
  end

  pfUI.api.RegisterSlashCommand("PFCAST", { "/pfcast", "/pfmouse" }, function(msg)
    local func = pfUI.api.TryMemoizedFuncLoadstringForSpellCasts(msg)
    local unit = "mouseover"

    if not UnitExists(unit) then
      local frame = GetMouseFocus()
      if frame.label and frame.id then
        unit = frame.label .. frame.id
      elseif UnitExists("target") then
        unit = "target"
      elseif GetCVar("autoSelfCast") == "1" then
        unit = "player"
      else
        return
      end
    end

    -- Spell-name path: cast straight at the unit, no target swap dance required.
    if not func then
      C_Spell.CastAtUnit(msg, unit)
      return
    end

    -- Macro path: switch target so the macro's spell calls land on `unit`,
    -- then restore.
    local restore_target = not UnitIsUnit("target", unit)
    if restore_target then TargetUnit(unit) end
    func()
    if restore_target then TargetLastTarget() end
  end, true)
end)