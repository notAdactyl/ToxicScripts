-- Object Explorer: a self-contained, permission-safe explorer for authorized
-- Roblox client development and command-bar use. It uses only documented
-- Roblox APIs and ordinary Instances/UI controls.

--============================================================================
-- Config
--============================================================================

local function read(obj, key)
	return pcall(function()
		return obj[key]
	end)
end

local function invoke(obj, name, ...)
	local args = table.pack(...)
	return pcall(function()
		return obj[name](obj, table.unpack(args, 1, args.n))
	end)
end

local Config = {
	RootNames = {
		"Workspace",
		"Players",
		"Lighting",
		"ReplicatedStorage",
		"ReplicatedFirst",
		"StarterGui",
		"StarterPack",
		"ServerStorage",
	},
	RowHeight = 22,
	TreeIndent = 16,
	Overscan = 2,
	ChunkSize = 350,
	FrameBudget = 0.002,
	PropertyChunkSize = 12,
	SearchDelay = 0.25,
	StatusRefreshDelay = 1.5,
	DescendantCountLimit = 10000,
	ApiDumpUrl = "https://raw.githubusercontent.com/MaximumADHD/Roblox-Client-Tracker/roblox/API-Dump.json",
	WindowWidth = 780,
	WindowHeight = 480,
	MinWindowWidth = 430,
	MinWindowHeight = 240,
	TitleHeight = 30,
	StatusHeight = 24,
}

--============================================================================
-- Theme
--============================================================================

local Theme = {
	Background = Color3.fromHex("16181d"),
	Panel = Color3.fromHex("1d2026"),
	Raised = Color3.fromHex("24282f"),
	Border = Color3.fromHex("2e333b"),
	Accent = Color3.fromHex("4f8fe8"),
	Text = Color3.fromHex("e6e8ea"),
	Dim = Color3.fromHex("8b939e"),
	Error = Color3.fromHex("b44d4d"),
}
Theme.Selected = Theme.Panel:Lerp(Theme.Accent, 0.2)
Theme.Hover = Theme.Raised:Lerp(Color3.new(1, 1, 1), 0.06)
Theme.Pressed = Theme.Raised:Lerp(Color3.new(0, 0, 0), 0.16)

local FONT_LABEL = Enum.Font.Gotham
local FONT_VALUE = Enum.Font.RobotoMono

--============================================================================
-- UIHelpers
--============================================================================

local UIHelpers = {}

local function isFiniteNumber(value)
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function roundNumber(value)
	if not isFiniteNumber(value) then
		return 0
	end
	return math.floor(value * 1000 + 0.5) / 1000
end

local function formatNumber(value)
	if not isFiniteNumber(value) then
		return tostring(value)
	end
	local text = string.format("%.4f", roundNumber(value))
	text = text:gsub("0+$", ""):gsub("%.$", "")
	if text == "-0" then
		text = "0"
	end
	return text
end

local function safeFullName(inst)
	local ok, name = invoke(inst, "GetFullName")
	if ok and type(name) == "string" then
		return name
	end
	local okName, shortName = read(inst, "Name")
	if okName and type(shortName) == "string" then
		return shortName
	end
	return "(unavailable)"
end

local function instanceEquals(a, b)
	return a == b
end

local function make(className, props, parent)
	local inst = Instance.new(className)
	for key, value in pairs(props or {}) do
		if key ~= "Parent" then
			inst[key] = value
		end
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end

local function corner(parent, radius)
	return make("UICorner", { CornerRadius = UDim.new(0, radius or 4) }, parent)
end

local function padding(parent, left, right, top, bottom)
	return make("UIPadding", {
		PaddingLeft = UDim.new(0, left or 0),
		PaddingRight = UDim.new(0, right or left or 0),
		PaddingTop = UDim.new(0, top or 0),
		PaddingBottom = UDim.new(0, bottom or top or 0),
	}, parent)
end

local function separator(parent, vertical)
	return make("Frame", {
		BackgroundColor3 = Theme.Border,
		BorderSizePixel = 0,
		Size = vertical and UDim2.new(0, 1, 1, 0) or UDim2.new(1, 0, 0, 1),
	}, parent)
end

local function label(parent, text, size, color, font)
	return make("TextLabel", {
		BackgroundTransparency = 1,
		Text = text or "",
		TextColor3 = color or Theme.Text,
		TextSize = size or 12,
		Font = font or FONT_LABEL,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		RichText = false,
	}, parent)
end

local function button(parent, text)
	local b = make("TextButton", {
		BackgroundColor3 = Theme.Raised,
		BorderSizePixel = 0,
		Text = text or "",
		TextColor3 = Theme.Text,
		TextSize = 12,
		Font = FONT_LABEL,
		AutoButtonColor = false,
		RichText = false,
	}, parent)
	corner(b, 4)
	return b
end

local function textbox(parent, text, mono)
	local box = make("TextBox", {
		BackgroundColor3 = Theme.Background,
		BorderSizePixel = 0,
		Text = text or "",
		TextColor3 = Theme.Text,
		PlaceholderColor3 = Theme.Dim,
		TextSize = 12,
		Font = mono and FONT_VALUE or FONT_LABEL,
		TextXAlignment = Enum.TextXAlignment.Left,
		ClearTextOnFocus = false,
		TextTruncate = Enum.TextTruncate.AtEnd,
		RichText = false,
	}, parent)
	corner(box, 4)
	padding(box, 6, 5, 0, 0)
	return box
end

local function setBoxInvalid(box)
	local old = box.BackgroundColor3
	box.BackgroundColor3 = Theme.Error
	task.delay(0.16, function()
		if box.Parent then
			box.BackgroundColor3 = old
		end
	end)
end

local function connectOne(list, connection)
	if connection then
		table.insert(list, connection)
	end
	return connection
end

local function disconnectAll(list)
	for _, connection in ipairs(list) do
		pcall(function()
			connection:Disconnect()
		end)
	end
	table.clear(list)
end

local function clamp(value, lo, hi)
	if value < lo then
		return lo
	end
	if value > hi then
		return hi
	end
	return value
end

local function pointInGui(gui, x, y)
	local pos = gui.AbsolutePosition
	local size = gui.AbsoluteSize
	return x >= pos.X and y >= pos.Y and x <= pos.X + size.X and y <= pos.Y + size.Y
end

local function bindPointerDrag(handle, inputService, connections, onBegin, onMove)
	local active = nil
	local origin = Vector2.new()
	connectOne(connections, handle.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		if onBegin(input) then
			active = input
			origin = input.Position
		end
	end))
	connectOne(connections, inputService.InputChanged:Connect(function(input)
		if active and (input == active or (active.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseMovement)) then
			onMove(input.Position - origin)
		end
	end))
	connectOne(connections, inputService.InputEnded:Connect(function(input)
		if input == active or (active and active.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseButton1) then
			active = nil
		end
	end))
end

UIHelpers.isFiniteNumber = isFiniteNumber
UIHelpers.formatNumber = formatNumber
UIHelpers.safeFullName = safeFullName
UIHelpers.make = make
UIHelpers.corner = corner
UIHelpers.padding = padding
UIHelpers.separator = separator
UIHelpers.label = label
UIHelpers.button = button
UIHelpers.textbox = textbox
UIHelpers.setBoxInvalid = setBoxInvalid
UIHelpers.connectOne = connectOne
UIHelpers.disconnectAll = disconnectAll
UIHelpers.clamp = clamp
UIHelpers.pointInGui = pointInGui
UIHelpers.bindPointerDrag = bindPointerDrag

--============================================================================
-- TreeModel
--============================================================================

local TreeModel = {}
TreeModel.__index = TreeModel

local function trimText(text)
	return (string.gsub(text or "", "^%s*(.-)%s*$", "%1"))
end

local function connectProtected(list, factory)
	local ok, connection = pcall(factory)
	if ok and connection then
		connectOne(list, connection)
		return connection
	end
	return nil
end

function TreeModel.new(app)
	local self = setmetatable({}, TreeModel)
	self.app = app
	self.roots = {}
	self.rootSet = {}
	self.children = setmetatable({}, { __mode = "k" })
	self.expanded = setmetatable({}, { __mode = "k" })
	self.flat = {}
	self.revision = 0
	self.building = false
	self.buildConnection = nil
	self.connections = {}
	self.structureQueued = false
	self.terminated = false
	self.searchMode = false
	self.searchScanning = false
	self.searchDirty = false
	self.searchQuery = ""
	self.searchRevision = 0
	self.searchConnection = nil
	self.searchStatus = ""
	self.pendingReveal = nil
	self.onFlatCommitted = nil
	self.onSearchStatus = nil
	return self
end

function TreeModel:IsOwnGuiRelated(inst)
	local gui = self.app and self.app.gui
	if not gui or not inst then
		return false
	end
	if inst == gui then
		return true
	end
	if self.app.guiUnderPlayers ~= true then
		return false
	end
	local ok, descendant = pcall(function()
		return inst:IsDescendantOf(gui)
	end)
	return ok and descendant == true
end

function TreeModel:IsExcluded(inst)
	return self:IsOwnGuiRelated(inst)
end

function TreeModel:HasVisibleChildren(inst)
	local ok, first = invoke(inst, "FindFirstChildWhichIsA", "Instance")
	if not ok or first == nil then
		return false
	end
	if not self:IsExcluded(first) then
		return true
	end
	-- Exceptional case only: the explorer may be the first/sole child.
	local okChildren, list = invoke(inst, "GetChildren")
	if not okChildren or type(list) ~= "table" then
		return false
	end
	for _, child in ipairs(list) do
		if not self:IsExcluded(child) then
			return true
		end
	end
	return false
end

function TreeModel:AddRoot(inst)
	if not inst or self.rootSet[inst] then
		return
	end
	self.rootSet[inst] = true
	table.insert(self.roots, inst)
	connectProtected(self.connections, function()
		return inst.DescendantAdded:Connect(function(descendant)
			if not self.terminated then
				self:OnDescendantAdded(descendant)
			end
		end)
	end)
	connectProtected(self.connections, function()
		return inst.DescendantRemoving:Connect(function(descendant)
			if not self.terminated then
				self:OnDescendantRemoving(descendant)
			end
		end)
	end)
end

function TreeModel:GetSnapshot(inst)
	local cached = self.children[inst]
	if cached then
		return cached
	end
	local ok, list = invoke(inst, "GetChildren")
	if not ok or type(list) ~= "table" then
		list = {}
	end
	-- Retain the snapshot as returned; own-interface entries are filtered while
	-- traversing, avoiding a second large copy for broad roots.
	self.children[inst] = list
	return list
end

function TreeModel:OnDescendantAdded(descendant)
	if self:IsExcluded(descendant) then
		return
	end
	local ok, parent = read(descendant, "Parent")
	local affectsLoaded = false
	if ok and parent and self.children[parent] then
		self.children[parent] = nil
		affectsLoaded = true
	end
	if self.app.treeView then
		self.app.treeView:NoteStructural(parent, descendant)
	end
	if affectsLoaded or self.searchMode then
		self:QueueStructuralInvalidation()
	end
end

function TreeModel:OnDescendantRemoving(descendant)
	if self:IsExcluded(descendant) then
		return
	end
	local ok, parent = read(descendant, "Parent")
	local affectsLoaded = false
	if ok and parent and self.children[parent] then
		self.children[parent] = nil
		affectsLoaded = true
	end
	if self.children[descendant] then
		self.children[descendant] = nil
		affectsLoaded = true
	end
	if self.app.treeView then
		self.app.treeView:NoteStructural(parent, descendant)
	end
	if affectsLoaded or self.searchMode then
		self:QueueStructuralInvalidation()
	end
end

function TreeModel:QueueStructuralInvalidation()
	if self.structureQueued or self.terminated then
		return
	end
	self.structureQueued = true
	task.defer(function()
		if self.terminated then
			return
		end
		self.structureQueued = false
		if self.searchMode then
			if self.searchScanning then
				self.searchDirty = true
			else
				self:StartSearch(self.searchQuery, true)
			end
		else
			self:ScheduleRebuild()
		end
	end)
end

function TreeModel:Toggle(inst)
	if self.searchMode then
		if self.app and self.app.ClearSearch then
			self.app:ClearSearch()
		end
		self:Reveal(inst)
		return
	end
	if self.expanded[inst] then
		self.expanded[inst] = nil
	else
		self.expanded[inst] = true
	end
	self:ScheduleRebuild()
end

function TreeModel:Reload(inst)
	self.children[inst] = nil
	if self.searchMode then
		if self.searchScanning then
			self.searchDirty = true
		else
			self:StartSearch(self.searchQuery, true)
		end
	else
		self:ScheduleRebuild()
	end
end

