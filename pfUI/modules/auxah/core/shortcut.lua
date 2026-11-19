pfUI_aux_module 'aux.core.shortcut'

local T = pfUI_aux_require 'T'
local aux = pfUI_aux_require 'aux'
local info = pfUI_aux_require 'aux.util.info'

-- pfUI (1.14): aux replaced SetItemRef and UseContainerItem. A right-click on an item link now
-- searches for it with a hook after the game's own handling; items to post are chosen in the
-- post tab's own list (a right-click in the bags keeps doing what the game does).
hooksecurefunc('SetItemRef', function(link, text, button)
    if button ~= 'RightButton' or not aux.get_tab() or not aux.index(aux.get_tab(), 'CLICK_LINK') or not strfind(link or '', '^item:%d+') then
        return
    end
    local item_info = info.item(tonumber(aux.select(3, strfind(link, '^item:(%d+)'))))
    if item_info then
        aux.get_tab().CLICK_LINK(item_info)
    end
end)
