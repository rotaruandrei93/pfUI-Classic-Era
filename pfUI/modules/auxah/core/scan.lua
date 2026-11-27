pfUI_aux_module 'aux.core.scan'

local T = pfUI_aux_require 'T'
local aux = pfUI_aux_require 'aux'
local info = pfUI_aux_require 'aux.util.info'
local history = pfUI_aux_require 'aux.core.history'

local PAGE_SIZE = 50

-- Owner ("Auctions") and bidder ("Bids") scans have no CanSendAuctionQuery() gate. If the server drops or
-- delays a page request the scan used to wait forever. We now wait a bit, ask again, and finally give up.
local REPLY_TIMEOUT = 4      -- seconds to wait for the server's answer
local MAX_ATTEMPTS = 3       -- requests per page before giving up
local PAGE_DELAY = 1         -- seconds between two page requests

function aux.handle.CLOSE()
	abort()
end

do
	local scan_states = {}

	function M.start(params)
		local old_state = scan_states[params.type]
		if old_state then
			abort(old_state.id)
		end
		do (params.on_scan_start or pass)() end
		local thread_id = aux.thread(scan)
		scan_states[params.type] = {
			id = thread_id,
			params = params,
		}
		return thread_id
	end

	function M.abort(scan_id)
		local aborted = T.acquire()
		for type, state in pairs(scan_states) do
			if not scan_id or state.id == scan_id then
				aux.kill_thread(state.id)
				scan_states[type] = nil
				tinsert(aborted, state)
			end
		end
		for _, state in pairs(aborted) do
			do (state.params.on_abort or pass)(state.timed_out) end
		end
	end

	function M.stop()
		get_state().stopped = true
	end

	function complete()
		local on_complete = get_state().params.on_complete
		scan_states[get_state().params.type] = nil
		do (on_complete or pass)() end
	end

	function get_state()
		for _, state in pairs(scan_states) do
			if state.id == aux.thread_id() then
				return state
			end
		end
	end
end

function get_query()
	return get_state().params.queries[get_state().query_index]
end

function total_pages(total_auctions)
    return ceil(total_auctions / PAGE_SIZE)
end

function last_page(total_auctions)
    -- the server sent the whole list at once (owner/bidder), there is nothing more to page through
    if get_state().single_batch then return get_state().page or 0 end
    local last_page = max(total_pages(total_auctions) - 1, 0)
    local last_page_limit = get_query().blizzard_query.last_page or last_page
    return min(last_page_limit, last_page)
end

function scan()
	get_state().query_index = get_state().query_index and get_state().query_index + 1 or 1
	if get_query() and not get_state().stopped then
		do (get_state().params.on_start_query or pass)(get_state().query_index) end
		if get_query().blizzard_query then
			if (get_query().blizzard_query.first_page or 0) <= (get_query().blizzard_query.last_page or aux.huge) then
				get_state().page = get_query().blizzard_query.first_page or 0
				return submit_query()
			end
		else
			get_state().page = nil
			return scan_page()
		end
	end
	return complete()
end