function TreeModel:ScheduleRebuild()
	if self.terminated then
		return
	end
	self.revision += 1
	local revision = self.revision
	if self.buildConnection then
		self:StopBuildConnection()
	end
	local runService = self.app.services.RunService
	local stack = { { items = self.roots, nextIndex = 1, depth = 0 } }
	local newFlat = {}
	self.building = true
	self.buildConnection = runService.Heartbeat:Connect(function()
		if self.terminated or revision ~= self.revision or self.searchMode then
			self:StopBuildConnection()
			return
		end
		local started = os.clock()
		local processed = 0
		while #stack > 0 and processed < Config.ChunkSize and os.clock() - started < Config.FrameBudget do
			local top = stack[#stack]
			local inst = top.items[top.nextIndex]
			if not inst then
				stack[#stack] = nil
			else
				top.nextIndex += 1
				processed += 1
				if not self:IsExcluded(inst) then
					local okName = read(inst, "Name")
					if okName == true then
						newFlat[#newFlat + 1] = { inst = inst, depth = top.depth }
						if self.expanded[inst] then
							stack[#stack + 1] = { items = self:GetSnapshot(inst), nextIndex = 1, depth = top.depth + 1 }
						end
					end
				end
			end
		end
		if #stack == 0 then
			self.flat = newFlat
			self.building = false
			self:StopBuildConnection()
			if self.onFlatCommitted then
				self.onFlatCommitted(self.flat)
			end
		end
	end)
end

function TreeModel:StopBuildConnection()
	if self.buildConnection then
		pcall(function()
			self.buildConnection:Disconnect()
		end)
		self.buildConnection = nil
	end
	self.building = false
end

function TreeModel:Matches(inst, query, classQuery)
	if classQuery ~= nil then
		if classQuery == "" then
			return false
		end
		local okClass, className = read(inst, "ClassName")
		return okClass and type(className) == "string" and string.lower(className) == classQuery
	end
	local okName, name = read(inst, "Name")
	return okName and type(name) == "string" and string.find(string.lower(name), query, 1, true) ~= nil
end

function TreeModel:StartSearch(query)
	if self.terminated then
		return
	end
	local rawQuery = trimText(query or "")
	self.searchQuery = rawQuery
	self.searchRevision += 1
	local revision = self.searchRevision
	if rawQuery == "" then
		self:CancelSearch()
		return
	end
	self:StopSearchConnection()
	self.searchMode = true
	self.searchScanning = true
	self.searchDirty = false
	self.searchStatus = "Searching..."
	if self.onSearchStatus then
		self.onSearchStatus(self.searchStatus)
	end
	local runService = self.app.services.RunService
	local rootIndex = 1
	local rootPending = true
	local stack = {}
	local results = {}
	local lowerQuery = string.lower(rawQuery)
	local classQuery = nil
	local classPrefix = string.match(lowerQuery, "^class:(.*)$")
	if classPrefix ~= nil then
		classQuery = trimText(classPrefix)
	end
	local function pushChildren(inst)
		local ok, children = invoke(inst, "GetChildren")
		if ok and type(children) == "table" and #children > 0 then
			stack[#stack + 1] = { items = children, nextIndex = 1 }
		end
	end
	self.searchConnection = runService.Heartbeat:Connect(function()
		if self.terminated or revision ~= self.searchRevision or not self.searchMode then
			self:StopSearchConnection()
			return
		end
		local started = os.clock()
		local processed = 0
		while rootIndex <= #self.roots and processed < Config.ChunkSize and os.clock() - started < Config.FrameBudget do
			local root = self.roots[rootIndex]
			if rootPending then
				if not self:IsExcluded(root) then
					if self:Matches(root, lowerQuery, classQuery) then
						results[#results + 1] = { inst = root, depth = 0 }
					end
					pushChildren(root)
				end
				rootPending = false
				processed += 1
			end
			while #stack > 0 and processed < Config.ChunkSize and os.clock() - started < Config.FrameBudget do
				local top = stack[#stack]
				local inst = top.items[top.nextIndex]
				if not inst then
					stack[#stack] = nil
				else
					top.nextIndex += 1
					processed += 1
					if not self:IsExcluded(inst) then
						if self:Matches(inst, lowerQuery, classQuery) then
							results[#results + 1] = { inst = inst, depth = 0 }
						end
						pushChildren(inst)
					end
				end
			end
			if not rootPending and #stack == 0 then
				rootIndex += 1
				rootPending = true
			end
		end
		if rootIndex > #self.roots then
			self.searchScanning = false
			self.flat = results
			self.searchStatus = tostring(#results) .. " result" .. (#results == 1 and "" or "s")
			self:StopSearchConnection()
			if self.onFlatCommitted then
				self.onFlatCommitted(self.flat)
			end
			if self.onSearchStatus then
				self.onSearchStatus(self.searchStatus)
			end
			if self.searchDirty and not self.terminated then
				self.searchDirty = false
				task.defer(function()
					if not self.terminated and self.searchMode and revision == self.searchRevision then
						self:StartSearch(self.searchQuery, true)
					end
				end)
			end
		end
	end)
end

function TreeModel:StopSearchConnection()
	if self.searchConnection then
		pcall(function()
			self.searchConnection:Disconnect()
		end)
		self.searchConnection = nil
	end
	self.searchScanning = false
end

function TreeModel:CancelSearch()
	self.searchRevision += 1
	self.searchMode = false
	self.searchQuery = ""
	self.searchDirty = false
	self.searchStatus = ""
	self:StopSearchConnection()
	self:ScheduleRebuild()
end

function TreeModel:FindRootAncestor(inst)
	local current = inst
	local guard = 0
	while current and guard < 256 do
		if self.rootSet[current] then
			return current
		end
		local ok, parent = read(current, "Parent")
		if not ok then
			return nil
		end
		current = parent
		guard += 1
	end
	return nil
end

function TreeModel:Reveal(inst)
	local root = self:FindRootAncestor(inst)
	if not root then
		if self.app and self.app.SetTransientStatus then
			self.app:SetTransientStatus("Object is outside the browsable roots")
		end
		return false
	end
	if self.searchMode and self.app and self.app.ClearSearch then
		self.app:ClearSearch()
	end
	local current = inst
	local guard = 0
	while current and current ~= root and guard < 256 do
		local ok, parent = read(current, "Parent")
		if not ok or not parent then
			break
		end
		self.expanded[parent] = true
		current = parent
		guard += 1
	end
	self.expanded[root] = true
	self.pendingReveal = inst
	self:ScheduleRebuild()
	return true
end

function TreeModel:Destroy()
	self.terminated = true
	self.revision += 1
	self.searchRevision += 1
	self:StopBuildConnection()
	self:StopSearchConnection()
	disconnectAll(self.connections)
end

--============================================================================
-- TreeView
--============================================================================

local TreeView = {}
TreeView.__index = TreeView

local BADGE_EXACT = {
	Workspace = { "Sv", Color3.fromHex("6f7f92") }, Players = { "Sv", Color3.fromHex("6f7f92") },
	Lighting = { "Sv", Color3.fromHex("6f7f92") }, ReplicatedStorage = { "Sv", Color3.fromHex("6f7f92") },
	ReplicatedFirst = { "Sv", Color3.fromHex("6f7f92") }, StarterGui = { "Sv", Color3.fromHex("6f7f92") },
	StarterPack = { "Sv", Color3.fromHex("6f7f92") }, ServerStorage = { "Sv", Color3.fromHex("6f7f92") },
	Folder = { "Fo", Color3.fromHex("7f7862") },
	Part = { "Pa", Color3.fromHex("657f95") }, MeshPart = { "Pa", Color3.fromHex("657f95") },
	Model = { "Mo", Color3.fromHex("748a67") },
	Script = { "Sc", Color3.fromHex("806b8f") }, LocalScript = { "Sc", Color3.fromHex("806b8f") }, ModuleScript = { "Sc", Color3.fromHex("806b8f") },
	BoolValue = { "Va", Color3.fromHex("8a765f") }, IntValue = { "Va", Color3.fromHex("8a765f") }, NumberValue = { "Va", Color3.fromHex("8a765f") },
	StringValue = { "Va", Color3.fromHex("8a765f") }, ObjectValue = { "Va", Color3.fromHex("8a765f") },
	Frame = { "Gu", Color3.fromHex("5f7f87") }, ScreenGui = { "Gu", Color3.fromHex("5f7f87") }, TextLabel = { "Gu", Color3.fromHex("5f7f87") },
	ImageLabel = { "Gu", Color3.fromHex("5f7f87") }, TextButton = { "Gu", Color3.fromHex("5f7f87") }, ImageButton = { "Gu", Color3.fromHex("5f7f87") },
	Texture = { "Tx", Color3.fromHex("867482") }, Decal = { "Tx", Color3.fromHex("867482") },
	Sound = { "So", Color3.fromHex("6f8a7c") },
	PointLight = { "Li", Color3.fromHex("8d835e") }, SpotLight = { "Li", Color3.fromHex("8d835e") }, SurfaceLight = { "Li", Color3.fromHex("8d835e") },
	WeldConstraint = { "Co", Color3.fromHex("777f72") }, VectorForce = { "Co", Color3.fromHex("777f72") },
}

local BADGE_FAMILIES = {
	{ "BasePart", "Pa", Color3.fromHex("657f95") },
	{ "Model", "Mo", Color3.fromHex("748a67") },
	{ "LuaSourceContainer", "Sc", Color3.fromHex("806b8f") },
	{ "ValueBase", "Va", Color3.fromHex("8a765f") },
	{ "GuiObject", "Gu", Color3.fromHex("5f7f87") },
	{ "Texture", "Tx", Color3.fromHex("867482") },
	{ "Decal", "Tx", Color3.fromHex("867482") },
	{ "Sound", "So", Color3.fromHex("6f8a7c") },
	{ "Light", "Li", Color3.fromHex("8d835e") },
	{ "Constraint", "Co", Color3.fromHex("777f72") },
	{ "Folder", "Fo", Color3.fromHex("7f7862") },
}

function TreeView.new(app, parent)
	local self = setmetatable({}, TreeView)
	self.app = app
	self.model = app.treeModel
	self.rows = {}
	self.rowConnections = setmetatable({}, { __mode = "k" })
	self.visibleBinds = {}
	self.selected = nil
	self.connections = {}
	self.badgeCache = {}
	self.lastPaintKey = nil
	self.structuralPaintQueued = false

	self.scroll = make("ScrollingFrame", {
		Name = "TreeScroll",
		BackgroundColor3 = Theme.Panel,
		BorderSizePixel = 0,
		ScrollBarThickness = 5,
		ScrollBarImageColor3 = Theme.Border,
		CanvasSize = UDim2.new(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.None,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ElasticBehavior = Enum.ElasticBehavior.Never,
		Size = UDim2.new(1, 0, 1, 0),
	}, parent)

	connectOne(self.connections, self.scroll:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		self:Paint(false)
	end))
	connectOne(self.connections, self.scroll:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		self:EnsurePool()
		self:Paint(true)
	end))

	self.model.onFlatCommitted = function(flat)
		self:OnFlatCommitted(flat)
	end

	return self
end

function TreeView:BadgeFor(inst)
	local okClass, className = read(inst, "ClassName")
	if not okClass or type(className) ~= "string" then
		return "Ob", Theme.Border
	end
	local cached = self.badgeCache[className]
	if cached then
		return cached[1], cached[2]
	end
	local exact = BADGE_EXACT[className]
	if exact then
		self.badgeCache[className] = exact
		return exact[1], exact[2]
	end
	for _, family in ipairs(BADGE_FAMILIES) do
		local okIsA, matches = invoke(inst, "IsA", family[1])
		if okIsA and matches == true then
			local resolved = { family[2], family[3] }
			self.badgeCache[className] = resolved
			return resolved[1], resolved[2]
		end
	end
	local okParent, parent = read(inst, "Parent")
	if okParent and parent == game then
		local serviceBadge = { "Sv", Color3.fromHex("6f7f92") }
		self.badgeCache[className] = serviceBadge
		return serviceBadge[1], serviceBadge[2]
	end
	local fallback = { "Ob", Theme.Border }
	self.badgeCache[className] = fallback
	return fallback[1], fallback[2]
end

function TreeView:CreateRow()
	local frame = make("Frame", {
		Name = "TreeRow",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, Config.RowHeight),
		Visible = false,
	}, self.scroll)

	local hit = make("TextButton", {
		Name = "Hit",
		BackgroundTransparency = 1,
		Text = "",
		Size = UDim2.new(1, 0, 1, 0),
		ZIndex = 2,
		AutoButtonColor = false,
	}, frame)

	local arrow = make("TextButton", {
		Name = "Arrow",
		BackgroundTransparency = 1,
		Text = "",
		TextColor3 = Theme.Dim,
		TextSize = 11,
		Font = FONT_LABEL,
		Size = UDim2.new(0, 16, 1, 0),
		Position = UDim2.new(0, 1, 0, 0),
		ZIndex = 3,
		AutoButtonColor = false,
		RichText = false,
	}, hit)

	local classBadge = label(hit, "", 9, Theme.Text, FONT_VALUE)
	classBadge.Name = "ClassBadge"
	classBadge.Position = UDim2.new(0, 19, 0, 3)
	classBadge.Size = UDim2.new(0, 22, 0, 15)
	classBadge.TextXAlignment = Enum.TextXAlignment.Center
	classBadge.BackgroundTransparency = 0
	corner(classBadge, 4)

	local nameLabel = label(hit, "", 12, Theme.Text, FONT_LABEL)
	nameLabel.Name = "NameLabel"
	nameLabel.Position = UDim2.new(0, 46, 0, 0)
	nameLabel.Size = UDim2.new(1, -50, 1, 0)

	local row = {
		frame = frame,
		node = nil,
		flatIndex = 0,
		lastClick = -math.huge,
		arrow = arrow,
		nameLabel = nameLabel,
		classBadge = classBadge,
		hit = hit,
	}

	arrow.Activated:Connect(function()
		if row.node then
			self.model:Toggle(row.node)
		end
	end)

	hit.Activated:Connect(function()
		if not row.node then
			return
		end
		local now = os.clock()
		local doubleClick = now - row.lastClick < 0.38
		row.lastClick = now
		self.app:Select(row.node)
		if doubleClick and (self.model.searchMode or self.model:HasVisibleChildren(row.node)) then
			self.model:Toggle(row.node)
		end
	end)

	hit.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton2 and row.node then
			self.app:Select(row.node)
			self.app.contextMenu:Open(row.node, Vector2.new(input.Position.X, input.Position.Y), input)
		elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
			frame.BackgroundColor3 = Theme.Pressed
			frame.BackgroundTransparency = 0
		end
	end)
	hit.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			self:UpdateRowVisual(row)
		end
	end)
	hit.MouseEnter:Connect(function()
		if row.node and row.node ~= self.selected then
			frame.BackgroundColor3 = Theme.Hover
			frame.BackgroundTransparency = 0
		end
	end)
	hit.MouseLeave:Connect(function()
		self:UpdateRowVisual(row)
	end)

	return row
end

function TreeView:EnsurePool()
	local needed = math.ceil(self.scroll.AbsoluteSize.Y / Config.RowHeight) + Config.Overscan
	needed = math.max(needed, 2)
	while #self.rows < needed do
		table.insert(self.rows, self:CreateRow())
	end
end

function TreeView:DisconnectRowWatcher(row)
	local watcher = self.rowConnections[row]
	if watcher then
		pcall(function()
			watcher:Disconnect()
		end)
		self.rowConnections[row] = nil
	end
end

function TreeView:SetBind(inst, delta)
	if not inst then
		return
	end
	local nextValue = (self.visibleBinds[inst] or 0) + delta
	if nextValue <= 0 then
		self.visibleBinds[inst] = nil
	else
		self.visibleBinds[inst] = nextValue
	end
end

function TreeView:IsBound(inst)
	return inst ~= nil and self.visibleBinds[inst] ~= nil
end

function TreeView:BindRow(row, flatIndex, item)
	if row.node ~= item.inst then
		self:DisconnectRowWatcher(row)
		self:SetBind(row.node, -1)
		row.node = item.inst
		row.lastClick = -math.huge
		self:SetBind(row.node, 1)
		local ok, signal = pcall(function()
			return item.inst:GetPropertyChangedSignal("Name")
		end)
		if ok and signal then
			self.rowConnections[row] = signal:Connect(function()
				if row.node == item.inst then
					self:SetRowText(row, item.inst)
					if self.model.searchMode and not self.model.searchScanning then
						self.model:StartSearch(self.model.searchQuery, true)
					elseif self.model.searchMode then
						self.model.searchDirty = true
					end
				end
			end)
		end
	end
	row.flatIndex = flatIndex
	local indent = math.min(item.depth * Config.TreeIndent, math.max(0, self.scroll.AbsoluteSize.X - 80))
	row.frame.Visible = true
	row.frame.Position = UDim2.new(0, indent, 0, (flatIndex - 1) * Config.RowHeight)
	row.frame.Size = UDim2.new(1, -indent, 0, Config.RowHeight)
	self:SetRowText(row, item.inst)
	local expandable = self.model:HasVisibleChildren(item.inst)
	row.arrow.Visible = expandable
	if expandable then
		row.arrow.Text = self.model.expanded[item.inst] and "v" or ">"
	end
	self:UpdateRowVisual(row)
end

function TreeView:SetRowText(row, inst)
	local okName, name = read(inst, "Name")
	row.nameLabel.Text = (okName and type(name) == "string") and name or "(unavailable)"
	local badgeText, badgeColor = self:BadgeFor(inst)
	row.classBadge.Text = badgeText
	row.classBadge.BackgroundColor3 = Theme.Raised:Lerp(badgeColor, 0.45)
	row.classBadge.TextColor3 = Theme.Text:Lerp(badgeColor, 0.15)
end

function TreeView:UpdateRowVisual(row)
	if not row.node then
		row.frame.BackgroundTransparency = 1
	elseif row.node == self.selected then
		row.frame.BackgroundColor3 = Theme.Selected
		row.frame.BackgroundTransparency = 0
	else
		row.frame.BackgroundTransparency = 1
	end
end

function TreeView:UnbindRow(row)
	self:DisconnectRowWatcher(row)
	self:SetBind(row.node, -1)
	row.node = nil
	row.lastClick = -math.huge
	row.frame.Visible = false
	row.frame.BackgroundTransparency = 1
end

function TreeView:Paint(force)
	self:EnsurePool()
	local flat = self.model.flat
	local scrollY = self.scroll.CanvasPosition.Y
	local first = math.max(1, math.floor(scrollY / Config.RowHeight) + 1)
	local visibleCount = math.ceil(self.scroll.AbsoluteSize.Y / Config.RowHeight) + Config.Overscan
	local paintKey = tostring(first) .. ":" .. tostring(visibleCount) .. ":" .. tostring(#flat)
	if not force and paintKey == self.lastPaintKey then
		return
	end
	self.lastPaintKey = paintKey
	for poolIndex, row in ipairs(self.rows) do
		local flatIndex = first + poolIndex - 1
		local item = flat[flatIndex]
		if item and poolIndex <= visibleCount then
			self:BindRow(row, flatIndex, item)
		else
			self:UnbindRow(row)
		end
	end
end

function TreeView:NoteStructural(parent, descendant)
	if not self:IsBound(parent) and not self:IsBound(descendant) then
		return
	end
	if self.structuralPaintQueued then
		return
	end
	self.structuralPaintQueued = true
	task.defer(function()
		self.structuralPaintQueued = false
		if not self.app.terminated then
			self.lastPaintKey = nil
			self:Paint(true)
		end
	end)
end

function TreeView:OnFlatCommitted(flat)
	self.scroll.CanvasSize = UDim2.new(0, 0, 0, math.max(0, #flat * Config.RowHeight))
	self.lastPaintKey = nil
	self:Paint(true)
	local reveal = self.model.pendingReveal
	if reveal then
		self.model.pendingReveal = nil
		if self:ScrollToInstance(reveal) then
			self.app:Select(reveal)
		else
			self.app:SetTransientStatus("Object is not present in the current tree")
		end
	end
end

function TreeView:ScrollToInstance(inst)
	for index, item in ipairs(self.model.flat) do
		if item.inst == inst then
			local targetY = math.max(0, (index - 3) * Config.RowHeight)
			local maxY = math.max(0, self.scroll.CanvasSize.Y.Offset - self.scroll.AbsoluteSize.Y)
			self.scroll.CanvasPosition = Vector2.new(0, math.min(targetY, maxY))
			self:Paint(true)
			return true
		end
	end
	return false
end

function TreeView:SetSelected(inst)
	self.selected = inst
	for _, row in ipairs(self.rows) do
		self:UpdateRowVisual(row)
	end
end

function TreeView:Destroy()
	for _, row in ipairs(self.rows) do
		self:DisconnectRowWatcher(row)
	end
	disconnectAll(self.connections)
end

--============================================================================
-- Properties
--============================================================================

local function Prop(name, typeName, category, readOnly, gated)
	return { kind = "Property", name = name, type = typeName, category = category or "Data", readonly = readOnly == true, gated = gated == true }
end
local function Meth(name, category)
	return { kind = "Function", name = name, category = category or "Methods", readonly = true }
end
local function Evt(name, category)
	return { kind = "Event", name = name, category = category or "Events", readonly = true }
end

local FALLBACK_GROUPS = {
	Instance = {
		Prop("Name", "string", "Data"), Prop("ClassName", "string", "Data", true),
		Prop("Parent", "Instance", "Data", true), Prop("Archivable", "bool", "Data"),
		Meth("GetChildren"), Meth("GetDescendants"), Meth("FindFirstChild"), Meth("FindFirstChildWhichIsA"),
		Meth("WaitForChild"), Meth("IsA"), Meth("GetFullName"), Meth("GetAttribute"), Meth("GetAttributes"),
		Meth("SetAttribute"), Meth("Clone"), Meth("Destroy"),
		Evt("Changed"), Evt("ChildAdded"), Evt("ChildRemoved"), Evt("DescendantAdded"), Evt("DescendantRemoving"),
		Evt("AncestryChanged"), Evt("Destroying"), Evt("AttributeChanged"),
	},
	PVInstance = {
		Prop("Origin", "CFrame", "Transform", true),
		Meth("GetPivot"), Meth("PivotTo"),
	},
	BasePart = {
		Prop("Position", "Vector3", "Transform"), Prop("Rotation", "Vector3", "Transform"), Prop("Orientation", "Vector3", "Transform"), Prop("PivotOffset", "CFrame", "Transform"),
		Prop("CFrame", "CFrame", "Transform"), Prop("Size", "Vector3", "Appearance"), Prop("Color", "Color3", "Appearance"),
		Prop("Material", "EnumItem", "Appearance"), Prop("Transparency", "number", "Appearance"), Prop("Reflectance", "number", "Appearance"),
		Prop("Anchored", "bool", "Behavior"), Prop("CanCollide", "bool", "Behavior"), Prop("CanTouch", "bool", "Behavior"),
		Prop("CanQuery", "bool", "Behavior"), Prop("Massless", "bool", "Physics"), Prop("CastShadow", "bool", "Appearance"),
		Prop("Locked", "bool", "Behavior"),
		Prop("AssemblyLinearVelocity", "Vector3", "Physics"),
		Prop("AssemblyAngularVelocity", "Vector3", "Physics"), Prop("BrickColor", "BrickColor", "Appearance"),
		Evt("Touched"), Evt("TouchEnded"), Meth("ApplyImpulse"), Meth("GetMass"),
	},
	Part = { Prop("Shape", "EnumItem", "Appearance") },
	MeshPart = { Prop("MeshId", "string", "Appearance"), Prop("TextureID", "string", "Appearance"), Prop("RenderFidelity", "EnumItem", "Appearance") },
	Model = { Prop("PrimaryPart", "Instance", "Data"), Prop("WorldPivot", "CFrame", "Transform", true), Meth("ScaleTo"), Meth("MoveTo") },
	Workspace = {
		Prop("CurrentCamera", "Instance", "Data"), Prop("Gravity", "number", "Behavior"), Prop("StreamingEnabled", "bool", "Behavior"),
		Prop("DistributedGravity", "Vector3", "Physics"), Prop("FallenPartsDestroyHeight", "number", "Behavior"),
	},
	Players = { Prop("LocalPlayer", "Instance", "Data", true), Prop("MaxPlayers", "number", "Data", true), Meth("GetPlayers") },
	Player = {
		Prop("UserId", "number", "Data", true), Prop("DisplayName", "string", "Data", true), Prop("Character", "Instance", "Data"),
		Prop("Team", "Instance", "Data"), Prop("TeamColor", "BrickColor", "Data"), Prop("Neutral", "bool", "Data"),
		Prop("AutoJumpEnabled", "bool", "Behavior"), Prop("CameraMode", "EnumItem", "Behavior"),
	},
	Lighting = {
		Prop("Ambient", "Color3", "Appearance"), Prop("OutdoorAmbient", "Color3", "Appearance"), Prop("Brightness", "number", "Appearance"),
		Prop("ClockTime", "number", "Data"), Prop("TimeOfDay", "string", "Data"), Prop("FogColor", "Color3", "Atmosphere"),
		Prop("FogEnd", "number", "Atmosphere"), Prop("FogStart", "number", "Atmosphere"), Prop("GlobalShadows", "bool", "Appearance"),
		Prop("EnvironmentDiffuseScale", "number", "Appearance"), Prop("EnvironmentSpecularScale", "number", "Appearance"),
	},
	Humanoid = {
		Prop("Health", "number", "Data"), Prop("MaxHealth", "number", "Data"), Prop("WalkSpeed", "number", "Behavior"),
		Prop("JumpPower", "number", "Behavior"), Prop("JumpHeight", "number", "Behavior"), Prop("HipHeight", "number", "Behavior"),
		Prop("AutoRotate", "bool", "Behavior"), Prop("RigType", "EnumItem", "Data", true), Prop("Sit", "bool", "Behavior"),
		Evt("Died"), Evt("HealthChanged"), Evt("Running"), Evt("Jumping"),
	},
	LuaSourceContainer = { Prop("Source", "string", "Data", true, true) },
	BaseScript = { Prop("Enabled", "bool", "Behavior"), Prop("RunContext", "EnumItem", "Behavior") },
	Script = { Prop("Source", "string", "Data", true, true) },
	LocalScript = { Prop("Source", "string", "Data", true, true) },
	ModuleScript = { Prop("Source", "string", "Data", true, true) },
	ValueBase = { Prop("Value", "any", "Data"), Evt("Changed") },
	BoolValue = { Prop("Value", "bool", "Data") },
	IntValue = { Prop("Value", "number", "Data") },
	NumberValue = { Prop("Value", "number", "Data") },
	DoubleConstrainedValue = { Prop("Value", "number", "Data") },
	IntConstrainedValue = { Prop("Value", "number", "Data") },
	StringValue = { Prop("Value", "string", "Data") },
	ObjectValue = { Prop("Value", "Instance", "Data") },
	Vector3Value = { Prop("Value", "Vector3", "Data") },
	CFrameValue = { Prop("Value", "CFrame", "Data") },
	Color3Value = { Prop("Value", "Color3", "Data") },
	BrickColorValue = { Prop("Value", "BrickColor", "Data") },
	RayValue = { Prop("Value", "Ray", "Data") },
	LayerCollector = { Prop("Enabled", "bool", "Behavior"), Prop("ResetOnSpawn", "bool", "Behavior"), Prop("DisplayOrder", "number", "Behavior"), Prop("ZIndexBehavior", "EnumItem", "Behavior") },
	ScreenGui = { Prop("IgnoreGuiInset", "bool", "Behavior"), Prop("ScreenInsets", "EnumItem", "Behavior"), Prop("ClipToDeviceSafeArea", "bool", "Behavior") },
	GuiObject = {
		Prop("Visible", "bool", "Appearance"), Prop("Position", "UDim2", "Layout"), Prop("Size", "UDim2", "Layout"),
		Prop("AnchorPoint", "Vector2", "Layout"), Prop("Rotation", "number", "Appearance"), Prop("BackgroundColor3", "Color3", "Appearance"),
		Prop("BackgroundTransparency", "number", "Appearance"), Prop("BorderSizePixel", "number", "Appearance"),
		Prop("BorderColor3", "Color3", "Appearance"), Prop("ZIndex", "number", "Layout"), Prop("LayoutOrder", "number", "Layout"),
		Prop("ClipsDescendants", "bool", "Behavior"), Prop("Active", "bool", "Behavior"), Prop("Selectable", "bool", "Behavior"),
		Prop("SizeConstraint", "EnumItem", "Layout"), Prop("AutomaticSize", "EnumItem", "Layout"),
		Evt("InputBegan"), Evt("InputEnded"), Evt("Activated"), Evt("MouseEnter"), Evt("MouseLeave"),
	},
	Frame = {},
	ScrollingFrame = {
		Prop("CanvasSize", "UDim2", "Layout"), Prop("CanvasPosition", "Vector2", "Data"), Prop("AutomaticCanvasSize", "EnumItem", "Layout"),
		Prop("ScrollBarThickness", "number", "Appearance"), Prop("ScrollBarImageColor3", "Color3", "Appearance"),
		Prop("ScrollingDirection", "EnumItem", "Behavior"), Prop("ElasticBehavior", "EnumItem", "Behavior"),
	},
	CanvasGroup = { Prop("GroupTransparency", "number", "Appearance"), Prop("GroupColor3", "Color3", "Appearance") },
	ViewportFrame = { Prop("CurrentCamera", "Instance", "Data"), Prop("ImageColor3", "Color3", "Appearance"), Prop("ImageTransparency", "number", "Appearance") },
	VideoFrame = { Prop("Video", "string", "Data"), Prop("Playing", "bool", "Behavior"), Prop("Looped", "bool", "Behavior"), Prop("Volume", "number", "Behavior") },
	TextLabel = {
		Prop("Text", "string", "Text"), Prop("TextColor3", "Color3", "Text"), Prop("TextSize", "number", "Text"),
		Prop("Font", "EnumItem", "Text"), Prop("FontFace", "Font", "Text", true), Prop("TextTransparency", "number", "Text"),
		Prop("TextScaled", "bool", "Text"), Prop("TextWrapped", "bool", "Text"), Prop("RichText", "bool", "Text"),
		Prop("TextXAlignment", "EnumItem", "Text"), Prop("TextYAlignment", "EnumItem", "Text"), Prop("TextTruncate", "EnumItem", "Text"),
	},
	TextButton = {
		Prop("Text", "string", "Text"), Prop("TextColor3", "Color3", "Text"), Prop("TextSize", "number", "Text"),
		Prop("Font", "EnumItem", "Text"), Prop("TextScaled", "bool", "Text"), Prop("TextWrapped", "bool", "Text"),
		Prop("AutoButtonColor", "bool", "Behavior"), Prop("Modal", "bool", "Behavior"), Prop("Style", "EnumItem", "Appearance"),
	},
	TextBox = {
		Prop("Text", "string", "Text"), Prop("PlaceholderText", "string", "Text"), Prop("TextColor3", "Color3", "Text"),
		Prop("TextSize", "number", "Text"), Prop("Font", "EnumItem", "Text"), Prop("ClearTextOnFocus", "bool", "Behavior"),
		Prop("MultiLine", "bool", "Behavior"), Prop("TextEditable", "bool", "Behavior"),
	},
	ImageLabel = { Prop("Image", "string", "Image"), Prop("ImageColor3", "Color3", "Image"), Prop("ImageTransparency", "number", "Image"), Prop("ScaleType", "EnumItem", "Image"), Prop("SliceCenter", "Rect", "Image") },
	ImageButton = { Prop("Image", "string", "Image"), Prop("ImageColor3", "Color3", "Image"), Prop("ImageTransparency", "number", "Image"), Prop("ScaleType", "EnumItem", "Image"), Prop("AutoButtonColor", "bool", "Behavior") },
	UIScale = { Prop("Scale", "number", "Layout") },
	UICorner = { Prop("CornerRadius", "UDim", "Appearance") },
	UIStroke = { Prop("Color", "Color3", "Appearance"), Prop("Thickness", "number", "Appearance"), Prop("Transparency", "number", "Appearance"), Prop("ApplyStrokeMode", "EnumItem", "Appearance"), Prop("LineJoinMode", "EnumItem", "Appearance") },
	UIListLayout = { Prop("FillDirection", "EnumItem", "Layout"), Prop("HorizontalAlignment", "EnumItem", "Layout"), Prop("VerticalAlignment", "EnumItem", "Layout"), Prop("SortOrder", "EnumItem", "Layout"), Prop("Padding", "UDim", "Layout") },
	UIGridLayout = { Prop("CellSize", "UDim2", "Layout"), Prop("CellPadding", "UDim2", "Layout"), Prop("FillDirection", "EnumItem", "Layout"), Prop("SortOrder", "EnumItem", "Layout") },
	UIPadding = { Prop("PaddingLeft", "UDim", "Layout"), Prop("PaddingRight", "UDim", "Layout"), Prop("PaddingTop", "UDim", "Layout"), Prop("PaddingBottom", "UDim", "Layout") },
	Sound = {
		Prop("SoundId", "string", "Sound"), Prop("Volume", "number", "Sound"), Prop("PlaybackSpeed", "number", "Sound"),
		Prop("Looped", "bool", "Sound"), Prop("Playing", "bool", "Sound", true), Prop("TimePosition", "number", "Sound"),
		Prop("RollOffMaxDistance", "number", "Sound"), Prop("RollOffMinDistance", "number", "Sound"),
		Evt("Ended"), Evt("Loaded"), Meth("Play"), Meth("Stop"), Meth("Pause"),
	},
	Camera = {
		Prop("CFrame", "CFrame", "Transform"), Prop("FieldOfView", "number", "Camera"), Prop("CameraType", "EnumItem", "Camera"),
		Prop("CameraSubject", "Instance", "Camera"), Prop("ViewportSize", "Vector2", "Camera", true), Prop("Focus", "CFrame", "Camera"),
	},
	Light = { Prop("Brightness", "number", "Light"), Prop("Color", "Color3", "Light"), Prop("Enabled", "bool", "Light"), Prop("Shadows", "bool", "Light") },
	PointLight = { Prop("Range", "number", "Light") },
	SpotLight = { Prop("Range", "number", "Light"), Prop("Angle", "number", "Light"), Prop("Face", "EnumItem", "Light") },
	SurfaceLight = { Prop("Range", "number", "Light"), Prop("Angle", "number", "Light"), Prop("Face", "EnumItem", "Light") },
	Decal = { Prop("Texture", "string", "Appearance"), Prop("Transparency", "number", "Appearance"), Prop("Color3", "Color3", "Appearance"), Prop("Face", "EnumItem", "Appearance") },
	Texture = { Prop("StudsPerTileU", "number", "Appearance"), Prop("StudsPerTileV", "number", "Appearance"), Prop("OffsetStudsU", "number", "Appearance"), Prop("OffsetStudsV", "number", "Appearance") },
	ParticleEmitter = {
		Prop("Enabled", "bool", "Effects"), Prop("Rate", "number", "Effects"), Prop("Lifetime", "NumberRange", "Effects"),
		Prop("Speed", "NumberRange", "Effects"), Prop("Rotation", "NumberRange", "Effects"), Prop("RotSpeed", "NumberRange", "Effects"),
		Prop("Texture", "string", "Effects"), Prop("Color", "ColorSequence", "Effects"), Prop("Transparency", "NumberSequence", "Effects"),
		Prop("Size", "NumberSequence", "Effects"), Prop("LightEmission", "number", "Effects"), Prop("SpreadAngle", "Vector2", "Effects"),
	},
	Trail = { Prop("Enabled", "bool", "Effects"), Prop("Attachment0", "Instance", "Effects"), Prop("Attachment1", "Instance", "Effects"), Prop("Lifetime", "number", "Effects"), Prop("Color", "ColorSequence", "Effects"), Prop("Transparency", "NumberSequence", "Effects"), Prop("WidthScale", "NumberSequence", "Effects") },
	Beam = { Prop("Enabled", "bool", "Effects"), Prop("Attachment0", "Instance", "Effects"), Prop("Attachment1", "Instance", "Effects"), Prop("Width0", "number", "Effects"), Prop("Width1", "number", "Effects"), Prop("Color", "ColorSequence", "Effects"), Prop("Transparency", "NumberSequence", "Effects"), Prop("Texture", "string", "Effects") },
	Attachment = { Prop("CFrame", "CFrame", "Transform"), Prop("Position", "Vector3", "Transform"), Prop("Orientation", "Vector3", "Transform"), Prop("Visible", "bool", "Appearance") },
	Constraint = { Prop("Enabled", "bool", "Behavior"), Prop("Attachment0", "Instance", "Data"), Prop("Attachment1", "Instance", "Data"), Prop("Color", "BrickColor", "Appearance"), Prop("Visible", "bool", "Appearance") },
	WeldConstraint = { Prop("Part0", "Instance", "Data"), Prop("Part1", "Instance", "Data"), Prop("Enabled", "bool", "Behavior") },
	VectorForce = { Prop("Force", "Vector3", "Physics"), Prop("RelativeTo", "EnumItem", "Physics"), Prop("ApplyAtCenterOfMass", "bool", "Physics") },
	LineForce = { Prop("Force", "Vector3", "Physics"), Prop("MaxForce", "number", "Physics"), Prop("InverseSquareLaw", "bool", "Physics") },
	Torque = { Prop("Torque", "Vector3", "Physics"), Prop("RelativeTo", "EnumItem", "Physics") },
	AngularVelocity = { Prop("AngularVelocity", "Vector3", "Physics"), Prop("MaxTorque", "number", "Physics"), Prop("RelativeTo", "EnumItem", "Physics") },
	LinearVelocity = { Prop("VectorVelocity", "Vector3", "Physics"), Prop("MaxForce", "number", "Physics"), Prop("RelativeTo", "EnumItem", "Physics") },
	HingeConstraint = { Prop("Axis", "Vector3", "Physics"), Prop("ActuatorType", "EnumItem", "Physics"), Prop("AngularSpeed", "number", "Physics"), Prop("LimitsEnabled", "bool", "Physics"), Prop("LowerAngle", "number", "Physics"), Prop("UpperAngle", "number", "Physics") },
	SpringConstraint = { Prop("Stiffness", "number", "Physics"), Prop("Damping", "number", "Physics"), Prop("FreeLength", "number", "Physics"), Prop("LimitsEnabled", "bool", "Physics"), Prop("Visible", "bool", "Appearance") },
	RopeConstraint = { Prop("Length", "number", "Physics"), Prop("Restitution", "number", "Physics"), Prop("Visible", "bool", "Appearance"), Prop("WinchEnabled", "bool", "Physics") },
	RodConstraint = { Prop("Length", "number", "Physics"), Prop("Visible", "bool", "Appearance") },
	PrismaticConstraint = { Prop("Axis", "Vector3", "Physics"), Prop("ActuatorType", "EnumItem", "Physics"), Prop("Speed", "number", "Physics"), Prop("LimitsEnabled", "bool", "Physics") },
	CylindricalConstraint = { Prop("Axis", "Vector3", "Physics"), Prop("AngularActuatorType", "EnumItem", "Physics"), Prop("InclinationAngle", "number", "Physics") },
	UniversalConstraint = { Prop("Axis", "Vector3", "Physics"), Prop("SecondaryAxis", "Vector3", "Physics"), Prop("LimitsEnabled", "bool", "Physics") },
	BallSocketConstraint = { Prop("LimitsEnabled", "bool", "Physics"), Prop("TwistLimitsEnabled", "bool", "Physics"), Prop("Radius", "number", "Appearance") },
	NoCollisionConstraint = { Prop("Part0", "Instance", "Data"), Prop("Part1", "Instance", "Data"), Prop("Enabled", "bool", "Behavior") },
	AlignPosition = { Prop("Position", "Vector3", "Physics"), Prop("MaxForce", "number", "Physics"), Prop("Responsiveness", "number", "Physics"), Prop("Mode", "EnumItem", "Physics") },
	AlignOrientation = { Prop("CFrame", "CFrame", "Physics"), Prop("MaxTorque", "number", "Physics"), Prop("Responsiveness", "number", "Physics"), Prop("Mode", "EnumItem", "Physics") },
}

local GROUP_ORDER = {
	"Instance", "PVInstance", "BasePart", "Part", "MeshPart", "Model", "Workspace", "Players", "Player", "Lighting",
	"Humanoid", "LuaSourceContainer", "BaseScript", "Script", "LocalScript", "ModuleScript", "ValueBase", "BoolValue", "IntValue",
	"NumberValue", "DoubleConstrainedValue", "IntConstrainedValue", "StringValue", "ObjectValue", "Vector3Value",
	"CFrameValue", "Color3Value", "BrickColorValue", "RayValue", "LayerCollector", "ScreenGui", "GuiObject", "Frame",
	"ScrollingFrame", "CanvasGroup", "ViewportFrame", "VideoFrame", "TextLabel", "TextButton", "TextBox", "ImageLabel",
	"ImageButton", "UIScale", "UICorner", "UIStroke", "UIListLayout", "UIGridLayout", "UIPadding", "Sound", "Camera",
	"Light", "PointLight", "SpotLight", "SurfaceLight", "Decal", "Texture", "ParticleEmitter", "Trail", "Beam", "Attachment",
	"Constraint", "WeldConstraint", "VectorForce", "LineForce", "Torque", "AngularVelocity", "LinearVelocity", "HingeConstraint",
	"SpringConstraint", "RopeConstraint", "RodConstraint", "PrismaticConstraint", "CylindricalConstraint", "UniversalConstraint",
	"BallSocketConstraint", "NoCollisionConstraint", "AlignPosition", "AlignOrientation",
}

local Properties = {}
Properties.__index = Properties
Properties.apiClassMap = nil
Properties.classCache = {}

local function copyDescriptor(source)
	return {
		kind = source.kind,
		name = source.name,
		type = source.type,
		category = source.category,
		readonly = source.readonly,
		gated = source.gated,
		deprecated = source.deprecated,
		attribute = source.attribute,
	}
end

local function addDescriptors(target, list, seen)
	for _, member in ipairs(list or {}) do
		if not member.deprecated then
			local key = member.kind .. "/" .. member.name
			local copy = copyDescriptor(member)
			local existing = seen[key]
			if existing then
				target[existing] = copy
			else
				seen[key] = #target + 1
				table.insert(target, copy)
			end
		end
	end
end

local function securityName(security, key)
	if type(security) == "table" then
		return security[key]
	end
	if type(security) == "string" then
		return security
	end
	return nil
end

local function openSecurity(security, key)
	local value = securityName(security, key)
	return value == nil or value == "None"
end

local function hasTag(member, tag)
	if type(member.Tags) == "string" then
		return member.Tags == tag
	end
	if type(member.Tags) ~= "table" then
		return false
	end
	for _, value in ipairs(member.Tags) do
		if value == tag then
			return true
		end
	end
	return false
end

local function apiMemberType(member)
	local valueType = member.ValueType or member.Type
	if type(valueType) == "table" then
		if valueType.Category == "Enum" then
			return "EnumItem"
		end
		if valueType.Category == "Class" then
			return "Instance"
		end
		return valueType.Name or valueType.Category or "any"
	end
	return "any"
end

local function hasGatedCapability(capabilities, key)
	if type(capabilities) == "table" then
		local values = capabilities
		if capabilities[key] ~= nil or capabilities.Read ~= nil or capabilities.Write ~= nil then
			values = capabilities[key] or {}
		end
		if type(values) ~= "table" then
			values = { values }
		end
		for _, capability in ipairs(values) do
			if capability == "PluginOrOpenCloud" or capability == "InternalTest" or capability == "CapabilityControl" or capability == "RemoteCommand" or capability == "ScriptGlobals" then
				return true
			end
		end
	end
	return false
end

local function buildApiClassMap(dump)
	if type(dump) ~= "table" or type(dump.Classes) ~= "table" then
		return nil
	end
	local classes = {}
	for _, class in ipairs(dump.Classes) do
		if type(class) == "table" and type(class.Name) == "string" then
			local entry = { superclass = class.Superclass, members = {} }
			for _, member in ipairs(class.Members or {}) do
				if type(member) == "table" and (member.MemberType == "Property" or member.MemberType == "Function" or member.MemberType == "Event") then
					if not hasTag(member, "Deprecated") then
						local kind = member.MemberType
						local descriptor = {
							kind = kind,
							name = member.Name,
							type = kind == "Property" and apiMemberType(member) or nil,
							category = type(member.Category) == "string" and member.Category or (kind == "Property" and "Data" or kind == "Function" and "Methods" or "Events"),
							readonly = true,
							gated = false,
						}
						if kind == "Property" then
							local readable = openSecurity(member.Security, "Read")
							local writable = openSecurity(member.Security, "Write")
							descriptor.gated = not readable or hasGatedCapability(member.Capabilities, "Read") or hasTag(member, "NotScriptable")
							descriptor.readonly = not writable or hasTag(member, "ReadOnly") or hasTag(member, "NotScriptable") or hasGatedCapability(member.Capabilities, "Write")
						end
						table.insert(entry.members, descriptor)
					end
				end
			end
			classes[class.Name] = entry
		end
	end
	return classes
end

local function collectApiMembers(classes, className, output, seen, visiting)
	local entry = classes and classes[className]
	if not entry or visiting[className] then
		return
	end
	visiting[className] = true
	if entry.superclass then
		collectApiMembers(classes, entry.superclass, output, seen, visiting)
	end
	addDescriptors(output, entry.members, seen)
	visiting[className] = nil
end

local function classMembersFor(inst)
	local okClass, className = read(inst, "ClassName")
	if not okClass or type(className) ~= "string" then
		return {}
	end
	local cached = Properties.classCache[className]
	if cached then
		return cached
	end
	local output = {}
	local seen = {}
	for _, groupName in ipairs(GROUP_ORDER) do
		local group = FALLBACK_GROUPS[groupName]
		if group then
			local matches = className == groupName
			if not matches then
				local okIsA, isA = invoke(inst, "IsA", groupName)
				matches = okIsA and isA == true
			end
			if matches then
				addDescriptors(output, group, seen)
			end
		end
	end
	collectApiMembers(Properties.apiClassMap, className, output, seen, {})
	for _, member in ipairs(output) do
		if member.kind == "Property" and (member.name == "ClassName" or member.name == "Parent") then
			member.readonly = true
		end
		if member.kind == "Property" and member.name == "Source" then
			member.readonly = true
			member.gated = true
		end
	end
	Properties.classCache[className] = output
	return output
end

local function normalizedType(value)
	local kind = typeof(value)
	if kind == "boolean" then
		return "bool"
	end
	return kind
end

local function categorySortKey(category)
	local order = {
		Data = 1, Transform = 2, Appearance = 3, Behavior = 4, Physics = 5, Text = 6, Image = 7,
		Layout = 8, Sound = 9, Camera = 10, Light = 11, Atmosphere = 12, Effects = 13, Attributes = 20,
		Methods = 30, Events = 31,
	}
	return order[category] or 18
end

local function valueDisplayText(value)
	if value == nil then
		return "(unavailable)"
	end
	local kind = typeof(value)
	if kind == "EnumItem" then
		return tostring(value)
	end
	if kind == "Instance" then
		return safeFullName(value)
	end
	return tostring(value)
end

local function numericType(typeName)
	return typeName == "number" or typeName == "int" or typeName == "float" or typeName == "double" or typeName == "int64"
end

local function parseFinite(text)
	local numberValue = tonumber(text)
	if isFiniteNumber(numberValue) then
		return numberValue
	end
	return nil
end

local function smallBox(parent, position, size, text)
	local box = textbox(parent, text, true)
	box.Position = position
	box.Size = size
	return box
end

local function commitComponentBox(box, index, commit, invalid)
	local initialText = box.Text
	box.FocusLost:Connect(function()
		if box.Text == initialText then
			return
		end
		local numberValue = parseFinite(box.Text)
		if numberValue == nil then
			invalid(box)
			return
		end
		local ok = commit({ __component = index, value = numberValue })
		if not ok then
			invalid(box)
		end
	end)
end

local function renderField(parent, descriptor, value, commit)
	local typeName = descriptor.type or "any"
	if typeName == "boolean" then
		typeName = "bool"
	end
	if string.sub(typeName, 1, 5) == "Enum." and typeof(value) == "EnumItem" then
		typeName = "EnumItem"
	end
	local rowHeight = 28
	if typeName == "CFrame" and not descriptor.readonly then
		rowHeight = 122
	elseif (typeName == "UDim2" or typeName == "UDim" or typeName == "Vector3" or typeName == "Vector2" or typeName == "Color3") and not descriptor.readonly then
		rowHeight = 54
	end
	local row = make("Frame", {
		Name = "Prop_" .. descriptor.name,
		BackgroundColor3 = Theme.Panel,
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, rowHeight),
	}, parent)

	local nameLabel = label(row, descriptor.name, 11, descriptor.readonly and Theme.Dim or Theme.Text, FONT_LABEL)
	nameLabel.Position = UDim2.new(0, 7, 0, 4)
	nameLabel.Size = UDim2.new(0, 84, 0, 20)

	local function invalid(control)
		setBoxInvalid(control)
		if descriptor.onInvalid then
			descriptor.onInvalid(control)
		end
	end

	if descriptor.kind ~= "Property" then
		local suffix = descriptor.kind == "Function" and (":" .. descriptor.name .. "()") or ("." .. descriptor.name .. "  (event)")
		local valueLabel = label(row, suffix, 11, Theme.Dim, FONT_VALUE)
		valueLabel.Position = UDim2.new(0, 96, 0, 4)
		valueLabel.Size = UDim2.new(1, -104, 0, 20)
		return row
	end

	if descriptor.gated or (value == nil and descriptor.unavailable) then
		local unavailable = label(row, "(unavailable)", 11, Theme.Dim, FONT_VALUE)
		unavailable.Position = UDim2.new(0, 96, 0, 4)
		unavailable.Size = UDim2.new(1, -104, 0, 20)
		return row
	end

	if descriptor.readonly then
		local text = descriptor.gated and "(unavailable)" or valueDisplayText(value)
		local valueLabel = label(row, text, 11, Theme.Dim, FONT_VALUE)
		valueLabel.Position = UDim2.new(0, 96, 0, 4)
		valueLabel.Size = UDim2.new(1, -104, 0, 20)
		if typeof(value) == "Instance" then
			valueLabel.Active = true
			local pathHit = make("TextButton", {
				BackgroundTransparency = 1,
				Text = "",
				Position = UDim2.new(0, 96, 0, 4),
				Size = UDim2.new(1, -104, 0, 20),
				AutoButtonColor = false,
			}, row)
			pathHit.Activated:Connect(function()
				commit({ __reveal = true })
			end)
			local reveal = button(row, "Reveal")
			reveal.Position = UDim2.new(1, -56, 0, 4)
			reveal.Size = UDim2.new(0, 50, 0, 19)
			reveal.TextSize = 10
			reveal.Activated:Connect(function()
				commit({ __reveal = true })
			end)
		end
		return row
	end

	if typeName == "bool" then
		local check = button(row, value == true and "true" or "false")
		check.Position = UDim2.new(0, 96, 0, 4)
		check.Size = UDim2.new(0, 72, 0, 20)
		check.TextColor3 = value == true and Theme.Accent or Theme.Dim
		check.Activated:Connect(function()
			local nextValue = check.Text ~= "true"
			local ok = commit(nextValue)
			if ok then
				check.Text = nextValue and "true" or "false"
				check.TextColor3 = nextValue and Theme.Accent or Theme.Dim
			else
				invalid(check)
			end
		end)
	elseif numericType(typeName) then
		local box = smallBox(row, UDim2.new(0, 96, 0, 4), UDim2.new(1, -104, 0, 20), formatNumber(tonumber(value) or 0))
		local initialText = box.Text
		box.FocusLost:Connect(function()
			if box.Text == initialText then
				return
			end
			local numberValue = parseFinite(box.Text)
			if numberValue == nil then
				invalid(box)
				return
			end
			local ok = commit(numberValue)
			if not ok then
				invalid(box)
			end
		end)
	elseif typeName == "string" then
		local box = smallBox(row, UDim2.new(0, 96, 0, 4), UDim2.new(1, -104, 0, 20), type(value) == "string" and value or tostring(value or ""))
		local initialText = box.Text
		box.FocusLost:Connect(function()
			if box.Text == initialText then
				return
			end
			local ok = commit(box.Text)
			if not ok then
				invalid(box)
			end
		end)
	elseif typeName == "Color3" and typeof(value) == "Color3" then
		local swatch = make("Frame", {
			BackgroundColor3 = value,
			BorderSizePixel = 0,
			Position = UDim2.new(0, 96, 0, 7),
			Size = UDim2.new(0, 22, 0, 14),
		}, row)
		corner(swatch, 3)
		local channels = { "R", "G", "B" }
		local values = { math.floor(value.R * 255 + 0.5), math.floor(value.G * 255 + 0.5), math.floor(value.B * 255 + 0.5) }
		for index = 1, 3 do
			local x = 126 + (index - 1) * 33
			local caption = label(row, channels[index], 8, Theme.Dim, FONT_LABEL)
			caption.Position = UDim2.new(0, x, 0, 2)
			caption.Size = UDim2.new(0, 30, 0, 9)
			local box = smallBox(row, UDim2.new(0, x, 0, 12), UDim2.new(0, 30, 0, 17), tostring(values[index]))
			local initialText = box.Text
			box.FocusLost:Connect(function()
				if box.Text == initialText then
					return
				end
				local numberValue = parseFinite(box.Text)
				if numberValue == nil or numberValue < 0 or numberValue > 255 then
					invalid(box)
					return
				end
				local ok = commit({ __component = index, value = numberValue / 255 })
				if not ok then
					invalid(box)
				end
			end)
		end
	elseif (typeName == "Vector2" or typeName == "Vector3") and (typeof(value) == "Vector2" or typeof(value) == "Vector3") then
		local labels = typeName == "Vector2" and { "X", "Y" } or { "X", "Y", "Z" }
		local values = typeName == "Vector2" and { value.X, value.Y } or { value.X, value.Y, value.Z }
		for index, axis in ipairs(labels) do
			local x = 96 + (index - 1) * 41
			local caption = label(row, axis, 8, Theme.Dim, FONT_LABEL)
			caption.Position = UDim2.new(0, x, 0, 2)
			caption.Size = UDim2.new(0, 38, 0, 9)
			local box = smallBox(row, UDim2.new(0, x, 0, 12), UDim2.new(0, 38, 0, 17), formatNumber(values[index]))
			commitComponentBox(box, index, commit, invalid)
		end
	elseif typeName == "UDim" and typeof(value) == "UDim" then
		local labels = { "Scale", "Offset" }
		local values = { value.Scale, value.Offset }
		for index = 1, 2 do
			local x = 96 + (index - 1) * 61
			local caption = label(row, labels[index], 8, Theme.Dim, FONT_LABEL)
			caption.Position = UDim2.new(0, x, 0, 2)
			caption.Size = UDim2.new(0, 56, 0, 9)
			local box = smallBox(row, UDim2.new(0, x, 0, 12), UDim2.new(0, 56, 0, 17), formatNumber(values[index]))
			commitComponentBox(box, index, commit, invalid)
		end
	elseif typeName == "UDim2" and typeof(value) == "UDim2" then
		local labels = { "XS", "XO", "YS", "YO" }
		local values = { value.X.Scale, value.X.Offset, value.Y.Scale, value.Y.Offset }
		for index = 1, 4 do
			local x = 96 + ((index - 1) % 2) * 60
			local y = 2 + math.floor((index - 1) / 2) * 26
			local caption = label(row, labels[index], 8, Theme.Dim, FONT_LABEL)
			caption.Position = UDim2.new(0, x, 0, y)
			caption.Size = UDim2.new(0, 56, 0, 9)
			local box = smallBox(row, UDim2.new(0, x, 0, y + 10), UDim2.new(0, 56, 0, 15), formatNumber(values[index]))
			commitComponentBox(box, index, commit, invalid)
		end
	elseif typeName == "CFrame" and typeof(value) == "CFrame" then
		local components = table.pack(value:GetComponents())
		local names = { "X", "Y", "Z", "R00", "R01", "R02", "R10", "R11", "R12", "R20", "R21", "R22" }
		for index = 1, 12 do
			local groupIndex = (index - 1) % 3
			local line = math.floor((index - 1) / 3)
			local x = 96 + groupIndex * 41
			local y = 4 + line * 28
			local caption = label(row, names[index], 8, Theme.Dim, FONT_LABEL)
			caption.Position = UDim2.new(0, x, 0, y)
			caption.Size = UDim2.new(0, 38, 0, 9)
			local box = smallBox(row, UDim2.new(0, x, 0, y + 10), UDim2.new(0, 38, 0, 16), formatNumber(components[index]))
			commitComponentBox(box, index, commit, invalid)
		end
	elseif typeName == "EnumItem" and typeof(value) == "EnumItem" then
		local box = smallBox(row, UDim2.new(0, 96, 0, 4), UDim2.new(1, -104, 0, 20), tostring(value))
		local initialText = box.Text
		box.FocusLost:Connect(function()
			if box.Text == initialText then
				return
			end
			local text = trimText(box.Text)
			local itemName = text
			local enumPrefix = string.match(tostring(value), "^(Enum%.[^.]+%.)")
			if enumPrefix and string.sub(text, 1, #enumPrefix) == enumPrefix then
				itemName = string.sub(text, #enumPrefix + 1)
			elseif string.sub(text, 1, 5) == "Enum." then
				invalid(box)
				return
			end
			local okItem, item = pcall(function()
				return value.EnumType[itemName]
			end)
			if not okItem or typeof(item) ~= "EnumItem" or item.EnumType ~= value.EnumType then
				invalid(box)
				return
			end
			local ok = commit(item)
			if not ok then
				invalid(box)
			end
		end)
	elseif typeName == "BrickColor" and typeof(value) == "BrickColor" then
		local swatch = make("Frame", {
			BackgroundColor3 = value.Color,
			BorderSizePixel = 0,
			Position = UDim2.new(0, 96, 0, 7),
			Size = UDim2.new(0, 18, 0, 14),
		}, row)
		corner(swatch, 3)
		local box = smallBox(row, UDim2.new(0, 122, 0, 4), UDim2.new(1, -130, 0, 20), value.Name)
		local initialText = box.Text
		box.FocusLost:Connect(function()
			if box.Text == initialText then
				return
			end
			local text = trimText(box.Text)
			local numeric = tonumber(text)
			local okCandidate, made = pcall(function()
				if numeric then
					return BrickColor.new(numeric)
				end
				return BrickColor.new(text)
			end)
			local candidate = okCandidate and made or nil
			local valid = false
			if candidate then
				if numeric then
					valid = candidate.Number == numeric
				else
					valid = string.lower(candidate.Name) == string.lower(text)
				end
			end
			if not valid then
				invalid(box)
				return
			end
			local ok = commit(candidate)
			if ok then
				swatch.BackgroundColor3 = candidate.Color
			else
				invalid(box)
			end
		end)
	elseif typeName == "Instance" then
		local text = typeof(value) == "Instance" and safeFullName(value) or "(unavailable)"
		local path = label(row, text, 11, typeof(value) == "Instance" and Theme.Accent or Theme.Dim, FONT_VALUE)
		path.Position = UDim2.new(0, 96, 0, 4)
		path.Size = UDim2.new(1, -160, 0, 20)
		if typeof(value) == "Instance" then
			local pathHit = make("TextButton", {
				BackgroundTransparency = 1,
				Text = "",
				Position = UDim2.new(0, 96, 0, 4),
				Size = UDim2.new(1, -160, 0, 20),
				AutoButtonColor = false,
			}, row)
			pathHit.Activated:Connect(function()
				commit({ __reveal = true })
			end)
		end
		local reveal = button(row, "Reveal")
		reveal.Position = UDim2.new(1, -56, 0, 4)
		reveal.Size = UDim2.new(0, 50, 0, 19)
		reveal.TextSize = 10
		reveal.Active = typeof(value) == "Instance"
		reveal.AutoButtonColor = false
		reveal.Activated:Connect(function()
			if typeof(value) == "Instance" then
				commit({ __reveal = true })
			end
		end)
	else
		local valueLabel = label(row, valueDisplayText(value), 11, Theme.Dim, FONT_VALUE)
		valueLabel.Position = UDim2.new(0, 96, 0, 4)
		valueLabel.Size = UDim2.new(1, -104, 0, 20)
	end

	return row
end

function Properties.new(app, parent)
	local self = setmetatable({}, Properties)
	self.app = app
	self.target = nil
	self.revision = 0
	self.connections = {}
	self.refreshQueued = false
	self.pendingRefresh = false
	self.buildRevision = 0
	self.building = false
	self.refreshAfterBuild = false

	self.container = make("Frame", {
		Name = "PropertiesPanel",
		BackgroundColor3 = Theme.Panel,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 1, 0),
	}, parent)

	local header = make("Frame", {
		Name = "PropertiesHeader",
		BackgroundColor3 = Theme.Raised,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 28),
	}, self.container)
	self.objectLabel = label(header, "No selection", 12, Theme.Text, FONT_LABEL)
	self.objectLabel.Position = UDim2.new(0, 8, 0, 0)
	self.objectLabel.Size = UDim2.new(1, -16, 1, 0)

	self.scroll = make("ScrollingFrame", {
		Name = "PropertiesScroll",
		BackgroundColor3 = Theme.Panel,
		BorderSizePixel = 0,
		Position = UDim2.new(0, 0, 0, 28),
		Size = UDim2.new(1, 0, 1, -28),
		CanvasSize = UDim2.new(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 5,
		ScrollBarImageColor3 = Theme.Border,
		ElasticBehavior = Enum.ElasticBehavior.Never,
	}, self.container)
	local layout = make("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 1),
	}, self.scroll)
	padding(self.scroll, 0, 4, 0, 4)
	return self
end

function Properties:DisconnectTarget()
	disconnectAll(self.connections)
end

function Properties:CancelRowBuild()
	self.buildRevision += 1
	self.building = false
	self.refreshAfterBuild = false
end

function Properties:IsFocusedInPanel()
	local inputService = self.app.services.UserInputService
	local ok, box = pcall(function()
		return inputService:GetFocusedTextBox()
	end)
	if not ok or not box then
		return false
	end
	local okDescendant, descendant = pcall(function()
		return box:IsDescendantOf(self.container)
	end)
	return okDescendant and descendant == true
end

function Properties:QueueRefresh()
	if self.refreshQueued then
		return
	end
	self.refreshQueued = true
	task.delay(0.12, function()
		self.refreshQueued = false
		if self.app.terminated then
			return
		end
		if self:IsFocusedInPanel() then
			self.pendingRefresh = true
			return
		end
		self:Refresh()
	end)
end

function Properties:FlushPendingRefresh()
	if self.pendingRefresh and not self:IsFocusedInPanel() then
		self.pendingRefresh = false
		self:QueueRefresh()
	end
end

function Properties:ObjectHeaderText(inst)
	local okClass, className = read(inst, "ClassName")
	local okName, name = read(inst, "Name")
	if okClass and okName and type(className) == "string" and type(name) == "string" then
		return className .. "  /  " .. name
	end
	return safeFullName(inst)
end

function Properties:ShowObject(inst)
	self.revision += 1
	self:CancelRowBuild()
	self:DisconnectTarget()
	self.target = inst
	self.rendered = {}
	self.presentationSignature = nil
	if not inst then
		self.objectLabel.Text = "No selection"
		self:ClearRows()
		return
	end
	self.objectLabel.Text = self:ObjectHeaderText(inst)
	local revision = self.revision
	local okChanged, changedSignal = pcall(function()
		return inst.Changed
	end)
	if okChanged and changedSignal then
		connectOne(self.connections, changedSignal:Connect(function()
			if self.target == inst and revision == self.revision then
				self:QueueRefresh()
			end
		end))
	end
	local okAttr, attrSignal = pcall(function()
		return inst.AttributeChanged
	end)
	if okAttr and attrSignal then
		connectOne(self.connections, attrSignal:Connect(function()
			if self.target == inst and revision == self.revision then
				self:QueueRefresh()
			end
		end))
	end
	local okDestroying, destroyingSignal = pcall(function()
		return inst.Destroying
	end)
	if okDestroying and destroyingSignal then
		connectOne(self.connections, destroyingSignal:Connect(function()
			if self.target == inst and revision == self.revision then
				self.app:Select(nil)
			end
		end))
	end
	self:Refresh()
end

function Properties:ClearRows()
	for _, child in ipairs(self.scroll:GetChildren()) do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	self.rendered = {}
end


function Properties:ReadValue(target, descriptor)
	if descriptor.gated then
		return false, nil
	end
	if descriptor.attribute then
		return invoke(target, "GetAttribute", descriptor.name)
	end
	return read(target, descriptor.name)
end

function Properties:CurrentValue(target, descriptor)
	local ok, value = self:ReadValue(target, descriptor)
	if ok then
		return value
	end
	return nil
end

function Properties:MergeComponent(target, descriptor, component)
	local current = self:CurrentValue(target, descriptor)
	local index = component.__component
	local numberValue = component.value
	local typeName = descriptor.type or normalizedType(current)
	if typeName == "boolean" then
		typeName = "bool"
	end
	if string.sub(typeName, 1, 5) == "Enum." and typeof(current) == "EnumItem" then
		typeName = "EnumItem"
	end
	if typeName == "Color3" and typeof(current) == "Color3" then
		local channels = { current.R, current.G, current.B }
		channels[index] = clamp(numberValue, 0, 1)
		return Color3.new(channels[1], channels[2], channels[3])
	end
	if typeName == "Vector2" and typeof(current) == "Vector2" then
		local values = { current.X, current.Y }
		values[index] = numberValue
		return Vector2.new(values[1], values[2])
	end
	if typeName == "Vector3" and typeof(current) == "Vector3" then
		local values = { current.X, current.Y, current.Z }
		values[index] = numberValue
		return Vector3.new(values[1], values[2], values[3])
	end
	if typeName == "UDim" and typeof(current) == "UDim" then
		local values = { current.Scale, current.Offset }
		values[index] = numberValue
		return UDim.new(values[1], values[2])
	end
	if typeName == "UDim2" and typeof(current) == "UDim2" then
		local values = { current.X.Scale, current.X.Offset, current.Y.Scale, current.Y.Offset }
		values[index] = numberValue
		return UDim2.new(values[1], values[2], values[3], values[4])
	end
	if typeName == "CFrame" and typeof(current) == "CFrame" then
		local values = table.pack(current:GetComponents())
		values[index] = numberValue
		for componentIndex = 1, 12 do
			if not isFiniteNumber(values[componentIndex]) then
				return nil
			end
		end
		return CFrame.new(table.unpack(values, 1, 12))
	end
	return nil
end

function Properties:Commit(target, descriptor, value)
	if type(value) == "table" and value.__reveal then
		local current = self:CurrentValue(target, descriptor)
		if typeof(current) == "Instance" then
			self.app.treeModel:Reveal(current)
		end
		return true
	end
	if type(value) == "table" and value.__component then
		value = self:MergeComponent(target, descriptor, value)
		if value == nil then
			return false
		end
	end
	if self.target ~= target or self.app.terminated then
		return false
	end
	local liveOk = read(target, "Name")
	if not liveOk then
		return false
	end
	local ok = pcall(function()
		if descriptor.attribute then
			target:SetAttribute(descriptor.name, value)
		else
			target[descriptor.name] = value
		end
	end)
	if ok then
		task.delay(0.06, function()
			if not self.app.terminated then
				self:FlushPendingRefresh()
				if not self:IsFocusedInPanel() then
					self:QueueRefresh()
				end
			end
		end)
	end
	return ok
end

function Properties:MakeAttributeDescriptor(name, value)
	return {
		kind = "Property",
		name = name,
		type = normalizedType(value),
		category = "Attributes",
		readonly = false,
		attribute = true,
	}
end

function Properties:RenderDescriptor(target, descriptor, layoutOrder)
	local rowDescriptor = copyDescriptor(descriptor)
	rowDescriptor.onInvalid = function()
		task.delay(0.18, function()
			if not self.app.terminated then
				self:QueueRefresh()
			end
		end)
	end
	local ok, value = self:ReadValue(target, rowDescriptor)
	if not ok then
		rowDescriptor.unavailable = true
		value = nil
	end
	local capturedTarget = target
	local capturedDescriptor = rowDescriptor
	local commit = function(newValue)
		local result = self:Commit(capturedTarget, capturedDescriptor, newValue)
		task.defer(function()
			if not self.app.terminated then
				self:FlushPendingRefresh()
			end
		end)
		return result
	end
	local row = renderField(self.scroll, rowDescriptor, value, commit)
	row.LayoutOrder = layoutOrder
	return row, value, ok == true
end

function Properties:DescriptorKey(descriptor)
	return table.concat({ descriptor.category or "", descriptor.kind or "", descriptor.attribute and "A" or "P", descriptor.name or "" }, "\31")
end

function Properties:BuildPresentation(target)
	local members = classMembersFor(target)
	local attributes = {}
	local okAttributes, attrs = invoke(target, "GetAttributes")
	if okAttributes and type(attrs) == "table" then
		local names = {}
		for name in pairs(attrs) do
			table.insert(names, name)
		end
		table.sort(names)
		for _, name in ipairs(names) do
			table.insert(attributes, self:MakeAttributeDescriptor(name, attrs[name]))
		end
	end

	local groups = {}
	for _, sourceMember in ipairs(members) do
		local member = copyDescriptor(sourceMember)
		local category = member.category or "Data"
		if member.kind == "Function" then
			category = "Methods"
		elseif member.kind == "Event" then
			category = "Events"
		end
		member.category = category
		groups[category] = groups[category] or {}
		table.insert(groups[category], member)
	end
	if #attributes > 0 then
		groups.Attributes = attributes
	end

	local categoryNames = {}
	for category in pairs(groups) do
		table.insert(categoryNames, category)
	end
	table.sort(categoryNames, function(a, b)
		local ka = categorySortKey(a)
		local kb = categorySortKey(b)
		if ka == kb then
			return a < b
		end
		return ka < kb
	end)

	local presentation = {}
	local signatureParts = {}
	for _, category in ipairs(categoryNames) do
		local fields = groups[category]
		table.sort(fields, function(a, b)
			return string.lower(a.name) < string.lower(b.name)
		end)
		for _, descriptor in ipairs(fields) do
			local key = self:DescriptorKey(descriptor)
			table.insert(presentation, { category = category, descriptor = descriptor, key = key })
			table.insert(signatureParts, table.concat({
				key,
				descriptor.type or "",
				descriptor.readonly and "1" or "0",
				descriptor.gated and "1" or "0",
			}, "\24"))
		end
	end
	return presentation, table.concat(signatureParts, "\29")
end

function Properties:RenderCategoryHeader(category, layoutOrder)
	local header = make("Frame", {
		Name = "Category_" .. category,
		BackgroundColor3 = Theme.Raised,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 22),
		LayoutOrder = layoutOrder,
	}, self.scroll)
	local title = label(header, category, 11, Theme.Accent, FONT_LABEL)
	title.Position = UDim2.new(0, 8, 0, 0)
	title.Size = UDim2.new(1, -16, 1, 0)
	return header
end

function Properties:FullRebuild(target, presentation)
	self.buildRevision += 1
	local buildRevision = self.buildRevision
	self:ClearRows()
	self.building = true
	task.spawn(function()
		local layoutOrder = 1
		local lastCategory = nil
		local index = 1
		local processed = 0
		local started = os.clock()
		while index <= #presentation do
			if buildRevision ~= self.buildRevision or self.target ~= target or self.app.terminated then
				return
			end
			local item = presentation[index]
			if item.category ~= lastCategory then
				self:RenderCategoryHeader(item.category, layoutOrder)
				layoutOrder += 1
				lastCategory = item.category
			end
			local row, value, available = self:RenderDescriptor(target, item.descriptor, layoutOrder)
			layoutOrder += 1
			self.rendered[item.key] = {
				descriptor = item.descriptor,
				row = row,
				value = value,
				available = available,
			}
			index += 1
			processed += 1
			if processed >= Config.PropertyChunkSize or os.clock() - started >= Config.FrameBudget then
				task.wait()
				started = os.clock()
				processed = 0
			end
		end
		if buildRevision ~= self.buildRevision or self.target ~= target or self.app.terminated then
			return
		end
		self.building = false
		if self.refreshAfterBuild then
			self.refreshAfterBuild = false
			self:QueueRefresh()
		end
	end)
end

function Properties:Refresh()
	local target = self.target
	if not target or self.app.terminated then
		return
	end
	if self:IsFocusedInPanel() then
		self.pendingRefresh = true
		return
	end
	self.objectLabel.Text = self:ObjectHeaderText(target)
	if self.building then
		self.refreshAfterBuild = true
		return
	end
	local presentation, signature = self:BuildPresentation(target)
	if signature ~= self.presentationSignature then
		self.presentationSignature = signature
		self:FullRebuild(target, presentation)
		return
	end

	-- Same object and same schema: replace only rows whose protected read or
	-- availability changed. Unchanged editors and the canvas position survive.
	for _, item in ipairs(presentation) do
		local entry = self.rendered[item.key]
		if not entry then
			self:FullRebuild(target, presentation)
			return
		end
		local ok, value = self:ReadValue(target, item.descriptor)
		local available = ok == true
		if available ~= entry.available or value ~= entry.value then
			local layoutOrder = entry.row.LayoutOrder
			entry.row:Destroy()
			local row, renderedValue, renderedAvailable = self:RenderDescriptor(target, item.descriptor, layoutOrder)
			entry.row = row
			entry.value = renderedValue
			entry.available = renderedAvailable
		end
	end
end


function Properties:StartApiLoad()
	if self.apiLoadStarted then
		return
	end
	self.apiLoadStarted = true
	task.spawn(function()
		local app = self.app
		local okHttp, httpService = pcall(function()
			return game:GetService("HttpService")
		end)
		if not okHttp or not httpService then
			return
		end
		local okEnabled, enabled = read(httpService, "HttpEnabled")
		if not okEnabled or enabled ~= true then
			return
		end
		local okBody, body = pcall(function()
			return httpService:GetAsync(Config.ApiDumpUrl)
		end)
		if not okBody or type(body) ~= "string" or app.terminated then
			return
		end
		local okDecode, decoded = pcall(function()
			return httpService:JSONDecode(body)
		end)
		if not okDecode or app.terminated then
			return
		end
		local newMap = buildApiClassMap(decoded)
		if newMap then
			Properties.apiClassMap = newMap
			Properties.classCache = {}
			if not app.terminated then
				self:QueueRefresh()
			end
		end
	end)
end

function Properties:Destroy()
	self.revision += 1
	self:CancelRowBuild()
	self:DisconnectTarget()
end

--============================================================================
-- ContextMenu
--============================================================================

local ContextMenu = {}
ContextMenu.__index = ContextMenu

local SERVICE_CLASS_NAMES = {
	Workspace = true,
	Players = true,
	Lighting = true,
	ReplicatedStorage = true,
	ReplicatedFirst = true,
	StarterGui = true,
	StarterPack = true,
	ServerStorage = true,
}

local function buildLuauPath(inst)
	local segments = {}
	local current = inst
	local rootExpression = nil
	local ambiguous = false
	local guard = 0
	while current and current ~= game and guard < 256 do
		local okParent, parent = read(current, "Parent")
		if not okParent or not parent then
			return nil, false
		end
		local okName, name = read(current, "Name")
		if not okName or type(name) ~= "string" then
			return nil, false
		end
		if parent == game then
			local okClass, className = read(current, "ClassName")
			if okClass and SERVICE_CLASS_NAMES[className] then
				rootExpression = ("game:GetService(%q)"):format(className)
			else
				rootExpression = "game"
				table.insert(segments, (":FindFirstChild(%q)"):format(name))
			end
		else
			table.insert(segments, (":FindFirstChild(%q)"):format(name))
			local okChildren, siblings = invoke(parent, "GetChildren")
			if okChildren and type(siblings) == "table" then
				local sameName = 0
				for _, sibling in ipairs(siblings) do
					local okSiblingName, siblingName = read(sibling, "Name")
					if okSiblingName and siblingName == name then
						sameName += 1
					end
				end
				if sameName > 1 then
					ambiguous = true
				end
			end
		end
		current = parent
		guard += 1
	end
	if current ~= game or not rootExpression then
		return nil, ambiguous
	end
	local expression = rootExpression
	for index = #segments, 1, -1 do
		expression ..= segments[index]
	end
	return expression, ambiguous
end

function ContextMenu.new(app, parent)
	local self = setmetatable({}, ContextMenu)
	self.app = app
	self.connections = {}
	self.target = nil
	self.deleteArmed = false
	self.cameraSession = nil

	self.frame = make("Frame", {
		Name = "ContextMenu",
		BackgroundColor3 = Theme.Raised,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 80,
	}, parent)
	corner(self.frame, 4)
	local stroke = make("UIStroke", { Color = Theme.Border, Thickness = 1, Transparency = 0 }, self.frame)
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	local layout = make("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 0),
	}, self.frame)
	padding(self.frame, 0, 0, 2, 2)

	connectOne(self.connections, app.services.UserInputService.InputBegan:Connect(function(input)
		if not self.frame.Visible then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType ~= Enum.UserInputType.MouseButton2 then
			return
		end
		if input == self.openInput then
			return
		end
		if not pointInGui(self.frame, input.Position.X, input.Position.Y) then
			self:Close()
		end
	end))
	return self
end

function ContextMenu:Close()
	self.frame.Visible = false
	self.openInput = nil
	self.deleteArmed = false
end

function ContextMenu:AddEntry(text, enabled, order, callback)
	local row = make("TextButton", {
		Name = "Entry_" .. text,
		BackgroundColor3 = Theme.Raised,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = "",
		Size = UDim2.new(1, 0, 0, 24),
		LayoutOrder = order,
		AutoButtonColor = false,
		ZIndex = 81,
	}, self.frame)
	local rowLabel = label(row, text, 12, enabled and Theme.Text or Theme.Dim, FONT_LABEL)
	rowLabel.Position = UDim2.new(0, 10, 0, 0)
	rowLabel.Size = UDim2.new(1, -20, 1, 0)
	rowLabel.ZIndex = 82
	row.MouseEnter:Connect(function()
		if enabled then
			row.BackgroundTransparency = 0
			row.BackgroundColor3 = Theme.Hover
		end
	end)
	row.MouseLeave:Connect(function()
		row.BackgroundTransparency = 1
	end)
	row.Activated:Connect(function()
		if enabled then
			callback(row, rowLabel)
		end
	end)
	return row, rowLabel
end

function ContextMenu:ClearEntries()
	for _, child in ipairs(self.frame:GetChildren()) do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end
end

function ContextMenu:Open(inst, position, sourceInput)
	if not inst then
		return
	end
	self.target = inst
	self.openInput = sourceInput
	self.deleteArmed = false
	self:ClearEntries()
	local isPart = false
	pcall(function()
		isPart = inst:IsA("BasePart")
	end)
	local isProtectedRoot = self.app.treeModel.rootSet[inst] == true or self.app.treeModel:IsOwnGuiRelated(inst)
	local entries = {
		{ name = "Copy Name", enabled = true },
		{ name = "Copy Path", enabled = true },
		{ name = "Copy ClassName", enabled = true },
		{ name = "Zoom Camera To", enabled = isPart },
		{ name = "Delete", enabled = not isProtectedRoot },
		{ name = "Reload Node", enabled = true },
	}
	for index, entry in ipairs(entries) do
		self:AddEntry(entry.name, entry.enabled, index, function(row, rowLabel)
			if entry.name == "Copy Name" then
				local ok, value = read(inst, "Name")
				self:ShowCopyDialog("Copy Name", ok and tostring(value) or "", nil, nil)
				self:Close()
			elseif entry.name == "Copy ClassName" then
				local ok, value = read(inst, "ClassName")
				self:ShowCopyDialog("Copy ClassName", ok and tostring(value) or "", nil, nil)
				self:Close()
			elseif entry.name == "Copy Path" then
				local path = safeFullName(inst)
				local expression, ambiguous = buildLuauPath(inst)
				self:ShowCopyDialog("Copy Path", path, expression, ambiguous)
				self:Close()
			elseif entry.name == "Zoom Camera To" then
				self:ZoomCameraTo(inst)
				self:Close()
			elseif entry.name == "Delete" then
				if not self.deleteArmed then
					self.deleteArmed = true
					rowLabel.Text = "Confirm Delete"
					rowLabel.TextColor3 = Theme.Error
				else
					pcall(function()
						inst:Destroy()
					end)
					self:Close()
				end
			elseif entry.name == "Reload Node" then
				self.app.treeModel:Reload(inst)
				self:Close()
			end
		end)
	end
	local height = #entries * 24 + 4
	self.frame.Size = UDim2.new(0, 168, 0, height)
	local parentSize = self.app.gui and self.app.gui.AbsoluteSize or Vector2.new(800, 600)
	local x = clamp(position.X, 4, math.max(4, parentSize.X - 172))
	local y = clamp(position.Y, 4, math.max(4, parentSize.Y - height - 4))
	self.frame.Position = UDim2.new(0, x, 0, y)
	self.frame.Visible = true
end

function ContextMenu:ShowCopyDialog(title, primaryText, expressionText, ambiguous)
	if self.copyDialog then
		self.copyDialog:Destroy()
		self.copyDialog = nil
	end
	local viewportWidth = self.app.gui and self.app.gui.AbsoluteSize.X or 800
	local dialogWidth = clamp(430, 280, math.max(280, viewportWidth - 24))
	local dialog = make("Frame", {
		Name = "CopyDialog",
		BackgroundColor3 = Theme.Raised,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		Size = UDim2.new(0, dialogWidth, 0, expressionText and 178 or 122),
		ZIndex = 100,
	}, self.app.gui)
	corner(dialog, 4)
	local stroke = make("UIStroke", { Color = Theme.Border, Thickness = 1 }, dialog)
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	self.copyDialog = dialog
	local titleLabel = label(dialog, title, 13, Theme.Text, FONT_LABEL)
	titleLabel.Position = UDim2.new(0, 10, 0, 6)
	titleLabel.Size = UDim2.new(1, -52, 0, 20)
	local close = button(dialog, "x")
	close.Position = UDim2.new(1, -34, 0, 5)
	close.Size = UDim2.new(0, 26, 0, 22)
	close.ZIndex = 101
	close.Activated:Connect(function()
		dialog:Destroy()
		if self.copyDialog == dialog then
			self.copyDialog = nil
		end
	end)
	local primary = textbox(dialog, primaryText or "", true)
	primary.Position = UDim2.new(0, 10, 0, 34)
	primary.Size = UDim2.new(1, -20, 0, 26)
	primary.ZIndex = 101
	primary.TextEditable = true
	local y = 66
	if expressionText then
		local expressionLabel = label(dialog, "Luau expression", 10, Theme.Dim, FONT_LABEL)
		expressionLabel.Position = UDim2.new(0, 10, 0, 64)
		expressionLabel.Size = UDim2.new(1, -20, 0, 16)
		local expression = textbox(dialog, expressionText, true)
		expression.Position = UDim2.new(0, 10, 0, 82)
		expression.Size = UDim2.new(1, -20, 0, 26)
		expression.ZIndex = 101
		y = 114
		if ambiguous then
			local warning = label(dialog, "Same-name siblings exist; FindFirstChild may choose another instance.", 10, Theme.Dim, FONT_LABEL)
			warning.Position = UDim2.new(0, 10, 0, y)
			warning.Size = UDim2.new(1, -20, 0, 16)
			y += 18
		end
	end
	local hint = label(dialog, "Use Ctrl/Cmd+C or the device text menu to copy.", 10, Theme.Dim, FONT_LABEL)
	hint.Position = UDim2.new(0, 10, 1, -24)
	hint.Size = UDim2.new(1, -20, 0, 16)
	primary:CaptureFocus()
	pcall(function()
		primary.SelectionStart = 1
		primary.CursorPosition = #primary.Text + 1
	end)
end

function ContextMenu:CancelCameraTween(externalChange)
	local session = self.cameraSession
	if not session then
		return
	end
	if externalChange then
		session.external = true
	end
	if session.tween then
		pcall(function()
			session.tween:Cancel()
		end)
	end
end

function ContextMenu:RestoreCameraSession()
	local session = self.cameraSession
	if not session then
		return
	end
	self.cameraSession = nil
	if session.connection then
		pcall(function()
			session.connection:Disconnect()
		end)
	end
	if session.completedConnection then
		pcall(function()
			session.completedConnection:Disconnect()
		end)
	end
	if session.tween then
		pcall(function()
			session.tween:Cancel()
		end)
	end
	local camera = session.camera
	if camera and not session.external then
		pcall(function()
			if camera.CameraType == Enum.CameraType.Scriptable then
				camera.CameraType = session.originalType
			end
		end)
	end
end

function ContextMenu:ZoomCameraTo(part)
	local okPart, isPart = pcall(function()
		return part:IsA("BasePart")
	end)
	if not okPart or not isPart then
		return
	end
	local workspaceService = self.app.services.Workspace
	local okCamera, camera = read(workspaceService, "CurrentCamera")
	if not okCamera or typeof(camera) ~= "Instance" then
		return
	end
	self:RestoreCameraSession()
	local okType, originalType = read(camera, "CameraType")
	if not okType then
		return
	end
	local okSize, size = read(part, "Size")
	local magnitude = 6
	if okSize and typeof(size) == "Vector3" then
		magnitude = math.max(4, math.max(size.X, size.Y, size.Z) * 1.8)
	end
	local okPosition, position = read(part, "Position")
	if not okPosition or typeof(position) ~= "Vector3" then
		return
	end
	local direction = Vector3.new(1, 0.7, 1).Unit
	local goal = CFrame.lookAt(position + direction * magnitude, position)
	local tweenInfo = TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local okTween, tween = pcall(function()
		return self.app.services.TweenService:Create(camera, tweenInfo, { CFrame = goal })
	end)
	if not okTween or not tween then
		return
	end

	local session = { camera = camera, originalType = originalType, external = false, changing = false, tween = tween }
	self.cameraSession = session
	local assigned = pcall(function()
		camera.CameraType = Enum.CameraType.Scriptable
	end)
	if not assigned then
		if self.cameraSession == session then
			self.cameraSession = nil
		end
		return
	end
	local okSignal, signal = pcall(function()
		return camera:GetPropertyChangedSignal("CameraType")
	end)
	if okSignal and signal then
		session.connection = signal:Connect(function()
			local okCurrent, currentType = read(camera, "CameraType")
			if okCurrent and currentType ~= Enum.CameraType.Scriptable then
				session.external = true
				self:CancelCameraTween(true)
			end
		end)
	end
	session.completedConnection = tween.Completed:Connect(function()
		if self.cameraSession == session then
			task.delay(0.25, function()
				if self.cameraSession == session then
					self:RestoreCameraSession()
				end
			end)
		end
	end)
	local played = pcall(function()
		tween:Play()
	end)
	if not played and self.cameraSession == session then
		self:RestoreCameraSession()
	end
end

function ContextMenu:Destroy()
	self:RestoreCameraSession()
	disconnectAll(self.connections)
end

--============================================================================
-- App
--============================================================================

local App = {}
App.__index = App

local function getService(name)
	local ok, service = pcall(function()
		return game:GetService(name)
	end)
	if ok then
		return service
	end
	return nil
end

function App.new()
	local self = setmetatable({}, App)
	self.terminated = false
	self.connections = {}
	self.selectionConnections = {}
	self.selected = nil
	self.selectedCount = nil
	self.countRevision = 0
	self.countRefreshQueued = false
	self.searchRevision = 0
	self.windowTween = nil
	self.maximized = false
	self.minimized = false
	self.normalGeometry = { x = 40, y = 40, w = Config.WindowWidth, h = Config.WindowHeight }
	self.windowLogical = nil

	self.services = {
		Workspace = getService("Workspace"),
		Players = getService("Players"),
		RunService = getService("RunService"),
		TweenService = getService("TweenService"),
		UserInputService = getService("UserInputService"),
	}
	if not self.services.RunService or not self.services.TweenService or not self.services.UserInputService then
		return nil
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "AuthorizedObjectExplorer"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 100000
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local parented = false
	local okCore, coreGui = pcall(function()
		return game:GetService("CoreGui")
	end)
	if okCore and coreGui then
		parented = pcall(function()
			gui.Parent = coreGui
		end)
	end
	if not parented then
		local players = self.services.Players
		local okLocal, localPlayer = false, nil
		if players then
			okLocal, localPlayer = read(players, "LocalPlayer")
		end
		if okLocal and localPlayer then
			local okGui, playerGui = invoke(localPlayer, "WaitForChild", "PlayerGui", 5)
			if okGui and playerGui then
				parented = pcall(function()
					gui.Parent = playerGui
				end)
			end
		end
	end
	if not parented then
		pcall(function()
			gui:Destroy()
		end)
		return nil
	end
	self.gui = gui
	self.guiUnderPlayers = false
	if self.services.Players then
		local okUnder, underPlayers = pcall(function()
			return gui:IsDescendantOf(self.services.Players)
		end)
		self.guiUnderPlayers = okUnder and underPlayers == true
	end

	self.treeModel = TreeModel.new(self)
	for _, serviceName in ipairs(Config.RootNames) do
		local ok, service = pcall(function()
			return game:GetService(serviceName)
		end)
		if ok and service then
			self.treeModel:AddRoot(service)
		end
	end

	self:BuildWindow()
	self.treeModel.onSearchStatus = function(text)
		self:SetTransientStatus(text)
	end
	self.contextMenu = ContextMenu.new(self, gui)
	self.properties = Properties.new(self, self.propertyHost)
	self.treeView = TreeView.new(self, self.treeHost)

	connectOne(self.connections, gui.Destroying:Connect(function()
		if not self.terminated then
			self:Teardown(true)
		end
	end))

	connectOne(self.connections, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		self:ClampWindow()
	end))

	self.properties:StartApiLoad()
	task.defer(function()
		if not self.terminated then
			self.treeModel:ScheduleRebuild()
			self.treeView:EnsurePool()
			self.treeView:Paint()
			self:ClampWindow()
		end
	end)
	return self
end

function App:BuildWindow()
	local main = make("Frame", {
		Name = "MainWindow",
		BackgroundColor3 = Theme.Background,
		BorderSizePixel = 0,
		Position = UDim2.new(0, 40, 0, 40),
		Size = UDim2.new(0, Config.WindowWidth, 0, Config.WindowHeight),
		ClipsDescendants = true,
	}, self.gui)
	corner(main, 4)
	local outline = make("UIStroke", { Color = Theme.Border, Thickness = 1 }, main)
	outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	self.main = main

	local titleBar = make("Frame", {
		Name = "TitleBar",
		BackgroundColor3 = Theme.Raised,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, Config.TitleHeight),
	}, main)
	self.titleBar = titleBar
	local badge = make("TextLabel", {
		BackgroundColor3 = Theme.Accent,
		BorderSizePixel = 0,
		Text = "OE",
		TextColor3 = Color3.new(1, 1, 1),
		TextSize = 11,
		Font = FONT_LABEL,
		Position = UDim2.new(0, 7, 0, 5),
		Size = UDim2.new(0, 28, 0, 20),
		RichText = false,
	}, titleBar)
	corner(badge, 4)
	local title = label(titleBar, "Object Explorer", 13, Theme.Text, FONT_LABEL)
	title.Position = UDim2.new(0, 42, 0, 0)
	title.Size = UDim2.new(1, -150, 1, 0)

	local closeButton = button(titleBar, "x")
	closeButton.AnchorPoint = Vector2.new(1, 0)
	closeButton.Position = UDim2.new(1, -5, 0, 4)
	closeButton.Size = UDim2.new(0, 26, 0, 22)
	local maxButton = button(titleBar, "[]")
	maxButton.AnchorPoint = Vector2.new(1, 0)
	maxButton.Position = UDim2.new(1, -35, 0, 4)
	maxButton.Size = UDim2.new(0, 26, 0, 22)
	local minButton = button(titleBar, "-")
	minButton.AnchorPoint = Vector2.new(1, 0)
	minButton.Position = UDim2.new(1, -65, 0, 4)
	minButton.Size = UDim2.new(0, 26, 0, 22)

	closeButton.Activated:Connect(function()
		self:Teardown()
	end)
	maxButton.Activated:Connect(function()
		self:ToggleMaximize()
	end)
	minButton.Activated:Connect(function()
		self:ToggleMinimize()
	end)

	local body = make("Frame", {
		Name = "Body",
		BackgroundColor3 = Theme.Background,
		BorderSizePixel = 0,
		Position = UDim2.new(0, 0, 0, Config.TitleHeight),
		Size = UDim2.new(1, 0, 1, -(Config.TitleHeight + Config.StatusHeight)),
	}, main)
	self.body = body

	local leftPane = make("Frame", {
		Name = "TreePane",
		BackgroundColor3 = Theme.Panel,
		BorderSizePixel = 0,
		Position = UDim2.new(0, 0, 0, 0),
		Size = UDim2.new(0.39, -1, 1, 0),
	}, body)
	local divider = separator(body, true)
	divider.Position = UDim2.new(0.39, -1, 0, 0)
	local rightPane = make("Frame", {
		Name = "PropertiesPane",
		BackgroundColor3 = Theme.Panel,
		BorderSizePixel = 0,
		Position = UDim2.new(0.39, 0, 0, 0),
		Size = UDim2.new(0.61, 0, 1, 0),
	}, body)
	self.propertyHost = rightPane

	local searchBox = textbox(leftPane, "", false)
	searchBox.Name = "SearchBox"
	searchBox.PlaceholderText = "Search name or class:ClassName"
	searchBox.Position = UDim2.new(0, 6, 0, 6)
	searchBox.Size = UDim2.new(1, -12, 0, 24)
	self.searchBox = searchBox
	local treeHost = make("Frame", {
		Name = "TreeHost",
		BackgroundColor3 = Theme.Panel,
		BorderSizePixel = 0,
		Position = UDim2.new(0, 0, 0, 36),
		Size = UDim2.new(1, 0, 1, -36),
	}, leftPane)
	self.treeHost = treeHost

	local searchRevision = 0
	searchBox:GetPropertyChangedSignal("Text"):Connect(function()
		if self.terminated then
			return
		end
		searchRevision += 1
		local revision = searchRevision
		local query = searchBox.Text
		if self.treeModel then
			self.treeModel:StopSearchConnection()
		end
		task.delay(Config.SearchDelay, function()
			if self.terminated or revision ~= searchRevision then
				return
			end
			if query == "" then
				self:ClearSearch()
			else
				self.treeModel:StartSearch(query)
			end
		end)
	end)

	local statusBar = make("Frame", {
		Name = "StatusBar",
		BackgroundColor3 = Theme.Raised,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, 0),
		Size = UDim2.new(1, 0, 0, Config.StatusHeight),
	}, main)
	self.statusLabel = label(statusBar, "No selection", 11, Theme.Dim, FONT_VALUE)
	self.statusLabel.Position = UDim2.new(0, 8, 0, 0)
	self.statusLabel.Size = UDim2.new(1, -280, 1, 0)
	self.countLabel = label(statusBar, "", 11, Theme.Dim, FONT_VALUE)
	self.countLabel.AnchorPoint = Vector2.new(1, 0)
	self.countLabel.Position = UDim2.new(1, -270, 0, 0)
	self.countLabel.Size = UDim2.new(0, 92, 1, 0)
	self.transientLabel = label(statusBar, "", 10, Theme.Accent, FONT_LABEL)
	self.transientLabel.AnchorPoint = Vector2.new(1, 0)
	self.transientLabel.Position = UDim2.new(1, -8, 0, 0)
	self.transientLabel.Size = UDim2.new(0, 170, 1, 0)
	self.transientLabel.TextXAlignment = Enum.TextXAlignment.Right
	self.statusBar = statusBar

	local grip = make("TextButton", {
		Name = "ResizeGrip",
		BackgroundColor3 = Theme.Raised,
		BorderSizePixel = 0,
		Text = "",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -2, 1, -2),
		Size = UDim2.new(0, 18, 0, 18),
		AutoButtonColor = false,
		ZIndex = 10,
	}, main)
	corner(grip, 3)
	local gripMark = label(grip, "/", 13, Theme.Dim, FONT_LABEL)
	gripMark.Size = UDim2.new(1, 0, 1, 0)
	gripMark.TextXAlignment = Enum.TextXAlignment.Center

	self.resizeGrip = grip
	local function chromeHover(button)
		connectOne(self.connections, button.MouseEnter:Connect(function()
			button.BackgroundColor3 = Theme.Hover
		end))
		connectOne(self.connections, button.MouseLeave:Connect(function()
			button.BackgroundColor3 = Theme.Raised
		end))
		connectOne(self.connections, button.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 then
				button.BackgroundColor3 = Theme.Pressed
			end
		end))
		connectOne(self.connections, button.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 then
				button.BackgroundColor3 = Theme.Hover
			end
		end))
	end
	chromeHover(closeButton)
	chromeHover(maxButton)
	chromeHover(minButton)

	local dragStart = nil
	UIHelpers.bindPointerDrag(titleBar, self.services.UserInputService, self.connections, function(input)
		if self.maximized or self.minimized then
			return false
		end
		if pointInGui(closeButton, input.Position.X, input.Position.Y) or pointInGui(maxButton, input.Position.X, input.Position.Y) or pointInGui(minButton, input.Position.X, input.Position.Y) then
			return false
		end
		self:CancelWindowTween()
		dragStart = { x = self.normalGeometry.x, y = self.normalGeometry.y, w = self.normalGeometry.w, h = self.normalGeometry.h }
		return true
	end, function(delta)
		if not dragStart then
			return
		end
		local viewport = self.gui.AbsoluteSize
		local maxX = math.max(0, viewport.X - dragStart.w)
		local maxY = math.max(0, viewport.Y - dragStart.h)
		local x = clamp(dragStart.x + delta.X, 0, maxX)
		local y = clamp(dragStart.y + delta.Y, 0, maxY)
		self.normalGeometry.x = x
		self.normalGeometry.y = y
		self.main.Position = UDim2.new(0, x, 0, y)
	end)

	local resizeStart = nil
	UIHelpers.bindPointerDrag(grip, self.services.UserInputService, self.connections, function()
		if self.maximized or self.minimized then
			return false
		end
		self:CancelWindowTween()
		resizeStart = { x = self.normalGeometry.x, y = self.normalGeometry.y, w = self.normalGeometry.w, h = self.normalGeometry.h }
		return true
	end, function(delta)
		if not resizeStart then
			return
		end
		local viewport = self.gui.AbsoluteSize
		local maxWidth = math.max(1, viewport.X - resizeStart.x)
		local maxHeight = math.max(1, viewport.Y - resizeStart.y)
		local minWidth = math.min(Config.MinWindowWidth, maxWidth)
		local minHeight = math.min(Config.MinWindowHeight, maxHeight)
		local width = clamp(resizeStart.w + delta.X, minWidth, maxWidth)
		local height = clamp(resizeStart.h + delta.Y, minHeight, maxHeight)
		self.normalGeometry.w = width
		self.normalGeometry.h = height
		self.main.Size = UDim2.new(0, width, 0, height)
		if self.treeView then
			self.treeView:Paint(true)
		end
	end)
	self:UpdateWindowChrome()
