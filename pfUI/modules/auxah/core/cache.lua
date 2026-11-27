pfUI_aux_module 'aux.util.info'

local T = pfUI_aux_require 'T'
local aux = pfUI_aux_require 'aux'
local persistence = pfUI_aux_require 'aux.util.persistence'

local MIN_ITEM_ID = 1
local MAX_ITEM_ID = 99999
local WDB_SCAN_ID_BUDGET = 500
-- (1.14: whether the client has an item without asking the server; see scan_wdb)
local IsCached = C_Item and C_Item.IsItemDataCachedByID and function(id) return C_Item.IsItemDataCachedByID(id) end

local items_schema = {'tuple', '#', {name='string'}, {quality='number'}, {level='number'}, {class='string'}, {subclass='string'}, {slot='string'}, {max_stack='number'}, {texture='string'}}
local merchant_buy_schema = {'tuple', '#', {unit_price='number'}, {limited='boolean'}}

local merchant_update_frame

local scan_started
function aux.handle.LOAD()
	-- (pfUI: the item list is used at the auction house only, so it is brought up to date there: the
	-- first time the auction house opens in a session, not while the game is loading and you play)
	aux.event_listener('AUCTION_HOUSE_SHOW', function(kill)
		kill()
		if not scan_started then scan_started = true; scan_wdb() end
	end)
	merchant_update_frame = CreateFrame('Frame', nil, MerchantFrame)

	aux.event_listener('MERCHANT_SHOW', on_merchant_show)
	aux.event_listener('MERCHANT_CLOSED', on_merchant_closed)
	aux.event_listener('MERCHANT_UPDATE', on_merchant_update)
	aux.event_listener('BAG_UPDATE', on_bag_update)
	-- (1.14: an item the client has just loaded; arg1 its id, arg2 whether it exists)
	if IsCached then
		aux.event_listener('GET_ITEM_INFO_RECEIVED', function()
			-- (before the scan has started it finds the item itself)
			if scan_started and arg2 ~= false and tonumber(arg1) then add_item(tonumber(arg1)) end
		end)
	end

	aux.event_listener('NEW_AUCTION_UPDATE', function()
		local data = auction_sell_item()
		if data then
			local item_id = item_id(data.name)
			if item_id then
				aux.account_data.merchant_sell[item_id] = data.vendor_price / (max_item_charges(item_id) or data.count)
			end
		end
	end)
end

do
	local characters = {}
	function M.is_player(name)
		return not not characters[name]
	end
	function aux.handle.LOAD()
		characters = aux.realm_data.characters
		for k, v in pairs(characters) do
			if GetTime() > v + 60 * 60 * 24 * 30 then
				characters[k] = nil
			end
		end
		characters[UnitName'player'] = GetTime()
	end
end

do
	local sell_scan_queued, incomplete_buy_data
	function on_merchant_show()
		merchant_sell_scan()
		incomplete_buy_data = not merchant_buy_scan()
	end
	function on_merchant_closed()
		sell_scan_queued = nil
		incomplete_buy_data = false
		merchant_update_frame:SetScript('OnUpdate', nil)
	end
	function on_merchant_update()
		if incomplete_buy_data then
			incomplete_buy_data = not merchant_buy_scan()
		end
	end
	function on_bag_update()
		if MerchantFrame:IsVisible() then
			sell_scan_queued = true
			if not merchant_update_frame:GetScript('OnUpdate') then
				merchant_update_frame:SetScript('OnUpdate', pfScript('OnUpdate', merchant_on_update))
			end
		end
	end
	function merchant_on_update()
		if sell_scan_queued then
			sell_scan_queued = nil
			merchant_sell_scan()
		end
		merchant_update_frame:SetScript('OnUpdate', nil)
	end
end

function merchant_loaded()
	for i = 1, GetMerchantNumItems() do
		if not GetMerchantItemLink(i) then
			return false
		end
	end
	return true
end

function M.merchant_info(item_id)
	local buy_info
	if aux.account_data.merchant_buy[item_id] then
		buy_info = persistence.read(merchant_buy_schema, aux.account_data.merchant_buy[item_id])
	end
	return aux.account_data.merchant_sell[item_id], buy_info and buy_info.unit_price, buy_info and buy_info.limited
end

function M.item_info(item_id)
	local data_string = aux.account_data.items[item_id]
	if data_string then
		local cached_data = persistence.read(items_schema, data_string)
		return T.map(
			'name', cached_data.name,
			'itemstring', 'item:' .. item_id .. ':0:0:0',
			'quality', cached_data.quality,
			'level', cached_data.level,
			'class', cached_data.class,
			'subclass', cached_data.subclass,
			'slot', cached_data.slot,
			'max_stack', cached_data.max_stack,
			'texture', cached_data.texture
		)
	end
end

function M.item_id(item_name)
	return aux.account_data.item_ids[strlower(item_name)]
end

