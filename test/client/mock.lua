-- Offline mock of the 1.14 client for loading pfUI under plain Lua 5.1.
--
-- Built from real client data, not from memory:
--   * widget types and their exact method sets: BlizzardInterfaceResources WidgetAPI.lua
--   * global API names: GlobalAPI.lua (+ C_* return types from Blizzard_APIDocumentation)
--   * Blizzard's own Lua (FrameXML, SharedXML, Blizzard_* addons) is really executed
--   * Blizzard's XML frames/templates are instantiated from tools/mkclient.py output
-- A method a widget type does not have on the client is simply absent here, so calling it
-- fails the same way it does in the game.
--
-- Detectors (mock.report): Lua errors in handlers (with the file that raised them), protected
-- frame changes during combat lockdown, protected functions called by addon code, writes from
-- addon code to Blizzard globals and to fields of Blizzard frames.

local mock = { errors = {}, blocked = {}, taint = {}, blzErrors = 0, blzErrorList = {}, notes = {} }
local REAL_G = _G
mock.G = REAL_G

local function readall(p) local f = io.open(p, "rb"); if not f then return nil end local s = f:read("*a"); f:close(); return s end

-- ---------------------------------------------------------------- who is calling
local function callerSource(level)
  -- first stack frame outside this file
  level = level or 2
  while true do
    local info = debug.getinfo(level, "S")
    if not info then return nil end
    local s = info.source or ""
    if not s:find("client/mock.lua", 1, true) and s ~= "=[C]" then return s, info end
    level = level + 1
  end
end
mock.callerSource = callerSource
local ADDON_MARK = "AddOns/pfUI/"
local function fromAddon()
  for level = 3, 40 do
    local info = debug.getinfo(level, "S")
    if not info then return false end
    local s = info.source or ""
    if s:find(ADDON_MARK, 1, true) or s:find("AddOns\\pfUI\\", 1, true) then return true, s end
    if s:find("Interface/", 1, true) then return false end
  end
  return false
end
mock.fromAddon = fromAddon

local function shortSource(s)
  s = s or "?"
  s = s:gsub("^@", "")
  local a = s:find("AddOns/pfUI/", 1, true)
  if a then return "pfUI/" .. s:sub(a + 12) end
  local b = s:find("Interface", 1, true)
  if b then return s:sub(b) end
  return s
end
mock.shortSource = shortSource

local function addonFrameOf(tb)
  for line in (tb or ""):gmatch("[^\n]+") do
    local f = line:match("AddOns/pfUI/([^:]+:%d+)")
    if f then return "pfUI/" .. f end
  end
end

function mock.recordError(err, tb, context)
  local where = addonFrameOf(tb) or addonFrameOf(tostring(err))
  local key = tostring(err):gsub("^.-AddOns/pfUI/", "pfUI/")
  if where then
    if not mock.errors[key] then
      mock.errors[key] = { err = key, tb = tb, context = context, count = 0, order = mock.errorCount or 0 }
      mock.errorCount = (mock.errorCount or 0) + 1
    end
    mock.errors[key].count = mock.errors[key].count + 1
  else
    mock.blzErrors = mock.blzErrors + 1
    if #mock.blzErrorList < 400 then mock.blzErrorList[#mock.blzErrorList + 1] = (context or "") .. ": " .. tostring(err) end
  end
end