end

function App:CancelWindowTween()
	if self.windowTween then
		pcall(function()
			self.windowTween:Cancel()
		end)
		self.windowTween = nil
	end
	if self.windowTweenConnection then
		pcall(function()
			self.windowTweenConnection:Disconnect()
		end)
		self.windowTweenConnection = nil
	end
end

function App:TweenWindow(goal)
	self:CancelWindowTween()
	local tween = self.services.TweenService:Create(self.main, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal)
	self.windowTween = tween
	self.windowTweenConnection = tween.Completed:Connect(function()
		if self.windowTween == tween then
			self.windowTween = nil
			self.windowTweenConnection = nil
		end
	end)
	tween:Play()
end

function App:WindowViewport()
	local viewport = self.gui and self.gui.AbsoluteSize or Vector2.new(0, 0)
	if viewport.X <= 0 or viewport.Y <= 0 then
		return Vector2.new(math.max(1, self.normalGeometry.w), math.max(1, self.normalGeometry.h)), false
	end
	return viewport, true
end

function App:GetLogicalGeometry()
	local viewport = self:WindowViewport()
	local geometry = nil
	if self.maximized then
		geometry = { x = 0, y = 0, w = viewport.X, h = viewport.Y }
	else
		geometry = { x = self.normalGeometry.x, y = self.normalGeometry.y, w = self.normalGeometry.w, h = self.normalGeometry.h }
	end
	if self.minimized then
		geometry.h = Config.TitleHeight
	end
	return geometry