function merchant_buy_scan()
	local incomplete_data
	for i = 1, GetMerchantNumItems() do
		local _, _, price, count, stock = GetMerchantItemInfo(i)
		local link = GetMerchantItemLink(i)
		if link then
			local item_id = parse_link(link)
			local new_unit_price, new_limited = price / count, stock >= 0
			if aux.account_data.merchant_buy[item_id] then
				local buy_info = persistence.read(merchant_buy_schema, aux.account_data.merchant_buy[item_id])

				local unit_price
				if buy_info.limited and not new_limited then
					unit_price = new_unit_price
				elseif new_limited and not buy_info.limited then
					unit_price = buy_info.unit_price
				else
					unit_price = min(buy_info.unit_price, new_unit_price)
				end

                aux.account_data.merchant_buy[item_id] = persistence.write(merchant_buy_schema, T.temp-T.map(
					'unit_price', unit_price,
					'limited', buy_info.limited and new_limited
				))
			else
				aux.account_data.merchant_buy[item_id] = persistence.write(merchant_buy_schema, T.temp-T.map(
					'unit_price', new_unit_price,
					'limited', new_limited
				))
			end
		else
			incomplete_data = true
		end
	end

	return not incomplete_data
end

function merchant_sell_scan()
	for slot in inventory() do
		T.temp(slot)
		local item_info = T.temp-container_item(unpack(slot))
		if item_info then
			aux.account_data.merchant_sell[item_info.item_id] = item_info.tooltip_money / item_info.aux_quantity
		end
	end
end

-- 1.14 (pfUI): GetItemInfo of an item the client has not cached asks the server for it (1.12 read
-- the WDB file only). Scanning ids 1-99999 that way sent the server tens of thousands of item
-- requests at every login, and an auction search waited behind them: it never got its answer. The
-- scan reads the items the client has cached; one that arrives later (a tooltip, a bag, an auction)
-- is added when the client reports it (GET_ITEM_INFO_RECEIVED, aux.handle.LOAD).
-- adds a cached item to aux's item list; true when it was new
local function add_item(item_id)
	local itemstring = 'item:' .. item_id
	local name, _, quality, level, class, subclass, max_stack, slot, texture = GetItemInfo(itemstring)
	if not name then return nil, true end -- (not there: the game has asked the server for it)
	local lower_name = strlower(name)
	if aux.account_data.item_ids[lower_name] then return end
	aux.account_data.item_ids[lower_name] = item_id
	aux.account_data.items[item_id] = persistence.write(items_schema, T.temp-T.map(
		'name', name,
		'quality', quality,
		'level', level,
		'class', class,
		'subclass', subclass,
		'slot', slot,
		'max_stack', max_stack,
		'texture', texture
	))
	local tooltip = tooltip('link', itemstring)
	if auctionable(tooltip, quality) then
		tinsert(aux.account_data.auctionable_items, lower_name)
	end
	return true
end
M.add_item = add_item

local wdb_requests = 0
function scan_wdb(item_id)
	item_id = item_id or MIN_ITEM_ID

	-- (pfUI: an item aux already has is skipped without asking the game; a batch stops after 1 ms,
	-- so the scan never costs frame rate: it reads a tooltip for each new item)
	-- Without a way to tell which items the client has, every id would be a request to the server: no scan.
	-- An item the client said it had but did not is a request too: after 20 of those the scan stops for
	-- the session, so it can never keep the server from answering auction searches.
	if not IsCached then return end
	local items = aux.account_data.items
	local started = debugprofilestop and debugprofilestop()
	local processed, scanned = 0, 0
	while processed <= 100 and scanned < WDB_SCAN_ID_BUDGET and item_id <= MAX_ITEM_ID do
		if not items[item_id] and IsCached(item_id) then
			local new, asked = add_item(item_id)
			if new then processed = processed + 1 end
			if asked then
				wdb_requests = wdb_requests + 1
				if aux.account_data.debug then aux.print('item list: item ' .. item_id .. ' had to be asked for (' .. wdb_requests .. ')') end
				if wdb_requests >= 20 then
					if aux.account_data.debug then aux.print('item list: stopped, to leave the server free for searches') end
					return
				end
			end
		end
		scanned = scanned + 1
		item_id = item_id + 1
		if started and scanned % 25 == 0 and debugprofilestop() - started > 1 then break end
	end

	if item_id <= MAX_ITEM_ID then
		if processed > 100 then
			-- Preserve the original half-second pause when many new cached items are discovered.
			aux.thread(aux.when, aux.later(.5), scan_wdb, item_id)
		else
			-- Yield at least one frame when the ID budget is reached, avoiding a single 1..99999 burst.
			aux.thread(aux.when, aux.later(0), scan_wdb, item_id)
		end
	else
		sort(aux.account_data.auctionable_items, function(a, b) return strlen(a) < strlen(b) or (strlen(a) == strlen(b) and a < b) end)
	end
end

function M.populate_wdb(item_id)
	item_id = item_id or MIN_ITEM_ID
	if item_id > MAX_ITEM_ID then
		aux.print('Cache populated.')
		return
	end
	if not GetItemInfo('item:' .. item_id) then
		aux.print('Fetching item ' .. item_id .. '.')
		AuxTooltip:SetHyperlink('item:' .. item_id)
	end
	aux.thread(populate_wdb, item_id + 1)
end
