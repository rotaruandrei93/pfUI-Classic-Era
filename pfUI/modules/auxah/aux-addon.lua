pfUI_aux_module 'aux'

local T = pfUI_aux_require 'T'
local post = pfUI_aux_require 'aux.tabs.post'
local gui = pfUI_aux_require 'aux.gui'
local purchase_summary = pfUI_aux_require 'aux.util.purchase_summary'

M.print = T.vararg-function(arg)
	DEFAULT_CHAT_FRAME:AddMessage(LIGHTYELLOW_FONT_COLOR_CODE .. '<aux> ' .. join(map(arg, tostring), ' '))
end

local bids_loaded
function M.bids_loaded() return bids_loaded end

local current_owner_page
function M.current_owner_page() return current_owner_page end

local event_frame = CreateFrame'Frame'
for event in pairs(T.temp-T.set('ADDON_LOADED', 'VARIABLES_LOADED', 'PLAYER_LOGIN', 'AUCTION_HOUSE_SHOW', 'AUCTION_HOUSE_CLOSED', 'AUCTION_BIDDER_LIST_UPDATE', 'AUCTION_OWNED_LIST_UPDATE')) do
	event_frame:RegisterEvent(event)
end

local set_handler = {}
M.handle = setmetatable({}, {__metatable=false, __newindex=function(_, k, v) set_handler[k](v) end})

do
	local handlers_INIT_UI, handlers_LOAD, handlers_LOAD2 = {}, {}, {}
	local load_errors = {}
	_G.AUX_LOAD_ERRORS = load_errors
    function set_handler.INIT_UI(f)
		tinsert(handlers_INIT_UI, f)
	end
	function set_handler.LOAD(f)
		tinsert(handlers_LOAD, f)
	end
	function set_handler.LOAD2(f)
		tinsert(handlers_LOAD2, f)
	end
	-- pfUI: started by pfUI's "aux" module once pfUI's settings are loaded (not when the aux addon
	-- itself is loaded); the events after that are the auction house's
	local started
	_G.pfUI_aux_start = function()
		if started then return end
		started = true
		gui.set_global_theme(pfUI_aux and pfUI_aux.account and pfUI_aux.account.theme or 'pfui')
		for _, f in pairs(handlers_INIT_UI) do f() end
		for _, f in pairs(handlers_LOAD) do f() end
		for _, f in pairs(handlers_LOAD2) do f() end
		if IsAddOnLoaded('Blizzard_AuctionUI') then auction_ui_loaded() end
	end
	event_frame:SetScript('OnEvent', pfScript('OnEvent', function()
		if not started then return end
		if event == 'ADDON_LOADED' then
			if arg1 == 'Blizzard_AuctionUI' then
				auction_ui_loaded()
			end
		elseif event == 'VARIABLES_LOADED' or event == 'PLAYER_LOGIN' then
		else
			_M[event]()
		end
	end))
end

function handle.LOAD()
    _G.pfUI_aux = pfUI_aux or {}
    assign(pfUI_aux, {
        account = {},
        realm = {},
        faction = {},
        character = {},
    })
    M.account_data = assign(pfUI_aux.account, {
        scale = 1,
        ignore_owner = true,
        crafting_cost = true,
        post_bid = false,
        post_duration = post.DURATION_24,
        post_stack = true,
        undercut = true,
        price_per_unit = false,
        items = {},
        item_ids = {},
        auctionable_items = {},
        merchant_buy = {},
        merchant_sell = {},
        sharing = true,
        theme = 'pfui',
        purchase_summary = true,
    })
    do
        local key = format('%s|%s', GetRealmName(), UnitName'player')
        pfUI_aux.character[key] = pfUI_aux.character[key] or {}
        M.character_data = assign(pfUI_aux.character[key], {
            tooltip = {
                value = true,
                merchant_sell = false,
                merchant_buy = false,
                daily = false,
                disenchant_value = false,
                disenchant_distribution = false,
            }
        })
    end
    do
        local key = GetRealmName()
        pfUI_aux.realm[key] = pfUI_aux.realm[key] or {}
        M.realm_data = assign(pfUI_aux.realm[key], {
            characters = {},
            recent_searches = {},
            favorite_searches = {},
        })
    end
end

function handle.LOAD2()
    local key = format('%s|%s', GetRealmName(), UnitFactionGroup'player')
	if GetRealmName() == 'Nordanaar' then
		key = format('%s|%s', GetRealmName(), 'Horde')
	end
    pfUI_aux.faction[key] = pfUI_aux.faction[key] or {}
    M.faction_data = assign(pfUI_aux.faction[key], {
        history = {},
        post = {},
    })
end

tab_info = {}
function M.tab(name)
	local tab = T.map('name', name)
	local tab_event = {
		OPEN = function(f) tab.OPEN = f end,
		CLOSE = function(f) tab.CLOSE = f end,
		USE_ITEM = function(f) tab.USE_ITEM = f end,
		CLICK_LINK = function(f) tab.CLICK_LINK = f end,
	}
	tinsert(tab_info, tab)
	return setmetatable({}, {__metatable=false, __newindex=function(_, k, v) tab_event[k](v) end})