end

function App:UpdateWindowChrome()
	local contentVisible = not self.minimized
	if self.body then
		self.body.Visible = contentVisible
	end
	if self.statusBar then
		self.statusBar.Visible = contentVisible
	end
	if self.resizeGrip then
		self.resizeGrip.Visible = not self.minimized and not self.maximized
	end
end

function App:ApplyLogicalGeometry(animated)
	local geometry = self:GetLogicalGeometry()
	self.windowLogical = { x = geometry.x, y = geometry.y, w = geometry.w, h = geometry.h }
	local goal = {
		Position = UDim2.new(0, geometry.x, 0, geometry.y),
		Size = UDim2.new(0, geometry.w, 0, geometry.h),
	}
	if animated then
		self:TweenWindow(goal)
	else
		self:CancelWindowTween()
		self.main.Position = goal.Position
		self.main.Size = goal.Size
	end
	self:UpdateWindowChrome()
	task.delay(0.18, function()
		if not self.terminated and self.treeView then
			self.treeView:Paint(true)
		end
	end)
end

function App:ToggleMaximize()
	if self.terminated then
		return
	end
	if self.maximized then
		self.maximized = false
	else
		self.maximized = true
		-- Maximizing leaves the minimized presentation while retaining the
		-- independent normal geometry used by the eventual restore.
		self.minimized = false
	end
	self:ApplyLogicalGeometry(true)
