-- Layout check for the mock client: resolves every frame's rectangle from its anchors the way the
-- client does, then reports, for a window, the controls and texts that stick out of it and the
-- buttons that overlap each other. Text widths are estimates (font size * 0.5 per character), so
-- text findings get a few pixels of tolerance.
--
-- usage (from a scenario): local layout = dofile("test/client/layout.lua")(mock)
--                          layout.CheckWindow(frame, "label")   -- findings go to mock.layoutIssues
return function(mock)
  local D = mock.D
  local G = mock.G
  local SCREEN_W, SCREEN_H = 1920, 1080
  local layout = {}
  mock.layoutIssues = mock.layoutIssues or {}

  local function effScale(o)
    local s, d = 1, D(o)
    while d do s = s * (d.scale or 1); d = d.parent and D(d.parent) end
    return s
  end

  local POINTS = {
    TOPLEFT = { 0, 1 }, TOP = { .5, 1 }, TOPRIGHT = { 1, 1 },
    LEFT = { 0, .5 }, CENTER = { .5, .5 }, RIGHT = { 1, .5 },
    BOTTOMLEFT = { 0, 0 }, BOTTOM = { .5, 0 }, BOTTOMRIGHT = { 1, 0 },
  }

  local cache, resolving
  local function textSize(d)
    local _, size = 12, 12
    if d.font then size = d.font[2] or 12
    elseif d.fontObject and D(d.fontObject) and D(d.fontObject).font then size = D(d.fontObject).font[2] or 12 end
    local text = tostring(d.text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "WW")
    return #text * size * .5, size
  end

  -- the rectangle of o in screen units: left, bottom, width, height (nil: not placed)
  local function rect(o)
    if o == nil then return 0, 0, SCREEN_W, SCREEN_H end
    if cache[o] == false then return nil end
    if cache[o] ~= nil then return unpack(cache[o]) end
    local d = D(o)
    if not d then return nil end
    if o == G.UIParent or o == G.WorldFrame then cache[o] = { 0, 0, SCREEN_W, SCREEN_H }; return 0, 0, SCREEN_W, SCREEN_H end
    if resolving[o] then return nil end -- anchor loop
    resolving[o] = true
    local es = effScale(o)
    local left, right, top, bottom, cx, cy
    for _, p in ipairs(d.points) do
      local point, rel, relPoint, x, y = p[1], mock.resolveRel(p[2]), p[3], p[4] or 0, p[5] or 0
      if p[2] ~= nil and rel == nil then rel = false end -- named anchor that does not exist
      local rl, rb, rw, rh
      if rel ~= false then rl, rb, rw, rh = rect(rel) end
      if rl then
        local rp = POINTS[relPoint] or POINTS.CENTER
        local px, py = rl + rw * rp[1] + x * es, rb + rh * rp[2] + y * es
        local sp = POINTS[point] or POINTS.CENTER
        if sp[1] == 0 then left = px elseif sp[1] == 1 then right = px else cx = px end
        if sp[2] == 0 then bottom = py elseif sp[2] == 1 then top = py else cy = py end
      end
    end
    resolving[o] = nil
    if not (left or right or cx) or not (top or bottom or cy) then cache[o] = false; return nil end
    local w, h = (d.w or 0) * es, (d.h or 0) * es
    if d.type == "FontString" and (w == 0 or h == 0) then
      local tw, th = textSize(d)
      if w == 0 then w = tw * es end
      if h == 0 then h = th * es end
    end
    if left and right then w = right - left end
    if top and bottom then h = top - bottom end
    left = left or (right and right - w) or (cx - w / 2)
    bottom = bottom or (top and top - h) or (cy - h / 2)
    cache[o] = { left, bottom, w, h }
    return left, bottom, w, h
  end
  -- (resolved again once a frame moved, resized or changed text: mock.geometry counts those)
  local resolvedAt
  layout.rect = function(o)
    if resolvedAt ~= mock.geometry or not mock.geometry then cache, resolving, resolvedAt = {}, {}, mock.geometry end
    return rect(o)
  end
  layout.effScale = effScale

  local function name(o)
    local d = D(o)
    if d.name then return d.name end
    local p = d.parent and D(d.parent)
    local text = d.text and (" \"" .. tostring(d.text):sub(1, 24) .. "\"") or ""
    return "<" .. d.type .. text .. " in " .. tostring(p and p.name or "?") .. ">"
  end

  local CONTROL = { Button = true, CheckButton = true, EditBox = true, Slider = true }
  local function collect(o, out, depth)
    if depth > 12 then return end
    local d = D(o)
    for _, r in ipairs(d.regions or {}) do
      local rd = D(r)
      if rd and rd.type == "FontString" and rd.shown and rd.text and rd.text ~= "" and (rd.alpha or 1) > 0 then
        out[#out + 1] = r
      end
    end
    for _, c in ipairs(d.children or {}) do
      local cd = D(c)
      -- (a scroll frame clips what is in it: its contents are not checked)
      -- (a frame that clips its children, such as a ScrollBox, hides what is outside it)
      if cd and cd.shown and (cd.alpha or 1) > 0 and cd.type ~= "ScrollFrame" and not cd.clips then
        if CONTROL[cd.type] then out[#out + 1] = c end
        collect(c, out, depth + 1)
      end
    end
  end

  -- what may sit outside a window: its tabs (below it, by design), its close button corner,
  -- frames the skin puts beside it on purpose; 'allow' adds names (Lua patterns)
  local OUTSIDE_OK = { "Tab%d+$", "TabButton%d*$", "CloseButton$" }
  local function allowedOutside(o, allow)
    local n = D(o).name or ""
    for _, pat in ipairs(OUTSIDE_OK) do if n:find(pat) then return true end end
    for _, pat in ipairs(allow or {}) do if n:find(pat) then return true end end
    -- children of an allowed frame (a tab's text)
    local p = D(o).parent
    if p and D(p).name then
      for _, pat in ipairs(OUTSIDE_OK) do if D(p).name:find(pat) then return true end end
    end
    return false
  end

  local function issue(window, kind, what, detail)
    local key = window .. " " .. kind .. " " .. what
    if not mock.layoutIssues[key] then
      mock.layoutIssues[key] = { window = window, kind = kind, what = what, detail = detail }
    end
  end

  -- window: a shown frame; label: how the report names it; opts.allow: name patterns that may
  -- sit outside; opts.bounds: the frame whose rectangle counts as the window (default: the
  -- window's pfUI backdrop, else the window)
  function layout.CheckWindow(window, label, opts)
    opts = opts or {}
    cache, resolving = {}, {}
    if not window or not D(window) or not mock.isShownChain(window) then return end
    -- a window that Blizzard's panel manager would place (shown here with Show) gets a fixed place;
    -- what is inside it is anchored to it anyway
    local wd = D(window)
    if #wd.points == 0 then
      local es = effScale(window)
      cache[window] = { 100, SCREEN_H - 100 - (wd.h or 0) * es, (wd.w or 0) * es, (wd.h or 0) * es }
    end
    local bounds = opts.bounds or rawget(window, "backdrop") or window
    local wl, wb, ww, wh = rect(bounds)
    if not wl or ww <= 0 or wh <= 0 then return end
    local items = {}
    collect(window, items, 0)
    local tol = 3
    local controls = {}
    local placed, unplaced = 0, 0
    mock.layoutStats = mock.layoutStats or {}
    for _, o in ipairs(items) do
      if mock.isShownChain(o) then
        -- a skinned drop down is seen as its pfUI box (the frame has Blizzard's invisible margins)
        local bd = rawget(o, "backdrop")
        local l, b, w, h = rect(bd and D(bd) and bd or o)
        if l and w > 0 and h > 0 then placed = placed + 1 else unplaced = unplaced + 1 end
        if l and w > 0 and h > 0 then
          local isText = D(o).type == "FontString"
          local t = isText and 8 or tol
          -- text in a box of fixed width (an explicit width, or anchored on both sides) that is
          -- clearly longer than the box: the game cuts it ("...") or lets it run over
          if isText then
            local od = D(o)
            local hasL, hasR = false, false
            for _, p in ipairs(od.points) do
              if p[1]:find("LEFT") then hasL = true end
              if p[1]:find("RIGHT") then hasR = true end
            end
            -- (a text with a width and no height of its own grows as many lines as it needs in the
            -- game, as the raid page's description)
            local autoHeight = (od.h or 0) == 0 and (od.w or 0) > 0
            local wrapping = od.wordwrap ~= false and (autoHeight or ((od.h or 0) > 0 and h > (select(2, textSize(od)) * 1.8)))
            if ((od.w or 0) > 0 or (hasL and hasR)) and not wrapping then
              local need = textSize(od) * effScale(o)
              if need > w * 1.15 + 4 then
                issue(label, "text cut", name(o), ("needs about %d px, has %d"):format(math.floor(need), math.floor(w)))
              end
            end
          end
          -- (pfUI's game menu puts its title above the menu on purpose)
          local titleAbove = isText and D(o).text == G.MAIN_MENU
          if not allowedOutside(o, opts.allow) and not titleAbove then
            local outL, outR = wl - l, (l + w) - (wl + ww)
            local outB, outT = wb - b, (b + h) - (wb + wh)
            local worst = math.max(outL, outR, outB, outT)
            if worst > t then
              local side = worst == outL and "left" or worst == outR and "right" or worst == outB and "bottom" or "top"
              issue(label, isText and "text outside" or "control outside", name(o),
                ("%d px past the %s edge"):format(math.floor(worst + .5), side))
            end
          end
          if not isText then controls[#controls + 1] = { o = o, l = l, b = b, w = w, h = h } end
        end
      end
    end
    mock.layoutStats[label] = { placed = placed, unplaced = unplaced }
    -- overlapping controls: two shown buttons / boxes covering each other by more than a few px
    -- (one inside the other is a part of it, such as a drop down's arrow, and does not count)
    for i = 1, #controls do
      local a = controls[i]
      for j = i + 1, #controls do
        local c = controls[j]
        local ox = math.min(a.l + a.w, c.l + c.w) - math.max(a.l, c.l)
        local oy = math.min(a.b + a.h, c.b + c.h) - math.max(a.b, c.b)
        if ox > 4 and oy > 4 then
          local inside = (a.l >= c.l - 1 and a.l + a.w <= c.l + c.w + 1 and a.b >= c.b - 1 and a.b + a.h <= c.b + c.h + 1)
            or (c.l >= a.l - 1 and c.l + c.w <= a.l + a.w + 1 and c.b >= a.b - 1 and c.b + c.h <= a.b + a.h + 1)
          -- buttons Blizzard never shows together (one or the other, by state)
          local na0, nc0 = D(a.o).name or "", D(c.o).name or ""
          local exclusive = (na0 == "PetitionFrameRequestButton" and nc0 == "PetitionFrameSignButton")
            or (nc0 == "PetitionFrameRequestButton" and na0 == "PetitionFrameSignButton")
          if not inside and not exclusive then
            local na, nc = name(a.o), name(c.o)
            if na > nc then na, nc = nc, na end
            -- tabs: Blizzard overlaps them on purpose (its slanted art hides it), pfUI's boxes show it
            -- (only tabs pfUI skinned: unskinned ones keep Blizzard's art, which hides it)
            local tabs = na:find("Tab%d+$") and nc:find("Tab%d+$") and rawget(a.o, "backdrop") and rawget(c.o, "backdrop")
            issue(label, tabs and "tabs overlap" or "controls overlap", na .. " / " .. nc, ("%dx%d px"):format(math.floor(ox), math.floor(oy)))
          end
        end
      end
    end
  end

  return layout
end