end

do
	local index
	function M.get_tab() return tab_info[index] end
	function on_tab_click(i)
		CloseDropDownMenus()
		do (index and get_tab().CLOSE or pass)() end
		index = i
		do (index and get_tab().OPEN or pass)() end
	end
end

M.orig = setmetatable({[_G]=T.acquire()}, {__index=function(self, key) return self[_G][key] end})
M.hook = T.vararg-function(arg)
	local name, object, handler
	if getn(arg) == 3 then
		name, object, handler = unpack(arg)
	else
		object, name, handler = _G, unpack(arg)
	end
	handler = handler or getfenv(3)[name]
	orig[object] = orig[object] or T.acquire()
	assert(not orig[object][name], '"' .. name .. '" is already hooked into.')
	orig[object][name], object[name] = object[name], handler
	return hook
end

do
	local locked
	function M.bid_in_progress() return locked end
	function M.place_bid(type, index, amount, on_success)
		if locked then return end
		local money = GetMoney()
		PlaceAuctionBid(type, index, amount)
		if money >= amount then
			locked = true
			local send_signal, signal_received = signal()
			local name, texture, count, _, _, _, _, _, buyout_price = GetAuctionItemInfo(type, index)
			thread(when, signal_received, function()
				-- Track all (buyout) purchases after successful bid
				if name and amount > 0 and amount >= buyout_price then
					purchase_summary.add_purchase(name, texture, count, amount)
					purchase_summary.update_display()
				end
				do (on_success or pass)() end
				locked = false
			end)
			thread(when, later(5), send_signal)
			event_listener('CHAT_MSG_SYSTEM', function(kill)
				if arg1 == ERR_AUCTION_BID_PLACED then
					send_signal()
					kill()
				end
			end)
		end
	end
end

do
	local locked
	function M.cancel_in_progress() return locked end
	function M.cancel_auction(index, on_success)
		if locked then return end
		locked = true
		CancelAuction(index)
		local send_signal, signal_received = signal()
		thread(when, signal_received, function()
			do (on_success or pass)() end
			locked = false
		end)
		thread(when, later(5), send_signal)
		event_listener('CHAT_MSG_SYSTEM', function(kill)
			if arg1 == ERR_AUCTION_REMOVED then
				send_signal()
				kill()
			end
		end)
	end
end

function handle.LOAD2()
	-- pfUI: aux sits over Blizzard's window, at its scale
end

-- pfUI (1.14): Blizzard's auction window closes the auction house when it hides, so it stays open,
-- made invisible, with aux's window over it (aux catches the mouse there); "Blizzard UI" shows it
-- again and hides aux, the "aux" button on it comes back.
function M.show_blizzard(show)
	if not AuctionFrame then return end
	AuctionFrame:SetAlpha(show and 1 or 0)
	blizzard_shown = show
	if show then
		switching_now = true
		frame:Hide()
		switching_now = false
	else
		frame:Show()
		set_tab(1)
	end
end
function M.switching() return switching_now end

function AUCTION_HOUSE_SHOW()
	-- over the whole of Blizzard's window, so the mouse never reaches it
	frame:ClearAllPoints()
	frame:SetPoint('TOPLEFT', AuctionFrame, 'TOPLEFT', 0, 0)
	frame:SetPoint('BOTTOMRIGHT', AuctionFrame, 'BOTTOMRIGHT', 0, 0)
	show_blizzard(false)
end

do
	local handlers = {}
	function set_handler.CLOSE(f)
		tinsert(handlers, f)
	end
	function AUCTION_HOUSE_CLOSED()
		bids_loaded = false
		current_owner_page = nil
		for _, handler in pairs(handlers) do
			handler()
		end
		set_tab()
		switching_now = true
		frame:Hide()
		switching_now = false
		if AuctionFrame then AuctionFrame:SetAlpha(1) end
	end
end

function AUCTION_BIDDER_LIST_UPDATE()
	bids_loaded = true
end

do
	local last_owner_page_requested
	hooksecurefunc('GetOwnerAuctionItems', function(index)
		last_owner_page_requested = index
	end)
	function AUCTION_OWNED_LIST_UPDATE()
		current_owner_page = last_owner_page_requested or 0
	end
end

function auction_ui_loaded()
	if AuctionFrame and not aux_switch_button then
		-- the way back from Blizzard's window to aux
		local btn = CreateFrame('Button', 'pfAuxSwitchButton', AuctionFrame, 'UIPanelButtonTemplate')
		btn:SetWidth(60)
		btn:SetHeight(20)
		btn:SetPoint('TOPRIGHT', AuctionFrame, 'TOPRIGHT', -40, -14)
		btn:SetText('aux')
		if pfUI and pfUI.api and pfUI.api.SkinButton then pfUI.api.SkinButton(btn) end
		btn:SetScript('OnClick', pfScript('OnClick', function() show_blizzard(false) end))
		aux_switch_button = btn
	end
end