end

function App:ToggleMinimize()
	if self.terminated then
		return
	end
	self.minimized = not self.minimized
	self:ApplyLogicalGeometry(true)
end

function App:ClampWindow()
	if self.terminated or not self.main or not self.gui then
		return
	end
	local viewport, valid = self:WindowViewport()
	if not valid then
		return
	end
	if not self.maximized then
		self.normalGeometry.w = math.min(self.normalGeometry.w, viewport.X)
		self.normalGeometry.h = math.min(self.normalGeometry.h, viewport.Y)
		local maxX = math.max(0, viewport.X - self.normalGeometry.w)
		local maxY = math.max(0, viewport.Y - self.normalGeometry.h)
		self.normalGeometry.x = clamp(self.normalGeometry.x, 0, maxX)
		self.normalGeometry.y = clamp(self.normalGeometry.y, 0, maxY)
	end
	self:ApplyLogicalGeometry(false)
end


function App:ClearSearch()
	if self.searchBox and self.searchBox.Text ~= "" then
		self.searchBox.Text = ""
	end
	self.treeModel:CancelSearch()
end

function App:SetTransientStatus(text)
	if self.terminated then
		return
	end
	self.transientLabel.Text = text or ""
	task.delay(2.5, function()
		if not self.terminated and self.transientLabel.Text == text then
			self.transientLabel.Text = ""
		end
	end)
