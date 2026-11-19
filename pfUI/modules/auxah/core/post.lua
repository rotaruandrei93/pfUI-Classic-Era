pfUI_aux_module 'aux.core.post'

local aux = pfUI_aux_require 'aux'
local info = pfUI_aux_require 'aux.util.info'
local stack = pfUI_aux_require 'aux.core.stack'
local history = pfUI_aux_require 'aux.core.history'
local disenchant = pfUI_aux_require 'aux.core.disenchant'

local state

-- pfUI (1.14): the game posts several stacks with one PostAuction (it splits the stacks itself) and
-- needs a click for it, so aux posts at once from the Post button instead of stacking and posting
-- one stack after another; the stacks posted are counted from the game's messages.
local DURATION = { [120] = 1, [480] = 2, [1440] = 3 }

function aux.handle.CLOSE()
	stop()
end

local function find_slot(item_key)
	for bag = 0, 4 do
		for slot = 1, GetContainerNumSlots(bag) do
			local link = GetContainerItemLink(bag, slot)
			if link then
				local item_info = info.container_item(bag, slot)
				if item_info and item_info.item_key == item_key and info.auctionable(item_info.tooltip, nil, true) then
					return bag, slot, item_info
				end
			end
		end
	end
end

-- the prices for one item; 0 as start price: aux's automatic pricing
local function prices(item_info, unit_start_price, unit_buyout_price)
	local start_price = unit_start_price
	local buyout_price = unit_buyout_price
	
	--use autoprice heuristic if start bid 0 is set
	if start_price == 0 then
		
		local kz_daily = 0
		local kz_pricing = 0
		local kz_warn = 0
		local vendor_price = 0
	
		if buyout_price > 0 then
			kz_pricing=1
			start_price = buyout_price
		end
		
		local market_value = tonumber(history.market_value(item_info.item_key))
		if market_value ~= nil then 
				local tmp = market_value
				--tmp = max(0.99*tmp,tmp-50)
				--buyout_price = max(buyout_price,tmp)
				tmp = max(1,tmp-1)
				buyout_price = max(buyout_price,tmp)
				kz_daily = 1
		end	
		
		local historical_value = tonumber(history.value(item_info.item_key))
		if historical_value ~= nil then 
			if kz_pricing == 1 and kz_daily == 1 then
				--buyout_price = max(buyout_price,0.99*historical_value)
				buyout_price = max(buyout_price,0.50*historical_value)
			elseif kz_daily == 1 then
				--start_price = max(start_price,0.91*historical_value)
				start_price = max(start_price,0.80*historical_value)
			else
				--buyout_price = max(buyout_price,0.99*historical_value)
				buyout_price = max(buyout_price,0.95*historical_value)
			end
		else
			kz_warn = kz_warn + 1
		end
		
		if aux.account_data.merchant_buy[item_info.item_id] ~= nil then 
			local tmp = tostring(aux.account_data.merchant_buy[item_info.item_id])
			tmp = strsub(tmp,1,-3)
			start_price = max(start_price,tonumber(tmp) * 1.1)
			buyout_price = max(buyout_price,tonumber(tmp) * 1.15)		
		else 
			if aux.account_data.merchant_sell[item_info.item_id] ~= nil then 		
				vendor_price = tonumber(aux.account_data.merchant_sell[item_info.item_id])
			elseif ShaguTweaks and ShaguTweaks.SellValueDB[item_info.item_id] ~= nil then
				local charges = 1
				local max_charges = info.max_item_charges(item_info.item_id)
				if max_charges ~= nil then 
					charges = max_charges
				end
				vendor_price = ShaguTweaks.SellValueDB[item_info.item_id] / charges
			end
			if vendor_price	> 0 then
				if kz_daily == 0 then
					start_price = max(start_price, vendor_price * (1.35+3.65*math.exp(-(1/4000)* vendor_price)))
				else
					start_price = max(start_price, vendor_price * 1.35)
				end
			else
				kz_warn = kz_warn + 1
			end
		end
		
		local disenchant_value = tonumber(disenchant.value(item_info.slot, item_info.quality, item_info.level, item_info.item_id))
		if disenchant_value ~= nil then 
			start_price = max(start_price,0.85*disenchant_value)
		end
		
		start_price = max(start_price,0.91 * buyout_price)
		buyout_price = max(start_price, buyout_price)
		
		if disenchant_value ~= nil then 
			if buyout_price < 0.95 * disenchant_value -30 then
				aux.print("autopricing recommends disenchanting!")
				return
			end
		end
		
		if kz_daily == 1 and vendor_price > 0 then 
			if historical_value < 1.35 * vendor_price 
			or market_value < 1.35 * vendor_price then
				aux.print("autopricing recommends vendoring!")
				return
			end
		end
		
		if start_price == 0 or (kz_warn == 2 and kz_pricing == 0) then
			aux.print("insufficient data for autopricing!")
			return
		end
		
		local gold = floor(start_price / COPPER_PER_GOLD)
		local silver = floor(mod(start_price, COPPER_PER_GOLD) / COPPER_PER_SILVER)
		local copper = aux.round(mod(start_price, COPPER_PER_SILVER))
		
		aux.print("bid_price: "..gold.."g "..silver.."s "..copper.."c")
		
		gold = floor(buyout_price / COPPER_PER_GOLD)
		silver = floor(mod(buyout_price, COPPER_PER_GOLD) / COPPER_PER_SILVER)
		copper = aux.round(mod(buyout_price, COPPER_PER_SILVER))
		
		aux.print("buyout_price: "..gold.."g "..silver.."s "..copper.."c")

	end
	
	return start_price, buyout_price
end

function M.stop()
	if state then
		local callback = state.callback
		local posted = state.posted
		if state.kill then state.kill() end
		state = nil
		if callback then
			callback(posted)
		end
	end
end

function M.start(item_key, stack_size, duration, unit_start_price, unit_buyout_price, count, callback)
	stop()
	local bag, slot, item_info = find_slot(item_key)
	if not bag then
		if callback then callback(0) end
		return
	end
	local start_price, buyout_price = prices(item_info, unit_start_price, unit_buyout_price)
	if not start_price then
		if callback then callback(0) end
		return
	end

	ClearCursor()
	ClickAuctionSellItemButton()
	ClearCursor()
	PickupContainerItem(bag, slot)
	ClickAuctionSellItemButton()
	ClearCursor()

	state = { posted = 0, count = count, callback = callback }
	local mine = state
	aux.event_listener('CHAT_MSG_SYSTEM', function(kill)
		if state ~= mine then return kill() end
		mine.kill = kill
		if arg1 == ERR_AUCTION_STARTED then
			mine.posted = mine.posted + 1
			if mine.posted >= mine.count then
				kill()
				mine.kill = nil
				stop()
			end
		end
	end)
	aux.thread(aux.when, aux.later(5 + count), function()
		if state == mine then stop() end
	end)

	PostAuction(max(1, aux.round(start_price * stack_size)), aux.round(buyout_price * stack_size), DURATION[duration] or 3, stack_size, count)
end

function M.in_progress()
	return state
end