-- the client's "script ran too long": an instruction budget per top-level entry
mock.depth, mock.ops = 0, 0
-- (8e7: loading pfUI with a full profile, such as Nostalgia, runs in one ADDON_LOADED)
local LIMIT = tonumber(os.getenv("MOCK_LIMIT") or "") or 8e7
-- Only Lua the client runs counts (pfUI, the other addons, Blizzard's own UI code): the mock's own
-- files stand for the client's C code (frames, anchors, sizes), which the client does not count.
-- Handlers that code runs (OnSizeChanged, OnShow, ...) are addon code again and count.
local getinfo = debug.getinfo
local engineFile = {}
debug.sethook(function()
  local info = getinfo(2, "S")
  local src = info and info.source
  if src then
    local own = engineFile[src]
    if own == nil then own = src:find("test/client/", 1, true) ~= nil; engineFile[src] = own end
    if own then return end
  end
  mock.ops = mock.ops + 10000
  -- keeps failing until control is back at the top level, so inner pcalls cannot swallow it
  if mock.ops > LIMIT then error("script ran too long", 2) end
end, "", 10000)
function mock.enter() if mock.depth == 0 then mock.ops = 0 end mock.depth = mock.depth + 1 end
function mock.leave() mock.depth = mock.depth - 1 end

local function safecall(context, fn, ...)
  mock.enter()
  local r = mock.safecall_(context, fn, ...)
  mock.leave()
  return r
end
function mock.safecall_(context, fn, ...)
  local args, n = { ... }, select("#", ...)
  local ok, err = xpcall(function() return fn(unpack(args, 1, n)) end, function(e) return { e = e, tb = debug.traceback(tostring(e), 2) } end)
  if not ok then mock.recordError(err.e, err.tb, context) end
  return ok
end
mock.safecall = safecall

-- ---------------------------------------------------------------- client state
mock.state = {
  combat = false, time = 1000, frame = 0, locale = "enUS",
  build = { "1.14.2", "42597", "Feb 8 2022", 11402 },
  cvars = {}, bindings = {}, addonsLoaded = {}, timers = {},
  player = { name = "Tester", class = os.getenv("MOCK_CLASS") or "Shaman", classFile = string.upper(os.getenv("MOCK_CLASS") or "SHAMAN"), race = "Human", raceFile = "Human", level = 60, guid = "Player-1-00000001", faction = "Alliance" },
}
local state = mock.state

-- ---------------------------------------------------------------- widget engine
local WidgetAPI = dofile(assert(mock.resources, "set mock.resources first") .. "/WidgetAPI.lua")
local methodsOf = {}   -- type -> set of method names (with inheritance)
local function collect(t, set)
  local w = WidgetAPI[t]; if not w then return end
  for _, m in ipairs(w.methods or {}) do set[m] = true end
  for _, p in ipairs(w.inherits or {}) do collect(p, set) end
  return set
end
for t in pairs(WidgetAPI) do methodsOf[t] = collect(t, {}) end
local handlersOf = {}
local function collectH(t, set)
  local w = WidgetAPI[t]; if not w then return end
  for _, m in ipairs(w.handlers or {}) do set[m] = true end
  for _, p in ipairs(w.inherits or {}) do collectH(p, set) end
  return set
end
for t in pairs(WidgetAPI) do handlersOf[t] = collectH(t, {}) end
mock.methodsOf = methodsOf

-- like the client, an object is identified by the userdata in its [0] slot: Blizzard's secure
-- code builds surrogate tables that share it (RestrictedInfrastructure)
local byUD = {}                                      -- [0] userdata -> internal data
local objects = setmetatable({}, { __index = function(_, o) return type(o) == "table" and byUD[rawget(o, 0)] or nil end })
local blizzardUD = {}
local blizzard = setmetatable({}, { __index = function(_, o) return type(o) == "table" and blizzardUD[rawget(o, 0)] or nil end,
  __newindex = function(_, o, v) blizzardUD[rawget(o, 0)] = v end })
mock.objects, mock.blizzard, mock.byUD = objects, blizzard, byUD
-- function fields Blizzard code put on its own objects (mixins, XML key values, assignments):
-- the end-of-session scan in boot.lua compares them with what the fields hold then
local blzFrameFns = setmetatable({}, { __mode = "k" })
mock.blzFrameFns = blzFrameFns
local function noteBlizzardField(o, k, v)
  if type(v) == "function" and type(k) == "string" then
    local t = blzFrameFns[o]
    if not t then t = {}; blzFrameFns[o] = t end
    if t[k] == nil then t[k] = v end
  end
end
mock.noteBlizzardField = noteBlizzardField
local D = function(o) return type(o) == "table" and byUD[rawget(o, 0)] or nil end

local typeMT = {}      -- type -> metatable (shared by every object of the type, like the client)
local impl = {}        -- method implementations by name (used where the type has the method)

local STRATA = { WORLD = 0, BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }

local protectedOps = { Show = 1, Hide = 1, SetShown = 1, SetPoint = 1, SetAllPoints = 1, ClearAllPoints = 1, SetParent = 1,
  SetWidth = 1, SetHeight = 1, SetSize = 1, SetScale = 1, SetAttribute = 1, SetID = 1, EnableMouse = 1, SetFrameLevel = 1,
  SetFrameStrata = 1, Raise = 1, Lower = 1, RegisterForClicks = 1, SetToplevel = 1, SetMovable = 1, StartMoving = 1,
  SetUserPlaced = 1 }

-- protected: explicitly, or implicitly through a protected descendant (like the client)
local function isProtectedObj(o, depth)
  local d = D(o)
  if not d then return false end
  if d.protected then return true end
  if (depth or 0) > 12 then return false end
  for _, c in ipairs(d.children) do
    if isProtectedObj(c, (depth or 0) + 1) then return true end
  end
  return false
end

local function checkLockdown(o, name)
  if state.combat and protectedOps[name] and isProtectedObj(o) then
    local isAddon = fromAddon()
    if isAddon then
      local tb = debug.traceback("", 3)
      local where = addonFrameOf(tb) or "?"
      local key = where .. " " .. name
      mock.blocked[key] = mock.blocked[key] or { where = where, op = name, frame = o.GetName and o:GetName() or tostring(o), count = 0, tb = tb }
      mock.blocked[key].count = mock.blocked[key].count + 1
      return true
    end
  end
end

local function newObject(otype, name, parent, isBlizzard)
  local mt = typeMT[otype]
  if not mt then error("Unknown frame type '" .. tostring(otype) .. "'", 3) end
  local ud = newproxy()
  local o = setmetatable({ [0] = ud }, mt)
  byUD[ud] = { obj = o, type = otype, name = name, parent = nil, children = {}, regions = {}, points = {}, scripts = {},
    shown = true, w = 0, h = 0, alpha = 1, scale = 1, strata = "MEDIUM", level = 0, events = {}, attrs = {},
    enabled = true, text = nil, value = 0, min = 0, max = 0, checked = false, id = 0, mouse = false }
  if isBlizzard then blizzard[o] = true end
  if parent then impl.SetParent(o, parent, true) end
  if name and name ~= "" then REAL_G[name] = o end
  return o
end
mock.newObject = newObject

-- generic method: absent behaviour, returns nothing
local function stub() end

-- -------- implementations
function impl:GetName() return D(self).name end
function impl:GetDebugName() return D(self).name or tostring(self) end
function impl:GetObjectType() return D(self).type end
function impl:IsObjectType(t)
  local function isa(tt) if tt == t then return true end local w = WidgetAPI[tt]; for _, p in ipairs(w and w.inherits or {}) do if isa(p) then return true end end end
  return isa(D(self).type) or false
end
function impl:IsForbidden() return false end
function impl:IsProtected() local p = D(self).protected; return p and true or false, p and true or false end
function impl:CanChangeProtectedState() return not state.combat end
function impl:GetParent() return D(self).parent end
function impl:SetParent(p, internal)
  local d = D(self)
  if type(p) == "string" then p = REAL_G[p] end
  if d.parent then
    local pd = D(d.parent)
    if pd then
      local list = d.isRegion and pd.regions or pd.children
      for i, c in ipairs(list) do if c == self then table.remove(list, i) break end end
    end
  end
  d.parent = p
  if p and D(p) then
    local pd = D(p)
    table.insert(d.isRegion and pd.regions or pd.children, self)
    if not d.levelSet then d.level = (pd.level or 0) + 1 end
    if not d.strataSet then d.strata = pd.strata end
  end
end
function impl:GetChildren() local c = D(self).children; return unpack(c) end
function impl:GetNumChildren() return #D(self).children end
function impl:GetRegions() return unpack(D(self).regions) end
function impl:GetNumRegions() return #D(self).regions end
local function isShownChain(o)
  local d = D(o)
  while d do
    if not d.shown then return false end
    if not d.parent then return true end
    d = D(d.parent)
  end
  return true
end
local function fireShowHide(o, script, visited)
  -- OnShow/OnHide reach the frame and its visible descendants
  local d = D(o)
  if not d or not d.shown then return end
  mock.RunScript(o, script)
  for _, c in ipairs(d.children) do fireShowHide(c, script) end
end
function impl:Show()
  local d = D(self)
  if d.shown then return end
  if checkLockdown(self, "Show") then return end
  d.shown = true
  if not d.parent or isShownChain(d.parent) then fireShowHide(self, "OnShow") end
end
function impl:Hide()
  local d = D(self)
  if not d.shown then return end
  if checkLockdown(self, "Hide") then return end
  local wasVisible = isShownChain(self)
  if wasVisible then fireShowHide(self, "OnHide") end
  d.shown = false
end
function impl:SetShown(v) if v then impl.Show(self) else impl.Hide(self) end end
function impl:IsShown() return D(self).shown and true or false end
function impl:IsVisible() return isShownChain(self) end
function impl:SetPoint(point, rel, relPoint, x, y)
  if checkLockdown(self, "SetPoint") then return end
  local d = D(self)
  if type(rel) == "number" then rel, relPoint, x, y = nil, nil, rel, relPoint end
  -- SetPoint(point, frame, x, y): the relative point is the point itself
  if type(relPoint) == "number" then relPoint, x, y = nil, relPoint, x end
  if type(rel) == "string" then rel = REAL_G[rel] end
  if rel == self then error("Cannot anchor to itself", 2) end
  if rel == nil and relPoint == nil then rel = d.parent end
  for i, p in ipairs(d.points) do if p[1] == point then table.remove(d.points, i) break end end
  table.insert(d.points, { point, rel or d.parent, relPoint or point, x or 0, y or 0 })
end
function impl:SetAllPoints(rel)
  if checkLockdown(self, "SetAllPoints") then return end
  local d = D(self); d.points = { { "TOPLEFT", rel or d.parent, "TOPLEFT", 0, 0 }, { "BOTTOMRIGHT", rel or d.parent, "BOTTOMRIGHT", 0, 0 } }
  d.allpoints = rel or d.parent
end
function impl:ClearAllPoints() if checkLockdown(self, "ClearAllPoints") then return end D(self).points = {}; D(self).allpoints = nil end
function impl:GetNumPoints() return #D(self).points end
-- an XML anchor's relative frame, kept as a name or a relativeKey path until it exists
local function resolveRel(rel)
  if type(rel) == "string" then return REAL_G[rel] end
  if type(rel) == "table" and rel.key and not D(rel) then
    local cur = rel.from
    for part in rel.key:gmatch("[^%.]+") do
      if not cur then return nil end
      if part == "$parent" or part == "$Parent" then cur = D(cur) and D(cur).parent
      else cur = cur[part] end
    end
    return cur
  end
  return rel
end
mock.resolveRel = resolveRel
function impl:SetClipsChildren(v) D(self).clips = v and true or nil end
function impl:DoesClipChildren() return D(self).clips and true or false end
function impl:GetPoint(i) local p = D(self).points[i or 1]; if p then return p[1], resolveRel(p[2]), p[3], p[4], p[5] end end
-- anchors on both edges of an axis (TOP and BOTTOM, LEFT and RIGHT) set the frame's size on it, as
-- in the client: GetHeight is then the anchored span (offsets included), whatever SetHeight gave
local layoutCalc
local function anchoredSize(o, axis)
  local d = D(o)
  local a, b
  for _, p in ipairs(d.points) do
    local pt = p[1] or ""
    if axis == "h" then
      if pt:find("^TOP") then a = true elseif pt:find("^BOTTOM") then b = true end
    else
      if pt:find("LEFT$") then a = true elseif pt:find("RIGHT$") then b = true end
    end
  end
  if not (a and b) then return nil end
  layoutCalc = layoutCalc or dofile("test/client/layout.lua")(mock)
  local ok, l, bt, w, h = pcall(layoutCalc.rect, o)
  if not ok or not l then return nil end
  local es = layoutCalc.effScale(o)
  return (axis == "w" and w or h) / es
end
local function size(o, axis)
  local d = D(o)
  local anchored = anchoredSize(o, axis)
  if anchored then return anchored end
  local v = axis == "w" and d.w or d.h
  if (v == 0 or not v) and (d.allpoints or #d.points >= 2) then
    local rel = d.allpoints or (d.points[1] and resolveRel(d.points[1][2]))
    if rel and rel ~= o and D(rel) then return size(rel, axis) end
  end
  return v or 0
end
function impl:SetWidth(w) if checkLockdown(self, "SetWidth") then return end D(self).w = tonumber(w) or 0; mock.RunScript(self, "OnSizeChanged", D(self).w, D(self).h) end
function impl:SetHeight(h) if checkLockdown(self, "SetHeight") then return end D(self).h = tonumber(h) or 0; mock.RunScript(self, "OnSizeChanged", D(self).w, D(self).h) end
function impl:SetSize(w, h) if checkLockdown(self, "SetSize") then return end D(self).w = tonumber(w) or 0; D(self).h = tonumber(h or w) or 0; mock.RunScript(self, "OnSizeChanged", D(self).w, D(self).h) end
function impl:GetWidth() return size(self, "w") end
function impl:GetHeight() return size(self, "h") end
function impl:GetSize() return size(self, "w"), size(self, "h") end
-- a frame's edges from its anchors, as the client resolves them (test/client/layout.lua), in the
-- frame's own scale; a frame the anchors do not place (one the panel manager would) keeps a
-- fixed spot
-- (realRect uses the same layout module as anchoredSize, loaded once)
local function realRect(self)
  layoutCalc = layoutCalc or dofile("test/client/layout.lua")(mock)
  local ok, l, b, w, h = pcall(layoutCalc.rect, self)
  if ok and l then
    local es = layoutCalc.effScale(self)
    return l / es, b / es, w / es, h / es
  end
  return 100, 500 - size(self, "h"), size(self, "w"), size(self, "h")
end
function impl:GetLeft() return (realRect(self)) end
function impl:GetRight() local l, _, w = realRect(self); return l + w end
function impl:GetTop() local _, b, _, h = realRect(self); return b + h end
function impl:GetBottom() local _, b = realRect(self); return b end
function impl:GetCenter() local l, b, w, h = realRect(self); return l + w / 2, b + h / 2 end
function impl:GetRect() return realRect(self) end
function impl:GetScaledRect() return 100, 500 - size(self, "h"), size(self, "w"), size(self, "h") end
function impl:GetBoundsRect() return 100, 500 - size(self, "h"), size(self, "w"), size(self, "h") end
function impl:IsAnchoringRestricted() return false end
function impl:IsRectValid() return true end
function impl:IsDragging() return false end
function impl:SetScale(s) if checkLockdown(self, "SetScale") then return end D(self).scale = s end
function impl:GetScale() return D(self).scale or 1 end
function impl:GetEffectiveScale() local s, d = 1, D(self); while d do s = s * (d.scale or 1); d = d.parent and D(d.parent) end return s end
function impl:SetAlpha(a) D(self).alpha = a end
function impl:GetAlpha() return D(self).alpha or 1 end
function impl:GetEffectiveAlpha() return D(self).alpha or 1 end
function impl:SetFrameStrata(s) if checkLockdown(self, "SetFrameStrata") then return end if STRATA[s] then D(self).strata = s; D(self).strataSet = true end end
function impl:GetFrameStrata() return D(self).strata end
function impl:SetFrameLevel(l) if checkLockdown(self, "SetFrameLevel") then return end D(self).level = tonumber(l) or 0; D(self).levelSet = true end
function impl:GetFrameLevel() return D(self).level or 0 end
function impl:SetDrawLayer(l, s) D(self).layer = l; D(self).sublevel = s end
function impl:GetDrawLayer() return D(self).layer or "ARTWORK", D(self).sublevel or 0 end
function impl:SetID(i) if checkLockdown(self, "SetID") then return end D(self).id = tonumber(i) or 0 end
function impl:GetID() return D(self).id or 0 end
function impl:SetScript(name, fn)
  local d = D(self)
  if not handlersOf[d.type][name] then error(("%s:SetScript(): %s doesn't have a \"%s\" script"):format(d.type, d.name or "<unnamed>", tostring(name)), 2) end
  local isAddon, src = fromAddon()
  -- the rule: never replace (or clear) the handler a Blizzard frame already has; HookScript instead
  if isAddon and blizzard[self] and d.scripts[name] and not (d.scriptOwner and d.scriptOwner[name] == "addon") then
    local tb = debug.traceback("", 2)
    local where = addonFrameOf(tb) or shortSource(src)
    local oname = (d.name or ("<anon " .. d.type .. ">")) .. ":" .. name
    mock.taint["script " .. oname .. " " .. where] = { kind = "script", where = where, name = oname }
  end
  d.scripts[name] = fn
  d.scriptOwner = d.scriptOwner or {}
  d.scriptOwner[name] = isAddon and "addon" or "blizzard"
end
function impl:GetScript(name) return D(self).scripts[name] end
function impl:HasScript(name) return handlersOf[D(self).type][name] and true or false end
function impl:HookScript(name, fn)
  local d = D(self)
  if not handlersOf[d.type][name] then error(("%s:HookScript(): doesn't have a \"%s\" script"):format(d.type, tostring(name)), 2) end
  local old = d.scripts[name]
  if old then d.scripts[name] = function(...) old(...); return fn(...) end else d.scripts[name] = fn end
end
function impl:RegisterEvent(e)
  if not mock.events[e] and not fromAddon() then mock.events[e] = true end
  if not mock.events[e] then error(("%s:RegisterEvent(): Attempt to register unknown event \"%s\""):format(D(self).type, tostring(e)), 2) end
  D(self).events[e] = true; mock.eventFrames[self] = true
  if D(self).unitFilter then D(self).unitFilter[e] = nil end
end
-- the client delivers an event registered for units only when its first value is one of them
function impl:RegisterUnitEvent(e, ...)
  impl.RegisterEvent(self, e)
  local d = D(self)
  d.unitFilter = d.unitFilter or {}
  local units = {}
  for i = 1, select("#", ...) do local u = select(i, ...); if u then units[u] = true end end
  d.unitFilter[e] = next(units) and units or nil
end
function impl:UnregisterEvent(e)
  if not mock.events[e] and not fromAddon() then mock.events[e] = true end
  if not mock.events[e] then error(("%s:UnregisterEvent(): Attempt to unregister unknown event \"%s\""):format(D(self).type, tostring(e)), 2) end
  D(self).events[e] = nil
  if D(self).unitFilter then D(self).unitFilter[e] = nil end
end
function impl:UnregisterAllEvents() D(self).events = {}; D(self).unitFilter = nil end
function impl:IsEventRegistered(e) return D(self).events[e] and true or false end
function impl:RegisterAllEvents() D(self).allEvents = true; mock.eventFrames[self] = true end
function impl:SetAttribute(k, v)
  if checkLockdown(self, "SetAttribute") then return end
  D(self).attrs[k] = v
  mock.RunScript(self, "OnAttributeChanged", k, v)
end
-- GetAttribute(name) or the client's GetAttribute(prefix, name, suffix): modifier prefix ("shift-")
-- and button suffix ("2"), with "*" standing for any, most specific first
function impl:GetAttribute(a, b, c)
  local attrs = D(self).attrs
  if b == nil then return attrs[a] end
  local prefix, name, suffix = a or "", b, c or ""
  for _, key in ipairs({ prefix .. name .. suffix, "*" .. name .. suffix, prefix .. name .. "*", "*" .. name .. "*",
    name .. suffix, name .. "*", prefix .. name, name }) do
    local v = attrs[key]
    if v ~= nil then return v end
  end
end
function impl:EnableMouse(v) if checkLockdown(self, "EnableMouse") then return end D(self).mouse = v and true or false end
function impl:IsMouseEnabled() return D(self).mouse end
function impl:SetMouseClickEnabled(v) D(self).mouse = v and true or false end
function impl:SetMouseMotionEnabled(v) D(self).motion = v and true or false end
function impl:IsMouseClickEnabled() return D(self).mouse end
function impl:IsMouseMotionEnabled() return D(self).motion end
function impl:EnableKeyboard(v) D(self).keyboard = v and true or false end
function impl:IsKeyboardEnabled() return D(self).keyboard or false end
function impl:EnableMouseWheel(v) D(self).wheel = v and true or false end
function impl:IsMouseWheelEnabled() return D(self).wheel or false end
function impl:IsMouseOver() return false end
function impl:SetMovable(v) D(self).movable = v end
function impl:IsMovable() return D(self).movable or false end
function impl:SetResizable(v) D(self).resizable = v end
function impl:IsResizable() return D(self).resizable or false end
function impl:IsUserPlaced() return D(self).userPlaced or false end
function impl:SetUserPlaced(v) D(self).userPlaced = v end
function impl:IsToplevel() return false end
function impl:IsClampedToScreen() return D(self).clamp or false end
function impl:SetClampedToScreen(v) D(self).clamp = v end
function impl:GetHitRectInsets() return 0, 0, 0, 0 end
function impl:GetClampRectInsets() return 0, 0, 0, 0 end
function impl:GetResizeBounds() return 0, 0, 0, 0 end
function impl:GetMaxResize() return 0, 0 end
function impl:GetMinResize() return 0, 0 end
function impl:CreateTexture(name, layer, template, sub)
  local t = newObject("Texture", name and name:gsub("%$parent", D(self).name or ""), nil, not fromAddon())
  D(t).isRegion = true; impl.SetParent(t, self); D(t).layer = layer
  if template then mock.ApplyTemplates(t, template) end
  return t
end
function impl:CreateMaskTexture(name, layer, template)
  local t = newObject("MaskTexture", name, nil); D(t).isRegion = true; impl.SetParent(t, self); return t
end
function impl:CreateLine(name, layer, template)
  local t = newObject("Line", name, nil); D(t).isRegion = true; impl.SetParent(t, self); return t
end
function impl:CreateFontString(name, layer, template)
  local t = newObject("FontString", name and name:gsub("%$parent", D(self).name or ""), nil, not fromAddon())
  D(t).isRegion = true; impl.SetParent(t, self); D(t).layer = layer
  if template then
    if REAL_G[template] and D(REAL_G[template]) and D(REAL_G[template]).type == "Font" then D(t).fontObject = REAL_G[template]
    else mock.ApplyTemplates(t, template) end
  end
  return t
end
function impl:CreateAnimationGroup(name, template)
  local a = newObject("AnimationGroup", name, nil); D(a).owner = self; D(a).isRegion = true; impl.SetParent(a, self); D(a).anims = {}; return a
end
function impl:CreateAnimation(atype, name, template)
  atype = atype or "Animation"
  if atype == "" then atype = "Animation" end
  local a = newObject(atype, name, nil); D(a).isRegion = true; D(a).group = self; table.insert(D(self).anims, a); return a
end
function impl:GetProgress() return 0 end
function impl:GetSmoothProgress() return 0 end
function impl:GetElapsed() return 0 end
function impl:GetLooping() return "NONE" end
function impl:GetAnimations() return unpack(D(self).anims or {}) end
function impl:Play() D(self).playing = true end
function impl:Stop() D(self).playing = false end
function impl:IsPlaying() return D(self).playing or false end
function impl:GetRegionParent() return D(self).group and D(D(self).group).owner or D(self).owner end
function impl:SetDuration(v) D(self).duration = v end
function impl:GetDuration() return D(self).duration or 0 end
function impl:SetText(t) D(self).text = t ~= nil and tostring(t) or nil; if D(self).type == "EditBox" then mock.RunScript(self, "OnTextChanged", false) end end
function impl:GetText() return D(self).text or (D(self).type == "EditBox" and "" or nil) end
function impl:SetFormattedText(fmt, ...) impl.SetText(self, string.format(fmt, ...)) end
function impl:GetStringWidth() return #(D(self).text or "") * 6 end
function impl:GetUnboundedStringWidth() return #(D(self).text or "") * 6 end
function impl:GetStringHeight() return 12 end
function impl:GetNumLines() return 1 end
function impl:IsTruncated() return false end
-- a SimpleHTML takes the text type first: SetFont("p", path, size), GetFont("p")
local TEXTTYPE = { p = true, h1 = true, h2 = true, h3 = true, P = true, H1 = true, H2 = true, H3 = true }
function impl:SetFont(path, sz, flags, extra)
  if TEXTTYPE[path] and type(sz) == "string" then path, sz, flags = sz, flags, extra end
  D(self).font = { path, sz, flags }; return true
end
function impl:GetFont()
  local d = D(self)
  if d.font then return d.font[1], d.font[2], d.font[3] end
  if d.fontObject and d.fontObject ~= self and D(d.fontObject) then return impl.GetFont(d.fontObject) end
  return "Fonts\\FRIZQT__.TTF", 12, ""
end
function impl:GetLineHeight() local _, size = impl.GetFont(self); return size or 12 end
function impl:SetFontObject(f) if type(f) == "string" then f = REAL_G[f] end D(self).fontObject = f end
function impl:GetFontObject() return D(self).fontObject end
function impl:SetTextColor(r, g, b, a) D(self).tc = { r, g, b, a } end
function impl:GetTextColor() local c = D(self).tc or { 1, 1, 1, 1 }; return c[1], c[2], c[3], c[4] or 1 end
function impl:SetShadowColor(r, g, b, a) D(self).sc = { r, g, b, a } end
function impl:GetShadowColor() local c = D(self).sc or { 0, 0, 0, 1 }; return c[1], c[2], c[3], c[4] end
function impl:GetShadowOffset() return 0, 0 end
function impl:GetJustifyH() return D(self).jh or "CENTER" end
function impl:GetJustifyV() return D(self).jv or "MIDDLE" end
function impl:SetJustifyH(v) D(self).jh = v end
function impl:SetJustifyV(v) D(self).jv = v end
function impl:GetSpacing() return 0 end
function impl:GetIndentedWordWrap() return false end
function impl:CanWordWrap() return true end
function impl:CanNonSpaceWrap() return false end
function impl:GetMaxLines() return 0 end
function impl:GetFieldSize() return 0 end
-- a picture of pfUI's own folder that is not there: 1.12 drew nothing, 1.14 draws its missing-texture
-- green (the report lists them: mock.missingTextures)
mock.missingTextures = {}
local pfUIFiles -- every file in pfUI's folder, lower case (the game finds files in any case)
local function checkPfUITexture(t)
  if type(t) ~= "string" then return end
  local rel = t:gsub("\\", "/"):lower()
  if not rel:find("^interface/addons/pfui/") then return end
  if not pfUIFiles then
    pfUIFiles = {}
    local p = io.popen("cd pfUI 2>/dev/null && find . -type f")
    if p then
      for line in p:lines() do pfUIFiles[line:sub(3):lower()] = true end
      p:close()
    end
  end
  rel = rel:sub(#"interface/addons/pfui/" + 1)
  if not (pfUIFiles[rel] or pfUIFiles[rel .. ".tga"] or pfUIFiles[rel .. ".blp"]) then mock.missingTextures[t] = true end
end
function impl:SetTexture(t) checkPfUITexture(t); D(self).texture = t; return true end
function impl:GetTexture() return D(self).texture end
function impl:GetTextureFileID() return type(D(self).texture) == "number" and D(self).texture or nil end
function impl:GetTextureFilePath() return type(D(self).texture) == "string" and D(self).texture or nil end
function impl:SetColorTexture(r, g, b, a) D(self).texture = "color" end
function impl:SetAtlas(a) D(self).atlas = a; D(self).texture = nil end
function impl:GetAtlas() return D(self).atlas end
function impl:SetVertexColor(r, g, b, a) D(self).vc = { r, g, b, a } end
function impl:GetVertexColor() local c = D(self).vc or { 1, 1, 1, 1 }; return c[1], c[2], c[3], c[4] or 1 end
-- a colour picker keeps its colour and reports a new one to its OnColorSelect, as the game does
function impl:SetColorRGB(r, g, b)
  local d = D(self)
  d.rgb = { tonumber(r) or 0, tonumber(g) or 0, tonumber(b) or 0 }
  mock.RunScript(self, "OnColorSelect", d.rgb[1], d.rgb[2], d.rgb[3])
end
function impl:GetColorRGB()
  local c = D(self).rgb or { 1, 1, 1 }
  return c[1], c[2], c[3]
end

-- (kept as the game does: left, right, top, bottom, read back as the eight corner values)
function impl:SetTexCoord(l, r, t, b, ...)
  if select("#", ...) > 0 then return end
  D(self).texcoord = { tonumber(l) or 0, tonumber(r) or 1, tonumber(t) or 0, tonumber(b) or 1 }
end
function impl:GetTexCoord()
  local c = D(self).texcoord
  if not c then return 0, 0, 0, 1, 1, 0, 1, 1 end
  return c[1], c[3], c[1], c[4], c[2], c[3], c[2], c[4]
end
function impl:GetBlendMode() return "BLEND" end
function impl:IsDesaturated() return false end
function impl:GetDesaturation() return 0 end
function impl:GetRotation() return 0 end
function impl:GetHorizTile() return false end
function impl:GetVertTile() return false end
function impl:GetNumMaskTextures() return 0 end
function impl:GetMaskTexture() return nil end
-- buttons
local function texGetterSetter(slot)
  impl["Get" .. slot] = function(self) return D(self)[slot] end
  impl["Set" .. slot] = function(self, tex)
    local d = D(self)
    if tex == nil or tex == "" then
      if d[slot] then impl.SetTexture(d[slot], nil) end
      return
    end
    if type(tex) == "table" and D(tex) then d[slot] = tex; return end
    if not d[slot] then
      local t = newObject("Texture", nil, nil); D(t).isRegion = true; impl.SetParent(t, self); d[slot] = t
    end
    impl.SetTexture(d[slot], tex)
  end
end
for _, slot in ipairs({ "NormalTexture", "PushedTexture", "HighlightTexture", "DisabledTexture", "CheckedTexture",
  "DisabledCheckedTexture", "ThumbTexture", "StatusBarTexture", "ColorWheelTexture", "ColorWheelThumbTexture",
  "ColorValueTexture", "ColorValueThumbTexture" }) do texGetterSetter(slot) end
impl.SetNormalAtlas = function(self, a) impl.SetNormalTexture(self, a) end
impl.SetPushedAtlas = function(self, a) impl.SetPushedTexture(self, a) end
impl.SetHighlightAtlas = function(self, a) impl.SetHighlightTexture(self, a) end
impl.SetDisabledAtlas = function(self, a) impl.SetDisabledTexture(self, a) end
function impl:GetFontString() return D(self).FontString end
function impl:SetFontString(fs) D(self).FontString = fs end
function impl:GetNormalFontObject() return D(self).nfo end
function impl:SetNormalFontObject(f) D(self).nfo = f end
function impl:GetHighlightFontObject() return D(self).hfo end
function impl:SetHighlightFontObject(f) D(self).hfo = f end
function impl:GetDisabledFontObject() return D(self).dfo end
function impl:SetDisabledFontObject(f) D(self).dfo = f end
function impl:GetTextWidth() return #(D(self).text or "") * 6 end
function impl:GetTextHeight() return 12 end
function impl:GetButtonState() return "NORMAL" end
function impl:GetPushedTextOffset() return 0, 0 end
function impl:GetMotionScriptsWhileDisabled() return false end
local ButtonSetText = function(self, t)
  local d = D(self)
  d.text = t ~= nil and tostring(t) or nil
  if d.FontString then impl.SetText(d.FontString, t) elseif t then
    local fs = newObject("FontString", nil, nil); D(fs).isRegion = true; impl.SetParent(fs, self); d.FontString = fs; impl.SetText(fs, t)
  end
end
function impl:Enable() D(self).enabled = true end
function impl:Disable() D(self).enabled = false end
function impl:SetEnabled(v) D(self).enabled = v and true or false end
function impl:IsEnabled() return D(self).enabled and true or false end
function impl:Click(button)
  -- (as in the game: a check button's tick flips before its scripts run)
  if D(self).type == "CheckButton" and self.SetChecked and self:IsEnabled() ~= false then self:SetChecked(not self:GetChecked()) end
  mock.RunScript(self, "PreClick", button or "LeftButton", false); mock.RunScript(self, "OnClick", button or "LeftButton", false); mock.RunScript(self, "PostClick", button or "LeftButton", false) end
function impl:RegisterForClicks() end
function impl:RegisterForDrag() end
function impl:SetChecked(v) D(self).checked = v and true or false end
function impl:GetChecked() return D(self).checked end
-- bars, sliders
function impl:SetMinMaxValues(a, b) D(self).min, D(self).max = tonumber(a) or 0, tonumber(b) or 0 end
function impl:GetMinMaxValues() return D(self).min, D(self).max end
function impl:SetValue(v)
  local d = D(self)
  v = tonumber(v) or 0
  -- (as the game: a slider keeps its value in its range and on its value step -- a row list's
  -- bar snaps to whole rows)
  if d.type == "Slider" then
    local lo, hi = self:GetMinMaxValues()
    if lo and hi and hi >= lo then v = math.max(lo, math.min(hi, v)) end
    local step = d.step or 0
    if step > 0 then v = (lo or 0) + math.floor((v - (lo or 0)) / step + .5) * step end
  end
  d.value = v
  mock.RunScript(self, "OnValueChanged", d.value, false)
end
function impl:GetValue() return D(self).value end
function impl:SetValueStep(v) D(self).step = v end
function impl:GetValueStep() return D(self).step or 0 end
function impl:GetOrientation() return D(self).orient or "HORIZONTAL" end
function impl:SetOrientation(o) D(self).orient = o end
function impl:SetStatusBarColor(r, g, b, a) D(self).sbc = { r, g, b, a } end
function impl:GetStatusBarColor() local c = D(self).sbc or { 1, 1, 1, 1 }; return c[1], c[2], c[3], c[4] or 1 end
function impl:GetObeyStepOnDrag() return false end
function impl:GetStepsPerPage() return 1 end
function impl:IsDraggingThumb() return false end
function impl:GetReverseFill() return false end
function impl:GetRotatesTexture() return false end
function impl:GetFillStyle() return "STANDARD" end
-- scroll frames
function impl:SetScrollChild(c) D(self).scrollChild = c; if c then impl.SetParent(c, self) end end
function impl:GetScrollChild() return D(self).scrollChild end
function impl:GetVerticalScrollRange() return D(self).vrange or 0 end
function impl:GetHorizontalScrollRange() return 0 end
function impl:GetVerticalScroll() return D(self).vscroll or 0 end
function impl:GetHorizontalScroll() return 0 end
function impl:SetVerticalScroll(v) if D(self).vscroll == v then return end D(self).vscroll = v; mock.RunScript(self, "OnVerticalScroll", v) end
function impl:UpdateScrollChildRect() end
-- edit box
function impl:SetAutoFocus(v) D(self).autofocus = v end
function impl:IsAutoFocus() return D(self).autofocus ~= false end
function impl:SetFocus() mock.focus = self end
function impl:ClearFocus() if mock.focus == self then mock.focus = nil end end
function impl:HasFocus() return mock.focus == self end
function impl:GetNumber() return tonumber(D(self).text) or 0 end
function impl:SetNumber(n) D(self).text = tostring(n) end
function impl:GetNumLetters() return #(D(self).text or "") end
function impl:IsMultiLine() return D(self).multi or false end
function impl:SetMultiLine(v) D(self).multi = v end
function impl:GetMaxLetters() return 0 end
function impl:GetMaxBytes() return 0 end
function impl:GetCursorPosition() return 0 end
function impl:GetTextInsets() return 0, 0, 0, 0 end
-- an edit box's history, as the game keeps it (the arrows go through it)
function impl:AddHistoryLine(t) local d = D(self); d.history = d.history or {}; table.insert(d.history, t) end
function impl:GetHistoryLines() return D(self).history and #D(self).history or 0 end
function impl:ClearHistory() D(self).history = {} end
mock.History = function(box) return D(box).history or {} end
function impl:GetInputLanguage() return "ROMAN" end
function impl:GetAltArrowKeyMode() return false end
function impl:GetBlinkSpeed() return 0.5 end
function impl:IsNumeric() return false end
function impl:IsPassword() return false end
function impl:IsCountInvisibleLetters() return false end
function impl:HighlightText() end
function impl:Insert(t) D(self).text = (D(self).text or "") .. tostring(t) end
-- message frames
function impl:AddMessage(t) D(self).lastMessage = t; D(self).messages = (D(self).messages or 0) + 1 end
-- a scrolling message frame's position: lines scrolled up from the newest
function impl:ScrollUp() D(self).scroll = (D(self).scroll or 0) + 1 end
function impl:ScrollDown() D(self).scroll = math.max(0, (D(self).scroll or 0) - 1) end
function impl:ScrollToBottom() D(self).scroll = 0 end
function impl:AtBottom() return (D(self).scroll or 0) == 0 end
function impl:GetScrollOffset() return D(self).scroll or 0 end
function impl:GetNumMessages() return D(self).messages or 0 end
function impl:GetFadeDuration() return 3 end
function impl:GetTimeVisible() return 10 end
function impl:GetFading() return true end
function impl:GetInsertMode() return "BOTTOM" end
-- tooltips
function impl:SetOwner(o, anchor) D(self).owner = o; D(self).lines = 0 end
function impl:GetOwner() return D(self).owner end
function impl:GetAnchorType() return "ANCHOR_NONE" end
function impl:NumLines() return D(self).lines or 0 end
function impl:AddLine() D(self).lines = (D(self).lines or 0) + 1 end
function impl:AddDoubleLine() D(self).lines = (D(self).lines or 0) + 1 end
function impl:ClearLines() D(self).lines = 0 end
function impl:IsOwned(o) return D(self).owner == o end
function impl:GetUnit() return nil end
function impl:GetItem() return nil end
function impl:GetSpell() return nil end
function impl:GetPadding() return 0, 0 end
function impl:GetMinimumWidth() return 0 end
function impl:IsEquippedItem() return false end
function impl:IsUnit() return false end
-- cooldown
function impl:GetCooldownTimes() return 0, 0 end
function impl:GetCooldownDuration() return 0 end
function impl:GetDrawEdge() return false end
function impl:GetDrawSwipe() return true end
function impl:GetDrawBling() return true end
function impl:GetReverse() return false end
function impl:GetRotation() return 0 end
-- minimap / model
function impl:GetZoom() return 0 end
function impl:GetZoomLevels() return 5 end
function impl:GetPingPosition() return 0, 0 end
function impl:GetModelFileID() return nil end
function impl:GetFacing() return 0 end
function impl:GetPosition() return 0, 0, 0 end
function impl:GetCameraDistance() return 0 end
function impl:HasCustomCamera() return false end
-- backdrop (1.14: only through BackdropTemplateMixin)
function impl:GetObjectType() return D(self).type end

-- the anchor resolver (layout.rect) keeps what it resolved while no frame moves, resizes, rescales,
-- changes parent or text: GetWidth / GetHeight resolve anchors, and a fresh resolve per call cost the
-- instruction budget of "script ran too long" in the larger profiles (before the method tables below
-- copy the setters)
mock.geometry = 0
for _, name in ipairs({ "SetParent", "SetPoint", "SetAllPoints", "ClearAllPoints", "SetWidth", "SetHeight",
  "SetSize", "SetScale", "SetText", "SetFont", "SetFontObject" }) do
  local f = impl[name]
  if f then impl[name] = function(...) mock.geometry = mock.geometry + 1; return f(...) end end
end

local valueGetters = { -- generic Get*/Is*/Has* methods: a type-correct default
  Is = false, Has = false, Can = false,
}
for t, methods in pairs(methodsOf) do
  local idx = {}
  for m in pairs(methods) do
    if m == "SetText" and (t == "Button" or t == "CheckButton") then idx[m] = ButtonSetText
    elseif impl[m] then idx[m] = impl[m]
    elseif m:match("^Is") or m:match("^Has") or m:match("^Can") then idx[m] = function() return false end
    else idx[m] = stub end
  end
  local mt = { __index = idx }
  mt.__newindex = function(o, k, v)
    if blizzard[o] and type(k) == "string" then
      local isAddon, src = fromAddon()
      if isAddon then
        local tb = debug.traceback("", 2)
        local where = addonFrameOf(tb) or shortSource(src)
        local key = where .. " " .. tostring(o.GetName and o:GetName() or "?") .. "." .. k
        if not mock.taint[key] then mock.taint[key] = { kind = "field", where = where, name = (o.GetName and o:GetName() or "<anon " .. D(o).type .. ">") .. "." .. k } end
      else
        noteBlizzardField(o, k, v)
      end
    end
    rawset(o, k, v)
  end
  typeMT[t] = mt
end
mock.typeMT = typeMT

-- ---------------------------------------------------------------- scripts
function mock.RunScript(o, name, ...)
  local d = D(o)
  if not d then return end
  local fn = d.scripts[name]
  local intr = d.intrinsic and d.intrinsic[name]
  if intr then
    local pre, post, main = intr.precall, intr.postcall, fn
    fn = function(...)
      if pre then pre(...) end
      if main then main(...) end
      if post then post(...) end
    end
  end
  if not fn then return end
  d.running = d.running or {}
  if (d.running[name] or 0) >= 3 then return end  -- mock frames have no real sizes; stop layout recursion
  d.running[name] = (d.running[name] or 0) + 1
  local r = safecall((d.name or d.type) .. ":" .. name, fn, o, ...)
  d.running[name] = d.running[name] - 1
  return r
end

-- ---------------------------------------------------------------- XML
mock.templates, mock.intrinsics = {}, {}
local HANDLER_ARGS = {
  OnEvent = "event, ...", OnClick = "button, down", PreClick = "button, down", PostClick = "button, down",
  OnUpdate = "elapsed", OnEnter = "motion", OnLeave = "motion", OnValueChanged = "value, userInput",
  OnMouseWheel = "delta", OnSizeChanged = "width, height", OnAttributeChanged = "name, value",
  OnKeyDown = "key", OnKeyUp = "key", OnChar = "text", OnTextChanged = "userInput", OnDragStart = "button",
  OnDragStop = "", OnMouseDown = "button", OnMouseUp = "button", OnVerticalScroll = "offset",
  OnHorizontalScroll = "offset", OnScrollRangeChanged = "xrange, yrange", OnTooltipSetItem = "",
  OnHyperlinkClick = "link, text, button", OnHyperlinkEnter = "link, text", OnHyperlinkLeave = "",
  OnDoubleClick = "button", OnEditFocusGained = "", OnEditFocusLost = "", OnEnterPressed = "", OnEscapePressed = "",
  OnTabPressed = "", OnSpacePressed = "", OnCursorChanged = "x, y, w, h", OnTextSet = "", OnFinished = "requested",
  OnLoop = "loopState", OnPlay = "", OnStop = "requested", OnMinMaxChanged = "min, max", OnArrowPressed = "key",
  OnColorSelect = "r, g, b", OnMessageScrollChanged = "", OnTooltipCleared = "", OnTooltipSetUnit = "", OnTooltipSetSpell = "",
  OnReceiveDrag = "", OnHide = "", OnShow = "", OnLoad = "",
}

local function splitList(s)
  local t = {}
  for p in (s or ""):gmatch("[^,%s]+") do t[#t + 1] = p end
  return t
end

local function resolveName(n, parent)
  if not n then return nil end
  if n:find("$parent", 1, true) or n:find("$Parent", 1, true) then
    local pn
    local p = parent
    while p and D(p) do pn = D(p).name; if pn then break end p = D(p).parent end
    n = n:gsub("%$[pP]arent", pn or "")
  end
  return n
end

local function compileHandler(name, body, where)
  local args = HANDLER_ARGS[name] or "..."
  local src = "return function(self" .. (args ~= "" and ", " .. args or "") .. ")\n" .. body .. "\nend"
  local chunk, err = loadstring(src, "=" .. (where or "xml") .. ":" .. name)
  if not chunk then return nil end
  setfenv(chunk, REAL_G)
  return chunk()
end

local onLoadQueue
local function applyNode(o, node, isTemplate)
  local d = D(o)
  if node.inh then
    for _, tn in ipairs(splitList(node.inh)) do mock.ApplyTemplates(o, tn) end
  end
  if node.prot then d.protected = true end
  if node.mix then
    for _, m in ipairs(splitList(node.mix)) do
      local mixin = REAL_G[m]
      if type(mixin) == "table" then for k, v in pairs(mixin) do rawset(o, k, v); noteBlizzardField(o, k, v) end end
    end
  end
  if node.smix then
    for _, m in ipairs(splitList(node.smix)) do
      local mixin = REAL_G[m]
      if type(mixin) == "table" then for k, v in pairs(mixin) do rawset(o, k, v); noteBlizzardField(o, k, v) end end
    end
  end
  if node.kv then
    for _, kv in ipairs(node.kv) do
      local k, v, ty = kv[1], kv[2], kv[3]
      local val = v
      if ty == "number" then val = tonumber(v) elseif ty == "boolean" then val = (v == "true") elseif ty == "global" then val = REAL_G[v] end
      rawset(o, k, val); noteBlizzardField(o, k, val)
    end
  end
  if node.at then
    for _, a in ipairs(node.at) do
      local val = a[2]
      if a[3] == "number" then val = tonumber(val) elseif a[3] == "boolean" then val = (val == "true") end
      d.attrs[a[1]] = val
    end
  end
  mock.geometry = mock.geometry + 1
  if node.w then d.w = node.w end
  if node.h then d.h = node.h end
  -- XML anchors (for the layout check): relativeTo by name ($parent resolved), relativeKey as a
  -- path from this frame ("$parent.Inset"); a frame not made yet stays a name, looked up later
  if node.clip then d.clips = true end
  if node.sap then d.points = { { "TOPLEFT", d.parent, "TOPLEFT", 0, 0 }, { "BOTTOMRIGHT", d.parent, "BOTTOMRIGHT", 0, 0 } } end
  if node.an then
    for _, a in ipairs(node.an) do
      local point, relTo, relKey, relPoint, x, y = a[1], a[2], a[3], a[4], a[5], a[6]
      local rel
      if relKey ~= "" then
        rel = { key = relKey, from = o }
      elseif relTo ~= "" then
        local nm = resolveName(relTo, d.parent or o)
        rel = REAL_G[nm] or nm
      else
        rel = d.parent
      end
      for i, p in ipairs(d.points) do if p[1] == point then table.remove(d.points, i) break end end
      table.insert(d.points, { point, rel, relPoint, x, y })
    end
  end
  if node.hid then d.shown = false end
  if node.id then d.id = tonumber(node.id) or 0 end
  if node.text then
    local txt = REAL_G[node.text]
    d.text = type(txt) == "string" and txt or node.text
  end
  if node.file then d.texture = node.file end
  if node.atlas then d.atlas = node.atlas end
  if node.lay then d.layer = node.lay end
  for _, c in ipairs(node.ch or {}) do mock.Instantiate(c, o) end
  if node.sc then
    for _, s in ipairs(node.sc) do
      local sname, method, func, body, inherit, order = s[1], s[2], s[3], s[4], s[5], s[6]
      -- an intrinsic's handlers always run around the frame's own (default: before it)
      if node.intr and not order then order = "precall" end
      local fn
      if method then fn = function(self, ...) local f = self[method]; if f then return f(self, ...) end end
      elseif func then fn = function(...) local f = REAL_G[func]; if f then return f(...) end end
      elseif body and body ~= "" then fn = compileHandler(sname, body, d.name or node.n) end
      if fn and order and handlersOf[d.type] and handlersOf[d.type][sname] then
        -- intrinsic handlers run before/after whatever script the frame has, SetScript included
        d.intrinsic = d.intrinsic or {}
        d.intrinsic[sname] = d.intrinsic[sname] or {}
        d.intrinsic[sname][order] = fn
      elseif fn and handlersOf[d.type] and handlersOf[d.type][sname] then
        local old = d.scripts[sname]
        if old and inherit == "prepend" then local new = fn; fn = function(...) new(...); return old(...) end
        elseif old and inherit == "append" then local new = fn; fn = function(...) old(...); return new(...) end end
        d.scripts[sname] = fn
      end
    end
  end
end

function mock.ApplyTemplates(o, list)
  for _, tn in ipairs(type(list) == "string" and splitList(list) or list) do
    local t = mock.templates[tn]
    if t then applyNode(o, t, true)
    elseif REAL_G[tn] and D(REAL_G[tn]) and D(REAL_G[tn]).type == "Font" then D(o).fontObject = REAL_G[tn]
    else
      error(("CreateFrame: Couldn't find inherited node \"%s\""):format(tn), 4)
    end
  end
end

local SPECIAL_SLOT = { NormalTexture = 1, PushedTexture = 1, HighlightTexture = 1, DisabledTexture = 1, CheckedTexture = 1,
  DisabledCheckedTexture = 1, ThumbTexture = 1, BarTexture = "StatusBarTexture", ButtonText = "FontString",
  ColorWheelTexture = 1, ColorWheelThumbTexture = 1, ColorValueTexture = 1, ColorValueThumbTexture = 1 }
local REGION = { Texture = 1, FontString = 1, Line = 1, MaskTexture = 1 }

local lowerType = {}
for t in pairs(WidgetAPI) do lowerType[t:lower()] = t end
local function baseType(tag)
  if methodsOf[tag] then return tag end
  if type(tag) == "string" and lowerType[tag:lower()] then return lowerType[tag:lower()] end
  local intr = mock.intrinsics[tag]
  if intr then return baseType(intr.t), intr end
  if tag == "ButtonText" or tag == "FontString" or tag == "HeaderText" then return "FontString" end
  if SPECIAL_SLOT[tag] then return "Texture" end
  return nil
end
mock.baseType = baseType

function mock.Instantiate(node, parent)
  if node.v or node.intr then
    if node.n then mock.templates[node.n] = node end
    if node.intr then mock.intrinsics[node.n] = node end
    return
  end
  local tag = node.sp or node.t
  local otype, intr = baseType(node.t)
  if node.sp and SPECIAL_SLOT[node.sp] then otype = node.sp == "ButtonText" and "FontString" or "Texture" end
  if node.t == "Font" then
    local f = newObject("Font", node.n, nil, true)
    if node.inh then local base = REAL_G[node.inh]; if base and D(base) then D(f).font = D(base).font end end
    return f
  end
  if not otype then return end
  local name = resolveName(node.n, parent)
  -- a frame built from XML is Blizzard's unless an addon's code builds it (CreateFrame with a template)
  -- (a child of an addon's frame belongs to the addon too)
  local o = newObject(otype, name, nil, not fromAddon() and not (parent and not blizzard[parent]))
  local d = D(o)
  if REGION[otype] or node.lay then d.isRegion = true end
  if parent then impl.SetParent(o, parent, true) end
  if intr then applyNode(o, intr, true) end
  if parent then
    -- the client sets the parentKey of every inherited template too (HybridScrollBarTemplate's
    -- "scrollBar" next to an instance's "ScrollBar"); the instance's own key last
    local seen = {}
    local function templateKeys(inh)
      for tn in tostring(inh or ""):gmatch("[^,%s]+") do
        local t = mock.templates[tn]
        if t and not seen[t] then
          seen[t] = true
          templateKeys(t.inh)
          if t.pk then rawset(parent, t.pk, o) end
        end
      end
    end
    templateKeys(node.inh)
    if node.pk then rawset(parent, node.pk, o) end
  end
  if node.pa and parent then local arr = rawget(parent, node.pa) or {}; rawset(parent, node.pa, arr); table.insert(arr, o) end
  if node.sp and parent then
    local slot = SPECIAL_SLOT[node.sp]
    if slot == 1 then D(parent)[node.sp] = o elseif slot then D(parent)[slot] = o end
  end
  if node.scrollchild and parent then D(parent).scrollChild = o end
  local queue = onLoadQueue
  local mine = not queue
  if mine then onLoadQueue = {} end
  local ok, err = pcall(applyNode, o, node, false)
  if not ok then
    -- the queue must not outlive the failed frame, or no later OnLoad would run
    if mine then onLoadQueue = nil end
    error(err, 0)
  end
  if d.scripts.OnLoad or (d.intrinsic and d.intrinsic.OnLoad) then table.insert(onLoadQueue, o) end
  if mine then
    local q = onLoadQueue; onLoadQueue = nil
    for _, f in ipairs(q) do mock.RunScript(f, "OnLoad") end
  end
  return o
end

-- ---------------------------------------------------------------- CreateFrame
function mock.CreateFrame(otype, name, parent, templates, id)
  if type(otype) ~= "string" then error("CreateFrame: Invalid frame type", 2) end
  local base, intr = baseType(otype)
  if not base or base == "FontString" or base == "Texture" or not methodsOf[base] or not methodsOf[base].SetScript or
     not handlersOf[base] or not (WidgetAPI[base] and (base == "Frame" or (function() local function isFrame(t) if t == "Frame" then return true end for _, p in ipairs(WidgetAPI[t] and WidgetAPI[t].inherits or {}) do if isFrame(p) then return true end end end return isFrame(base) end)())) then
    error("CreateFrame: Unknown frame type '" .. tostring(otype) .. "'", 2)
  end
  if base == "WorldFrame" or base == "Minimap" and REAL_G.Minimap then error("CreateFrame: Unable to create frame type " .. otype, 2) end
  if type(parent) == "string" then parent = REAL_G[parent] end
  name = resolveName(name, parent)
  -- Blizzard's own frame unless addon code creates it, or it is built from an addon's template
  -- (a Blizzard ScrollBox making the rows of pfUI's config list)
  local fromAddonTemplate = false
  if templates and mock.addonTemplates then
    for _, tn in ipairs(splitList(templates)) do if mock.addonTemplates[tn] then fromAddonTemplate = true end end
  end
  -- a plain Frame made from a Button template: the game keeps the frame but drops the button's
  -- scripts ("Frame <unnamed>: Unknown script element OnClick")
  if templates and base == "Frame" then
    for _, tn in ipairs(splitList(templates)) do
      local t = mock.templates[tn]
      local tb = t and t.t and baseType(t.t)
      if tb == "Button" or tb == "CheckButton" then
        error(("Frame %s: Unknown script element OnClick (template %s is a %s)"):format(name or "<unnamed>", tn, tb), 2)
      end
    end
  end
  local o = newObject(base, name, nil, not fromAddon() and not fromAddonTemplate)
  if parent then impl.SetParent(o, parent, true) end
  local mine = not onLoadQueue
  if mine then onLoadQueue = {} end
  if intr then applyNode(o, intr, true) end
  if templates then
    local ok, err = pcall(mock.ApplyTemplates, o, templates)
    if not ok then if mine then onLoadQueue = nil end error(err, 2) end
    for _, tn in ipairs(splitList(templates)) do
      if tn:find("^Secure") or tn:find("Secure") then D(o).protected = true end
    end
  end
  if id then D(o).id = id end
  if D(o).scripts.OnLoad or (D(o).intrinsic and D(o).intrinsic.OnLoad) then table.insert(onLoadQueue, o) end
  if mine then
    local q = onLoadQueue; onLoadQueue = nil
    for _, f in ipairs(q) do mock.RunScript(f, "OnLoad") end
  end
  return o
end

-- ---------------------------------------------------------------- events, time
mock.events = {}
mock.eventFrames = setmetatable({}, { __mode = "k" })
function mock.FireEvent(e, ...)
  if not mock.events[e] then error("mock: unknown event " .. e) end
  -- copy: handlers may register frames
  local list = {}
  for f in pairs(mock.eventFrames) do
    local d = D(f)
    if d and (d.events[e] or d.allEvents) then
      local filter = d.unitFilter and d.unitFilter[e]
      if not filter or filter[(...)] then list[#list + 1] = f end
    end
  end
  table.sort(list, function(a, b) return (D(a).serial or 0) < (D(b).serial or 0) end)
  for _, f in ipairs(list) do mock.RunScript(f, "OnEvent", e, ...) end
end
function mock.Tick(n, dt)
  dt = dt or 0.1
  for _ = 1, n or 1 do
    state.time = state.time + dt
    state.frame = state.frame + 1
    -- timers
    local due = {}
    for i = #state.timers, 1, -1 do
      local t = state.timers[i]
      if t.at <= state.time then table.remove(state.timers, i); due[#due + 1] = t end
    end
    for _, t in ipairs(due) do safecall("C_Timer", t.fn, t.handle) end
    local list = {}
    for _, d in pairs(byUD) do
      if (d.scripts.OnUpdate or (d.intrinsic and d.intrinsic.OnUpdate)) and isShownChain(d.obj) then list[#list + 1] = d.obj end
    end
    for _, o in ipairs(list) do mock.RunScript(o, "OnUpdate", dt) end
  end
end

mock.D = D
mock.impl = impl
mock.isShownChain = isShownChain
return mock