end

function App:DisconnectSelectionWatchers()
	disconnectAll(self.selectionConnections)
end

function App:ComputeDescendantCount(inst, revision)
	local count = 0
	local stack = {}
	local function pushChildren(node)
		local ok, children = invoke(node, "GetChildren")
		if ok and type(children) == "table" and #children > 0 then
			stack[#stack + 1] = { items = children, nextIndex = 1 }
		end
	end
	pushChildren(inst)
	local started = os.clock()
	local processed = 0
	while #stack > 0 do
		if self.terminated or (revision and revision ~= self.countRevision) then
			return false, nil, false
		end
		local top = stack[#stack]
		local child = top.items[top.nextIndex]
		if not child then
			stack[#stack] = nil
		else
			top.nextIndex += 1
			processed += 1
			local excluded = self.treeModel and self.treeModel:IsExcluded(child)
			if not excluded then
				count += 1
				if count >= Config.DescendantCountLimit then
					return true, count, true
				end
				pushChildren(child)
			end
		end
		if processed >= Config.ChunkSize or os.clock() - started >= Config.FrameBudget then
			task.wait()
			started = os.clock()
			processed = 0
		end
	end
	return true, count, false
end

function App:QueueDescendantCount(inst, revision)
	task.spawn(function()
		local okCount, count, truncated = self:ComputeDescendantCount(inst, revision)
		if not self.terminated and revision == self.countRevision and self.selected == inst then
			if okCount then
				self.selectedCount = truncated and (tostring(count) .. "+") or count
			else
				self.selectedCount = false
			end
			self:UpdateSelectionStatus()
		end
	end)
end

function App:Select(inst)
	if self.terminated then
		return
	end
	if self.selected == inst and inst ~= nil then
		return
	end
	self:DisconnectSelectionWatchers()
	self.selected = inst
	self.selectedCount = nil
	self.countRevision += 1
	if self.treeView then
		self.treeView:SetSelected(inst)
	end
	if self.properties then
		self.properties:ShowObject(inst)
	end
	if not inst then
		self.statusLabel.Text = "No selection"
		self.countLabel.Text = ""
		return
	end
	self:UpdateSelectionStatus()
	local revision = self.countRevision
	self:QueueDescendantCount(inst, revision)
	local function queueCount()
		self:ScheduleSelectionCountRefresh()
	end
	local okAdded, added = pcall(function()
		return inst.DescendantAdded
	end)
	if okAdded and added then
		connectOne(self.selectionConnections, added:Connect(queueCount))
	end
	local okRemoved, removed = pcall(function()
		return inst.DescendantRemoving
	end)
	if okRemoved and removed then
		connectOne(self.selectionConnections, removed:Connect(queueCount))
	end
	local okNameSignal, nameSignal = pcall(function()
		return inst:GetPropertyChangedSignal("Name")
	end)
	if okNameSignal and nameSignal then
		connectOne(self.selectionConnections, nameSignal:Connect(function()
			if self.selected == inst then
				self:UpdateSelectionStatus()
			end
		end))
	end
	local okAncestry, ancestrySignal = pcall(function()
		return inst.AncestryChanged
	end)
	if okAncestry and ancestrySignal then
		connectOne(self.selectionConnections, ancestrySignal:Connect(function()
			task.defer(function()
				if not self.terminated and self.selected == inst then
					if self.treeModel:FindRootAncestor(inst) then
						self:UpdateSelectionStatus()
					else
						self:Select(nil)
					end
				end
			end)
		end))
	end
end

function App:UpdateSelectionStatus()
	local inst = self.selected
	if not inst then
		self.statusLabel.Text = "No selection"
		self.countLabel.Text = ""
		return
	end
	local countText = "counting"
	if self.selectedCount == false then
		countText = "unavailable"
	elseif self.selectedCount ~= nil then
		countText = tostring(self.selectedCount)
	end
	self.statusLabel.Text = safeFullName(inst)
	self.countLabel.Text = "desc: " .. countText
end

function App:ScheduleSelectionCountRefresh()
	if self.countRefreshQueued or not self.selected then
		return
	end
	self.countRefreshQueued = true
	self.countRevision += 1
	task.delay(Config.StatusRefreshDelay, function()
		self.countRefreshQueued = false
		local inst = self.selected
		if self.terminated or not inst then
			return
		end
		local revision = self.countRevision
		self:QueueDescendantCount(inst, revision)
	end)
end

function App:Teardown(externalDestroy)
	if self.terminated then
		return
	end
	self.terminated = true
	self.countRevision += 1
	self:CancelWindowTween()
	if self.contextMenu then
		self.contextMenu:Destroy()
	end
	if self.treeModel then
		self.treeModel:Destroy()
	end
	if self.treeView then
		self.treeView:Destroy()
	end
	if self.properties then
		self.properties:Destroy()
	end
	self:DisconnectSelectionWatchers()
	disconnectAll(self.connections)
	if self.gui and not externalDestroy then
		pcall(function()
			self.gui:Destroy()
		end)
	end
end

-- Live event connections retain the app table for the lifetime of the GUI.
-- Destroying the interface releases all non-UI connections and cancels
-- in-flight builders/searches.
App.new()