do
	local function submit()
		if get_state().params.type == 'bidder' then
			GetBidderAuctionItems(get_state().page)
		elseif get_state().params.type == 'owner' then
			GetOwnerAuctionItems(get_state().page)
		else
			get_state().last_list_query = GetTime()
			local blizzard_query = get_query().blizzard_query or T.acquire()
			if aux.account_data.debug then
				aux.print(format('query: "%s" page %s class %s sub %s slot %s quality %s (can query: %s)', tostring(blizzard_query.name or ''),
					tostring(get_state().page), tostring(blizzard_query.class), tostring(blizzard_query.subclass), tostring(blizzard_query.slot),
					tostring(blizzard_query.quality), tostring(CanSendAuctionQuery())))
			end
			QueryAuctionItems(
				blizzard_query.name,
				blizzard_query.min_level,
				blizzard_query.max_level,
				blizzard_query.slot,
				blizzard_query.class,
				blizzard_query.subclass,
				get_state().page,
				blizzard_query.usable,
				blizzard_query.quality
			)
		end
		return wait_for_results()
	end
	-- pfUI (1.14, Turtle-based servers): the server drops a search sent right after its last answer, while
	-- CanSendAuctionQuery already says yes; asked again seconds later, it answers. A search goes out
	-- LIST_GAP seconds after the last answer and the last search (any: aux's or Blizzard's window's).
	local LIST_GAP = 2
	local last_answer, last_sent = 0, 0
	local watch = CreateFrame('Frame')
	watch:RegisterEvent('AUCTION_ITEM_LIST_UPDATE')
	watch:SetScript('OnEvent', pfScript('OnEvent', function() last_answer = GetTime() end))
	hooksecurefunc('QueryAuctionItems', function() last_sent = GetTime() end)
	local function can_send()
		local now = GetTime()
		return CanSendAuctionQuery() and now - last_answer >= LIST_GAP and now - last_sent >= LIST_GAP
	end
	function submit_query()
		if get_state().stopped then return end
		if get_state().params.type ~= 'list' then
			return submit()
		else
			return aux.when(can_send, submit)
		end
	end
end

function scan_page(i)
	i = i or 1
	local pages

	if i > (get_state().page_size or PAGE_SIZE) then
		do (get_state().params.on_page_scanned or pass)() end
		if get_query().blizzard_query and get_state().page < last_page(get_state().total_auctions) then
			get_state().page = get_state().page + 1
			if get_state().params.type ~= 'list' then
				-- be gentle with owner/bidder requests so the server does not drop them
				return aux.when(aux.later(PAGE_DELAY), submit_query)
			end
			return submit_query()
		else
			return scan()
		end
	end

	local auction_info = info.auction(i, get_state().params.type)
	if auction_info and (auction_info.owner or get_state().params.ignore_owner or aux.account_data.ignore_owner) then
		auction_info.index = i
		auction_info.page = get_state().page
		auction_info.blizzard_query = get_query().blizzard_query
		auction_info.query_type = get_state().params.type
		if get_query().blizzard_query and get_state().page then
			pages = last_page(get_state().total_auctions)
		end
		
		history.process_auction(auction_info, pages)
		
		-- pfUI (1.14): a bid needs a click, so the auto buy / auto bid while scanning is left out
		if not get_query().validator or get_query().validator(auction_info) then
			do (get_state().params.on_auction or pass)(auction_info) end
		end
	end

	return scan_page(i + 1)
end

function wait_for_results()
    if get_state().params.type == 'bidder' then
        return wait_for_bidder_results()
    elseif get_state().params.type == 'owner' then
        return wait_for_owner_results()
    elseif get_state().params.type == 'list' then
        return wait_for_list_results()
    end
end

function accept_results()
	local batch
	batch, get_state().total_auctions = GetNumAuctionItems(get_state().params.type)
	get_state().attempt = 0
	if get_state().params.type ~= 'list' then
		-- owner/bidder: read every auction in the batch instead of assuming 50 per page.
		-- If the batch already holds everything, the server does not page this list.
		get_state().page_size = max(batch or 0, 0)
		get_state().single_batch = (batch or 0) >= (get_state().total_auctions or 0)
	end
	do
		(get_state().params.on_page_loaded or pass)(
			get_state().page - (get_query().blizzard_query.first_page or 0) + 1,
			last_page(get_state().total_auctions) - (get_query().blizzard_query.first_page or 0) + 1,
			total_pages(get_state().total_auctions) - 1
		)
	end
	return scan_page()
end

-- Waits until is_ready() is true. If nothing arrives in time the page is requested again (a few times),
-- after that the scan is aborted with state.timed_out set, so the UI never stays "loading" forever.
function wait_for_reply(is_ready, listener_id)
	local state = get_state()
	local timeout = aux.later(REPLY_TIMEOUT)
	return aux.when(function() return is_ready() or timeout() end, function()
		if listener_id then aux.kill_listener(listener_id) end
		if is_ready() then
			return accept_results()
		end
		state.attempt = (state.attempt or 0) + 1
		if state.attempt >= MAX_ATTEMPTS then
			state.timed_out = true
			return abort(state.id)
		end
		-- back off a little (2s, 4s) before asking again, in case the server rate-limits us
		return aux.when(aux.later(state.attempt * 2), submit_query)
	end)
end

function wait_for_owner_results()
    local state = get_state()
    if (state.attempt or 0) == 0 and state.page == aux.current_owner_page() then
	    return accept_results()
    end
	local updated
	local listener_id = aux.event_listener('AUCTION_OWNED_LIST_UPDATE', function() updated = true end)
	return wait_for_reply(function() return updated end, listener_id)
end

function wait_for_bidder_results()
	return wait_for_reply(function() return aux.bids_loaded() end)
end

function wait_for_list_results()
    local updated, last_update
    local listener_id = aux.event_listener('AUCTION_ITEM_LIST_UPDATE', function()
        last_update = GetTime()
        updated = true
        if aux.account_data.debug then
            local batch, total = GetNumAuctionItems('list')
            aux.print(format('answer: %s auctions on this page, %s in all', tostring(batch), tostring(total)))
        end
    end)
    local timeout = aux.later(5, get_state().last_list_query)
    local ignore_owner = get_state().params.ignore_owner or aux.account_data.ignore_owner
	return aux.when(function()
		if not last_update and timeout() then
			return true
		end
		if last_update and GetTime() - last_update > 5 then
			return true
		end
		-- short circuiting order important, owner_data_complete must be called iif an update has happened.
		if updated and (ignore_owner or owner_data_complete()) then
			return true
		end
		updated = false
	end, function()
		aux.kill_listener(listener_id)
		if not last_update and timeout() then
			-- pfUI (1.14): asked again once; a second time without an answer is taken as no auctions (the
			-- server may not answer a search that finds nothing). It asked forever, the scan stayed on
			-- "Scanning auctions..." and the page kept the last search's auctions.
			local state = get_state()
			state.unanswered = (state.unanswered or 0) + 1
			if state.unanswered < 2 then
				if aux.account_data.debug then aux.print('no answer in 5 seconds, asking again') end
				return submit_query()
			end
			state.unanswered = 0
			if aux.account_data.debug then aux.print('no answer again: no auctions found') end
			state.total_auctions = 0
			do (state.params.on_page_scanned or pass)() end
			return scan()
		else
			get_state().unanswered = 0
			return accept_results()
		end
	end)
end

function owner_data_complete()
    for i = 1, PAGE_SIZE do
        local auction_info = info.auction(i, 'list')
        if auction_info and not auction_info.owner then
	        return false
        end
    end
    return true
end