-- DPSMate (Shino <Synced> - Kronos, Torio; jrc13245's TWoW fork), the combat analysis addon, built into
-- pfUI for the 1.14 client. Its files are DPSMate's own, with these changes:
--  * The combat log: 1.12 sent it as chat text, DPSMate parsed English sentences; 1.14 sends one
--    COMBAT_LOG_EVENT_UNFILTERED with the values apart. DPSMate_ParserCLEU.lua makes the same DPSMate.DB
--    calls from it, so every window shows the same data. The text patterns and DPSMate's rewrite of
--    Blizzard's combat log strings (it replaced Blizzard globals) are left out.
--  * DPSMate replaced UseAction, CastSpell and CastSpellByName (protected on 1.14: replacing them breaks
--    the action bars) to learn who cast what; the 1.14 log names the caster, so nothing is replaced.
--  * No raid sync: its message names are longer than 1.14 allows, and ChatThrottleLib (which replaced
--    SendChatMessage) is gone. Reports to chat are sent directly.
--  * Lua 5.0 loops rewritten (tools/lua50.py), script handlers through pfScript (tools/wrapscripts.py),
--    the XML's script bodies and <Backdrop>s made to run on 1.14 (tools/xml112.py).
--  * English only. It stays off when the DPSMate addon itself is enabled.
local function addonOn(name)
  if IsAddOnLoaded(name) then return true end
  local state = GetAddOnEnableState and GetAddOnEnableState(UnitName("player"), name)
  return type(state) == "number" and state > 0
end
pfUI_DPSMate_off = not pfUI_Compat114 or addonOn("DPSMate") or nil

-- 1.12 took the width first and the frame second, or none (then the frame running the script, this):
-- UIDropDownMenu_SetWidth(120); 1.14 takes the frame first
function pfUI_DPSMate_SetWidth(width, frame, ...)
  if type(width) == "table" then return UIDropDownMenu_SetWidth(width, frame, ...) end
  return UIDropDownMenu_SetWidth(frame or this, width)
end

-- 1.12: FauxScrollFrame_OnVerticalScroll(itemHeight, update) for the scroll frame running the
-- script (this, the offset in arg1); 1.14: FauxScrollFrame_OnVerticalScroll(self, offset, itemHeight, update)
function pfUI_DPSMate_FauxScroll(itemHeight, update, ...)
  if type(itemHeight) == "table" then return FauxScrollFrame_OnVerticalScroll(itemHeight, update, ...) end
  -- (1.12 called the update without arguments; 1.14 would pass the scroll frame as the first.)
  -- 1.14 also moves a new scroll frame's bar to the top when it loads, which runs this script; the
  -- lists are filled only while their window is open (DPSMate fills each one when it opens it).
  local frame = this
  return FauxScrollFrame_OnVerticalScroll(frame, arg1, itemHeight, update and function()
    if frame:IsVisible() then update() end
  end)
end

-- pfUI's look for DPSMate's boxes (its menus, their slider and text box: libs/Dewdrop-2.0), called after
-- DPSMate drew them with the tooltip's art: pfUI's backdrop and shadow in its place
function pfUI_DPSMate_Box(frame)
  if not frame or not pfUI or not pfUI.api or not pfUI.api.CreateBackdrop then return end
  pfUI.api.CreateBackdrop(frame, nil, true)
  if pfUI.api.CreateBackdropShadow then pfUI.api.CreateBackdropShadow(frame) end
end

-- pfUI's highlight for a menu entry under the mouse (it was the quest log's title highlight)
function pfUI_DPSMate_Highlight(texture)
  if not texture or not texture.SetColorTexture or not pfUI or not pfUI.api or not pfUI.api.GetHighlightColor then return end
  local r, g, b = pfUI.api.GetHighlightColor()
  texture:SetColorTexture(r, g, b, .25)
  texture:SetBlendMode("BLEND")
end
