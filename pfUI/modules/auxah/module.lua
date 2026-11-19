-- aux (shirsig; the ClassicAPI fork by rotaruandrei93), the auction house replacement, as a pfUI module
-- (folder auxah: Windows cannot open a file or folder named "aux")
-- for the 1.14 client. The files beside this one are aux's own, with these changes:
--  * Lua 5.0 loops (for k, v in t) written with pairs (tools/lua50.py), script handlers wrapped with
--    pfScript (tools/wrapscripts.py), and aux's module system under pfUI_aux_module /
--    pfUI_aux_require instead of the globals module / require.
--  * The 1.12 auction functions aux calls are made from the 1.14 ones (compat114.lua): item classes,
--    armor slots, the search query, auction and item info, item links with 1.14's gem fields.
--  * Nothing of Blizzard's is replaced: aux replaced ShowUIPanel, SetItemRef, UseContainerItem,
--    GetOwnerAuctionItems, SetTooltipMoney, GameTooltip's methods and the craft windows' functions,
--    and took Blizzard's auction window's OnHide away. Now it hooks after them (hooksecurefunc,
--    HookScript), and Blizzard's window stays open (closing it ends the auction house), invisible,
--    under aux's; "Blizzard UI" shows it again, its "aux" button goes back.
--  * Price sharing in the LFT channel is left out (1.14 lets addons write in a channel only on a key
--    press or click); prices others share there are still read. ChatThrottleLib (which replaced
--    SendChatMessage) is gone with it.
--  * Bids and buyouts happen on a click (1.14 needs one per bid): the auto-buy while scanning of
--    1.12 cannot work.
--  * Saved as pfUI_aux (aux's own addon saves as aux): the two never mix.
pfUI:RegisterModule("aux", function ()
  if not pfUI_Compat114 then return end
  if IsAddOnLoaded("aux-addon") or IsAddOnLoaded("aux") then return end
  if pfUI_aux_start then pfUI_aux_start() end
end)
