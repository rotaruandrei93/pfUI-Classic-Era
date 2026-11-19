-- pfUI 1.14 compat, part 8: the list widgets. The 1.14.2 client has ScrollBox, but an older
-- revision than the one pfUI is written for:
--   * SetElementInitializer(frameType, template, initializer) instead of (frameType, initializer)
--   * the element factory takes (frameType, template), not (frameType, initializer), and keeps one
--     frame pool per template name, so two row kinds without a template would share a pool
--   * no GridView:SetElementSize, ScrollBox:ReinitializeFrames, ScrollBox:RemoveDataProvider
-- The views pfUI creates are adapted here; Blizzard's own mixins are not touched.

local compat = _G.pfUI_Compat114
if not compat or compat.scroll114 then return end
compat.scroll114 = true
compat.envExtras = compat.envExtras or {}

local type, pcall, ipairs = type, pcall, ipairs
local function note(label) compat.filled[#compat.filled + 1] = label end

-- empty virtual templates (api/ui-widgets.xml) that only serve as distinct pool keys
local POOL_TEMPLATES, POOL_SIZE = { Frame = "pfUIPoolFrame", Button = "pfUIPoolButton" }, 8
local FRAME_TYPES = { Frame = true, Button = true, CheckButton = true, EditBox = true, StatusBar = true,
  Slider = true, ScrollFrame = true }
-- pfUI's row templates whose root is not a Frame (1.14.2 cannot tell a template's type): a row made
-- as a Frame from a Button template loses its OnClick ("Unknown script element OnClick")
local TEMPLATE_TYPES = { pfUIConfigLinkRowTemplate = "Button" }

local function shimTree(frame, depth)
  depth = depth or 1
  if compat.ShimFrame then pcall(compat.ShimFrame, frame) end
  if depth > 4 or not frame.GetChildren then return end
  for _, child in ipairs({ frame:GetChildren() }) do shimTree(child, depth + 1) end
end

local function AdaptView(view)
  if type(view) ~= "table" or view.pfAdapted then return view end
  view.pfAdapted = true

  local native = view.factory
  if type(native) == "function" then
    local slots, count = {}, 0
    view.factory = function(a, b, ...)
      -- old form: (frameType, template)
      if type(b) ~= "function" then
        local frame, new = native(a, b, ...)
        if new and frame then shimTree(frame) end
        return frame, new
      end
      -- new form: (frameType or template, initializer)
      local frameType, template = a, slots[b]
      if not FRAME_TYPES[a] then
        frameType, template = TEMPLATE_TYPES[a] or "Frame", a
      elseif template == nil then
        count = count + 1
        local base = POOL_TEMPLATES[a]
        template = (base and count <= POOL_SIZE) and (base .. count) or ""
        slots[b] = template
      end
      local frame, new = native(frameType, template ~= "" and template or nil)
      if frame then
        if new then
          shimTree(frame)
          if view.pfElementW then frame:SetSize(view.pfElementW, view.pfElementH) end
        end
        b(frame, view.factoryFrameElementData, new)
      end
      return frame, new
    end
  end

  local nativeInit = view.SetElementInitializer
  if nativeInit then
    view.SetElementInitializer = function(self, a, b, c)
      if type(b) == "function" then
        return self:SetElementFactory(function(factory) factory(a, b) end)
      end
      return nativeInit(self, a, b, c)
    end
  end

  -- grid cells: the old grid view takes the cell size from the frames themselves
  if not view.SetElementSize then
    view.SetElementSize = function(self, width, height)
      self.pfElementW, self.pfElementH = width, height
      -- a fixed row height also makes the view virtual: without it the old revision builds
      -- every element at once and refuses lists over 500 entries
      if self.SetElementExtent and height then self:SetElementExtent(height) end
    end
  end
  return view
end
compat.AdaptListView = AdaptView

for _, name in ipairs({ "CreateScrollBoxListLinearView", "CreateScrollBoxListGridView", "CreateScrollBoxLinearView",
  "CreateScrollBoxListTreeListView" }) do
  local native = _G[name]
  if type(native) == "function" then
    compat.envExtras[name] = function(...) return AdaptView(native(...)) end
  end
end

-- methods newer ScrollBox frames have
function compat.AdaptScrollBox(box)
  if type(box) ~= "table" or not box.SetDataProvider then return end
  if not box.ReinitializeFrames then
    box.ReinitializeFrames = function(self)
      local provider = self.GetDataProvider and self:GetDataProvider()
      if provider then self:SetDataProvider(provider, true) end
    end
  end
  if not box.RemoveDataProvider then
    box.RemoveDataProvider = function(self)
      if self.ClearDataProvider then
        self:ClearDataProvider()
      elseif CreateDataProvider then
        self:SetDataProvider(CreateDataProvider({}))
      end
    end
  end
end

compat.filled[#compat.filled + 1] = "ScrollBox list views (old revision adapted)"

-- CreateTreeDataProvider (retail) on 1.14.2's CreateTreeListDataProvider. Its nodes only have
-- ToggleCollapsed; pfUI's config navigation uses SetCollapsed / IsCollapsed. The methods go on
-- pfUI's own provider and nodes, never on a Blizzard table.
if not _G.CreateTreeDataProvider and type(_G.CreateTreeListDataProvider) == "function" then
  local function PatchNode(node)
    if node.pfPatched then return node end
    node.pfPatched = true
    function node:SetCollapsed(collapsed, affectChildren, skipInvalidate)
      self.collapsed = collapsed and true or nil
      if affectChildren then
        for _, child in ipairs(self.nodes or {}) do
          PatchNode(child):SetCollapsed(collapsed, true, true)
        end
      end
      if not skipInvalidate then self:Invalidate() end
    end
    function node:IsCollapsed() return self.collapsed and true or false end
    function node:GetNodes() return self.nodes end
    function node:GetParent() return self.parent end
    local insert = node.Insert
    function node:Insert(data) return PatchNode(insert(self, data)) end
    return node
  end
  compat.envExtras.CreateTreeDataProvider = function()
    local provider = CreateTreeListDataProvider()
    if provider.node then PatchNode(provider.node) end
    function provider:GetRootNode() return self.node end
    -- 1.14.2's tree provider counts the collapsed entries too, while its view shows only the open
    -- ones: the scroll range then reached far below the last shown entry (the config's page list).
    -- pfUI's provider counts what is shown.
    function provider:GetSize()
      local count = 0
      for _ in self:EnumerateUncollapsed() do count = count + 1 end
      return count
    end
    return provider
  end
  compat.PatchTreeNode = PatchNode
  note("CreateTreeDataProvider (on CreateTreeListDataProvider)")
end
