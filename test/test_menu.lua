local fails, passes = 0, 0
local function check(c, m) if c then passes = passes + 1 else fails = fails + 1; print("FAIL: " .. m) end end
local function eq(a, b, m) check(a == b, m .. " (got " .. tostring(a) .. ", want " .. tostring(b) .. ")") end

-- permissive mock widget: any method is a no-op, a few are real
local all = {}
local function entryOf(w) local e = rawget(w, "entry"); return type(e) == "table" and e or nil end
local function widget()
  local w = { sc = {}, hk = {}, shown = true }
  setmetatable(w, { __index = function(t, k)
    return function(self, ...) return self end
  end })
  function w:SetScript(n, f) self.sc[n] = f end
  function w:HookScript(n, f) self.hk[n] = f end
  function w:SetText(t) self.text = t end
  function w:GetText() return self.text end
  function w:GetStringWidth() return 40 end
  function w:GetWidth() return 100 end
  function w:GetEffectiveScale() return 1 end
  function w:GetHeight() return 18 end
  function w:Show() self.shown = true end
  function w:Hide() self.shown = false end
  function w:IsShown() return self.shown end
  function w:CreateTexture() return widget() end
  function w:CreateFontString() return widget() end
  function w:GetObjectType() return "Frame" end
  all[#all + 1] = w
  return w
end
function CreateFrame() return widget() end
UIParent = widget()
function GetCursorPosition() return 10, 10 end
function geterrorhandler() return function(e) print("ERR", e) end end
STANDARD_TEXT_FONT = "x"

pfUI_Compat114 = { filled = {}, probe = function(t) return CreateFrame(t) end, ShimFrame = function() end }
ButtonStateBehaviorMixin = {}
dofile("pfUI/compat/menu114.lua")

local dd = pfUI_Compat114.BuildDropdown("x", UIParent)
local chosen = "b"
local calls = {}
dd:SetupMenu(function(owner, root)
  root:CreateTitle("Pick")
  for _, v in ipairs({ "a", "b", "c" }) do
    root:CreateRadio("Item " .. v, function(d) return chosen == d end, function(d) chosen = d; calls[#calls + 1] = d end, v)
  end
  root:CreateDivider()
  root:CreateButton("Do it", function(d) calls[#calls + 1] = "btn:" .. tostring(d) end, 7)
end)
eq(dd.Text.text, "Item b", "selection text from the selected radio")
chosen = "c"; dd:GenerateMenu(); eq(dd.Text.text, "Item c", "GenerateMenu refreshes the text")

-- open and click: find popup rows by their OnClick handlers
dd:OpenMenu()
eq(dd:IsMenuOpen(), true, "menu open")
local rows = {}
for _, w in ipairs(all) do if w.sc.OnClick and entryOf(w) then rows[#rows + 1] = w end end
check(#rows >= 5, "popup rows built (" .. #rows .. ")")
local function rowFor(text) for _, r in ipairs(rows) do if entryOf(r) and entryOf(r).text == text and r.shown then return r end end end
local ra = rowFor("Item a")
check(ra ~= nil, "row for Item a")
ra.sc.OnClick(ra)
eq(chosen, "a", "radio click calls setSelected(data)")
eq(dd:IsMenuOpen(), false, "menu closes after a pick")
eq(dd.Text.text, "Item a", "text updated after a pick")

dd:OpenMenu()
local rb
for _, w in ipairs(all) do if entryOf(w) and entryOf(w).text == "Do it" and w.shown then rb = w end end
rb.sc.OnClick(rb); eq(calls[#calls], "btn:7", "button click calls fn(data)")

-- submenu drill-down + back
dd:SetupMenu(function(owner, root)
  local sub = root:CreateButton("More", nil, nil)
  sub:CreateButton("Deep", function() calls[#calls + 1] = "deep" end)
end)
dd:OpenMenu()
local more; for _, w in ipairs(all) do if entryOf(w) and entryOf(w).text == "More" and w.shown then more = w end end
more.sc.OnClick(more)
local deep, back
for _, w in ipairs(all) do if entryOf(w) and entryOf(w).text == "Deep" and w.shown then deep = w end; if entryOf(w) and entryOf(w).back and w.shown then back = w end end
check(deep ~= nil, "submenu shows its entries"); check(back ~= nil, "submenu has a back row")
deep.sc.OnClick(deep); eq(calls[#calls], "deep", "submenu button works")

-- disabled
dd:SetEnabled(false); eq(dd:IsEnabled(), false, "SetEnabled(false)"); dd:OpenMenu(); eq(dd:IsMenuOpen(), false, "disabled dropdown does not open")
dd:SetEnabled(true)

-- a generator that errors must not break the widget
dd:SetupMenu(function() error("boom") end)
check(true, "erroring generator survives")

-- context menu
MenuUtil.CreateContextMenu(UIParent, function(o, root) root:CreateButton("Ctx", function() calls[#calls + 1] = "ctx" end) end)
local ctx; for _, w in ipairs(all) do if entryOf(w) and entryOf(w).text == "Ctx" and w.shown then ctx = w end end
check(ctx ~= nil, "context menu row"); ctx.sc.OnClick(ctx); eq(calls[#calls], "ctx", "context menu click")

print(passes .. " passed, " .. fails .. " failed"); os.exit(fails == 0 and 0 or 1)
